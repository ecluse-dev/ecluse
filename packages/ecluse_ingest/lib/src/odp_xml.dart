/// Texte visible d'une présentation `.odp` (P2-1187, spec
/// `agent/specs/P2-982.md`).
///
/// Seules les balises connues sont lues ; tout autre élément qui pourrait
/// porter un contenu est **signalé**, jamais ignoré en silence (règle 4).
library;

import 'ods_xml.dart' show NoeudOds, espacesOds;
import 'xlsx_xml.dart' show avertPartiesIgnorees;
import 'zip_guard.dart';

/// Espaces de noms lus, avec le préfixe que la norme leur donne.
const Map<String, String> espacesOdp = {
  ...espacesOds,
  'draw': 'urn:oasis:names:tc:opendocument:xmlns:drawing:1.0',
  'presentation': 'urn:oasis:names:tc:opendocument:xmlns:presentation:1.0',
  'svg': 'urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0',
};

/// Formes dessinées qui peuvent porter des paragraphes.
const Set<String> _formesATexte = {
  'draw:rect', 'draw:custom-shape', 'draw:ellipse', 'draw:circle', //
  'draw:line', 'draw:polyline', 'draw:polygon', 'draw:path',
  'draw:regular-polygon', 'draw:connector', 'draw:caption', 'draw:measure',
};

/// Contenants de paragraphes.
const Set<String> _blocs = {
  'text:list', 'text:list-item', 'text:list-header', //
  'text:numbered-paragraph', 'text:section',
};

/// Géométrie et comportement : sans texte à l'écran.
const Set<String> _sansTexte = {
  'draw:enhanced-geometry', 'draw:glue-point', 'draw:contour-polygon', //
  'draw:contour-path', 'office:event-listeners', 'text:soft-page-break',
};

/// Caractères de contrôle et fins de ligne du fichier : un blanc.
final RegExp _controles =
    RegExp('[\\x00-\\x08\\x0A-\\x1F\\x7F\\x85\\u2028\\u2029]+');

/// Ce que les pages partagent, et ce qui reste à signaler.
final class LecturePagesOdp {
  LecturePagesOdp(this.maxCaracteres);

  /// Plafond des caractères produits : une espace répétée (`text:c`) ou une
  /// cellule répétée ferait grossir le texte sans que le fichier grossisse.
  final int maxCaracteres;
  int _ecrits = 0;

  final Set<String> avertissements = {};

  /// Pages et cellules porteuses d'un texte que l'utilisateur ne voit pas.
  int masques = 0;

  bool image = false;
  bool objet = false;

  /// Lignes de la page [page], puis de ses notes, dans l'ordre du fichier.
  List<String> lignes(NoeudOds page) {
    final sortie = <String>[];
    final notes = <String>[];
    for (final e in page.enfants) {
      if (e.nom == 'presentation:notes') {
        for (final f in e.enfants) {
          _forme(f, notes);
        }
      } else {
        _forme(e, sortie);
      }
    }
    return sortie..addAll(notes);
  }

  void _compte(int n) {
    _ecrits += n;
    if (_ecrits > maxCaracteres) throw const ExtractedTextTooLong();
  }

  void _forme(NoeudOds e, List<String> sortie) {
    if (e.nom == 'draw:page-thumbnail') return;
    if (e.nom == 'draw:g' || e.nom == 'draw:a') {
      for (final f in e.enfants) {
        _forme(f, sortie);
      }
    } else if (e.nom == 'draw:frame') {
      _cadre(e, sortie);
    } else if (_formesATexte.contains(e.nom)) {
      _contenu(e, sortie);
    } else {
      _ignore(e);
    }
  }

  void _cadre(NoeudOds cadre, List<String> sortie) {
    final enfants = cadre.enfants.toList();
    // Graphique ou objet : non lu, et son image de remplacement n'est pas une
    // image de l'auteur.
    if (enfants
        .any((e) => e.nom == 'draw:object' || e.nom == 'draw:object-ole')) {
      objet = true;
      avertissements.add(avertPartiesIgnorees);
      return;
    }
    // Un tableau porte à côté de lui un aperçu dessiné : ignoré.
    final tableau = enfants.any((e) => e.nom == 'table:table');
    for (final e in enfants) {
      switch (e.nom) {
        case 'draw:text-box':
          _contenu(e, sortie);
        case 'table:table':
          _tableau(e, sortie);
        case 'draw:image':
          if (!tableau) {
            image = true;
            _contenu(e, sortie);
          }
        case 'svg:title' || 'svg:desc':
          _texteDeRemplacement(e);
        default:
          if (!_sansTexte.contains(e.nom)) _ignore(e);
      }
    }
  }

  /// Paragraphes d'une forme, d'une zone de texte ou d'une cellule.
  void _contenu(NoeudOds corps, List<String> sortie) {
    for (final e in corps.enfants) {
      if (e.nom == 'text:p' || e.nom == 'text:h') {
        final ligne = StringBuffer();
        _ligne(e, ligne);
        final texte = ligne.toString();
        if (texte.trim().isNotEmpty) sortie.add(texte);
      } else if (_blocs.contains(e.nom)) {
        _contenu(e, sortie);
      } else if (e.nom == 'svg:title' || e.nom == 'svg:desc') {
        _texteDeRemplacement(e);
      } else if (e.nom == 'office:binary-data') {
        image = true;
      } else if (!_sansTexte.contains(e.nom)) {
        _ignore(e);
      }
    }
  }

  /// Texte d'un paragraphe : les exécutions se collent sans espace, un mot
  /// peut être coupé.
  void _ligne(NoeudOds noeud, StringBuffer ligne) {
    for (final o in noeud.contenu) {
      if (o is! NoeudOds) {
        final texte = (o as String).replaceAll(_controles, ' ');
        _compte(texte.length);
        ligne.write(texte);
      } else if (o.nom == 'text:s') {
        final n = int.tryParse(o.attributs['text:c'] ?? '1') ?? 1;
        if (n > 0) {
          _compte(n);
          ligne.write(' ' * n);
        }
      } else if (o.nom == 'text:tab') {
        _compte(1);
        ligne.write('\t');
      } else if (o.nom == 'text:line-break') {
        _compte(1);
        ligne.write('\n');
      } else if (o.nom.endsWith(':annotation')) {
        avertissements.add(avertPartiesIgnorees);
      } else if (o.nom.startsWith('text:') ||
          o.nom.startsWith('presentation:')) {
        _ligne(o, ligne);
      } else {
        _ignore(o);
      }
    }
  }

  /// Tableau : une rangée par ligne, cellules séparées par une tabulation.
  void _tableau(NoeudOds noeud, List<String> sortie) {
    for (final e in noeud.enfants) {
      if (e.nom == 'table:table-rows' ||
          e.nom == 'table:table-header-rows' ||
          e.nom == 'table:table-row-group') {
        _tableau(e, sortie);
      } else if (e.nom == 'table:table-row') {
        _rangee(e, sortie);
      }
    }
  }

  void _rangee(NoeudOds rangee, List<String> sortie) {
    final cellules = <String>[];
    for (final c in rangee.enfants) {
      final couverte = c.nom == 'table:covered-table-cell';
      if (c.nom != 'table:table-cell' && !couverte) continue;
      final lignes = <String>[];
      _contenu(c, lignes);
      // Cellule recouverte par une fusion : non affichée.
      if (couverte && lignes.isNotEmpty) {
        masques++;
        lignes.clear();
      }
      final texte =
          lignes.join(' ').replaceAll('\n', ' ').replaceAll('\t', ' ');
      var n = int.tryParse(c.attributs['table:number-columns-repeated'] ?? '1');
      n = (n ?? 1).clamp(1, 64);
      _compte(texte.length * (n - 1) + n);
      for (var i = 0; i < n; i++) {
        cellules.add(texte);
      }
    }
    if (cellules.any((c) => c.isNotEmpty)) sortie.add(cellules.join('\t'));
  }

  void _texteDeRemplacement(NoeudOds e) {
    if (_porteDuTexte(e)) avertissements.add(avertPartiesIgnorees);
  }

  /// Élément non lu : signalé s'il porte un texte, une image ou un objet.
  void _ignore(NoeudOds e) {
    final porteImage = _cherche(e, (x) => x.nom == 'draw:image');
    if (porteImage) image = true;
    if (porteImage || _porteDuTexte(e) || e.nom == 'draw:plugin') {
      avertissements.add(avertPartiesIgnorees);
    }
  }

  /// Vrai si le masque porte un texte à lui, hors champs (numéro de page,
  /// date) et hors invites des zones réservées.
  bool aUnTextePropre(NoeudOds masques) => _cherche(
        masques,
        (e) => e.contenu.any((o) => o is String && o.trim().isNotEmpty),
        ecarte: (e) =>
            e.nom == 'text:page-number' ||
            e.nom == 'text:date' ||
            e.nom == 'text:time' ||
            e.nom.startsWith('presentation:') ||
            e.attributs['presentation:placeholder'] == 'true' ||
            // Thème de couleurs de LibreOffice, sans texte à l'écran.
            e.nom.startsWith('loext:'),
      );
}

/// Parcours sans récursion : la profondeur est choisie par le fichier.
bool _cherche(NoeudOds racine, bool Function(NoeudOds) convient,
    {bool Function(NoeudOds)? ecarte}) {
  final pile = [racine];
  while (pile.isNotEmpty) {
    final e = pile.removeLast();
    if (ecarte != null && ecarte(e)) continue;
    if (convient(e)) return true;
    for (final o in e.contenu) {
      if (o is NoeudOds) pile.add(o);
    }
  }
  return false;
}

bool _porteDuTexte(NoeudOds e) => _cherche(
    e, (x) => x.contenu.any((o) => o is String && o.trim().isNotEmpty));
