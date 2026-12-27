/// Texte visible d'une diapositive ou d'une page de notes `.pptx` (P2-1243).
///
/// Seules les balises connues sont lues ; tout autre élément qui pourrait
/// porter un contenu est **signalé**, jamais ignoré en silence (règle 4).
library;

import 'xlsx_xml.dart' show ElementXml, avertPartiesIgnorees;

const String espacePresentation =
    'http://schemas.openxmlformats.org/presentationml/2006/main';

/// Espaces de noms des préfixes `a:` et `r:`, que la lecture suppose.
const Map<String, String> espacesAssocies = {
  'a': 'http://schemas.openxmlformats.org/drawingml/2006/main',
  'r': 'http://schemas.openxmlformats.org/officeDocument/2006/relationships',
};

const String _graphiqueTableau =
    'http://schemas.openxmlformats.org/drawingml/2006/table';

/// Au-delà, des groupes emboîtés ne viennent pas d'un logiciel : refus plutôt
/// que de laisser la récursion épuiser la pile.
const int _profondeurMax = 64;

/// Caractères de contrôle et fins de ligne dans un fragment de texte.
final RegExp _controles =
    RegExp('[\\x00-\\x08\\x0A-\\x1F\\x7F\\x85\\u2028\\u2029]+');

Never _illisible() => throw const FormatException('présentation illisible');

/// Ce que les diapositives partagent, et ce qui reste à signaler.
final class ContexteDiapositives {
  final Set<String> avertissements = {};

  /// Formes et cellules porteuses d'un texte que l'utilisateur ne voit pas.
  int masques = 0;

  bool image = false;
  bool objet = false;

  /// Lignes de texte de [racine] (`p:sld` ou `p:notes`), dans l'ordre du
  /// fichier. [notes] : l'image de la diapositive et son numéro, que la page de
  /// notes répète, sont passés.
  List<String> lignes(ElementXml racine, {bool notes = false}) {
    final page = racine.enfant('p:cSld');
    final arbre = page?.enfant('p:spTree');
    if (page == null || arbre == null || racine.aDuTexte) _illisible();
    for (final e in page.enfants) {
      switch (e.nom) {
        case 'p:spTree':
          break;
        case 'p:bg':
          if (_contientNom(e, 'a:blip')) image = true;
        case 'p:extLst' || 'p:custDataLst':
          break;
        default:
          _ignore(e);
      }
    }
    final sortie = <String>[];
    _formes(arbre, sortie, notes, 0);
    return sortie;
  }

  void _formes(
      ElementXml arbre, List<String> sortie, bool notes, int profondeur) {
    if (profondeur > _profondeurMax || arbre.aDuTexte) _illisible();
    for (final e in arbre.enfants) {
      switch (e.nom) {
        case 'p:nvGrpSpPr' || 'p:grpSpPr' || 'p:extLst':
          break;
        case 'p:sp' || 'p:grpSp' || 'p:graphicFrame' || 'p:pic' || 'p:cxnSp':
          final propre = _proprietes(e);
          final decrit = propre?.attributs;
          if ((decrit?['descr'] ?? '').trim().isNotEmpty ||
              (decrit?['title'] ?? '').trim().isNotEmpty) {
            avertissements.add(avertPartiesIgnorees);
          }
          if (notes && _reservee(e, const {'sldNum', 'sldImg'})) break;
          if (propre != null && propre.vrai('hidden')) {
            if (_porteDuTexte(e)) masques++;
            break;
          }
          switch (e.nom) {
            case 'p:sp':
              final corps = e.enfant('p:txBody');
              if (corps != null) _paragraphes(corps, sortie);
            case 'p:grpSp':
              _formes(e, sortie, notes, profondeur + 1);
            case 'p:graphicFrame':
              _cadre(e, sortie);
            case 'p:pic':
              image = true;
          }
        default:
          _ignore(e);
      }
    }
  }

  /// Élément non lu : signalé s'il porte un texte, une image ou un objet.
  void _ignore(ElementXml e) {
    final porteImage = _contientNom(e, 'a:blip');
    if (porteImage) image = true;
    if (_porteDuTexte(e) || porteImage || e.nom == 'p:contentPart') {
      avertissements.add(avertPartiesIgnorees);
    }
  }

  /// Paragraphes d'un corps de texte, un par ligne ; les paragraphes vides ne
  /// sont pas rendus (une ligne vide sépare les diapositives).
  void _paragraphes(ElementXml corps, List<String> sortie) {
    for (final p in corps.enfants) {
      if (p.nom != 'a:p') {
        if (p.nom != 'a:bodyPr' && p.nom != 'a:lstStyle') _illisible();
        continue;
      }
      if (p.aDuTexte) _illisible();
      // Les exécutions se collent sans espace : un mot peut être coupé.
      final ligne = StringBuffer();
      for (final e in p.enfants) {
        switch (e.nom) {
          case 'a:r' || 'a:fld':
            if (e.aDuTexte) _illisible();
            final t = e.enfant('a:t');
            if (t == null) break;
            if (t.enfants.isNotEmpty) _illisible();
            ligne.write(t.texte.replaceAll(_controles, ' '));
          case 'a:br':
            ligne.write('\n');
          case 'a:pPr' || 'a:endParaRPr':
            break;
          default:
            _ignore(e);
        }
      }
      final texte = ligne.toString();
      if (texte.trim().isNotEmpty) sortie.add(texte);
    }
  }

  /// Tableau : une rangée par ligne, cellules séparées par une tabulation.
  /// Tout autre cadre (graphique, SmartArt, objet) n'est pas lu.
  void _cadre(ElementXml cadre, List<String> sortie) {
    final donnees = cadre.enfant('a:graphic')?.enfant('a:graphicData');
    if (donnees == null) _illisible();
    if (donnees.attributs['uri'] != _graphiqueTableau) {
      objet = true;
      avertissements.add(avertPartiesIgnorees);
      return;
    }
    final tableau = donnees.enfant('a:tbl');
    if (tableau == null) _illisible();
    for (final rangee in tableau.enfants) {
      if (rangee.nom != 'a:tr') continue;
      final cellules = <String>[];
      for (final c in rangee.enfants) {
        if (c.nom != 'a:tc') continue;
        final lignes = <String>[];
        final corps = c.enfant('a:txBody');
        if (corps != null) _paragraphes(corps, lignes);
        // Cellule recouverte par une fusion : non affichée.
        if (c.vrai('hMerge') || c.vrai('vMerge')) {
          if (lignes.isNotEmpty) masques++;
          lignes.clear();
        }
        cellules
            .add(lignes.join(' ').replaceAll('\n', ' ').replaceAll('\t', ' '));
      }
      if (cellules.any((c) => c.isNotEmpty)) sortie.add(cellules.join('\t'));
    }
  }

  /// Vrai si le masque ou la disposition [racine] porte un texte hors de ses
  /// zones réservées.
  bool aUnTextePropre(ElementXml racine) {
    final arbre = racine.enfant('p:cSld')?.enfant('p:spTree');
    if (arbre == null) return false;
    final pile = [...arbre.enfants];
    while (pile.isNotEmpty) {
      final e = pile.removeLast();
      if (_reservee(e, null)) continue;
      if (_texteAffiche(e)) return true;
      pile.addAll(e.enfants);
    }
    return false;
  }
}

/// `p:cNvPr` de la forme [forme] : nom, description et visibilité.
ElementXml? _proprietes(ElementXml forme) {
  for (final e in forme.enfants) {
    if (e.nom.startsWith('p:nv')) return e.enfant('p:cNvPr');
  }
  return null;
}

/// Vrai si [forme] est une zone réservée (`p:ph`) d'un des [types], ou de
/// n'importe quel type si [types] est nul.
bool _reservee(ElementXml forme, Set<String>? types) {
  if (forme.nom != 'p:sp') return false;
  final ph = forme.enfant('p:nvSpPr')?.enfant('p:nvPr')?.enfant('p:ph');
  return ph != null && (types == null || types.contains(ph.attributs['type']));
}

/// Parcours sans récursion : la profondeur est choisie par le fichier.
bool _cherche(ElementXml racine, bool Function(ElementXml) convient) {
  final pile = [racine];
  while (pile.isNotEmpty) {
    final e = pile.removeLast();
    if (convient(e)) return true;
    pile.addAll(e.enfants);
  }
  return false;
}

bool _contientNom(ElementXml e, String nom) => _cherche(e, (x) => x.nom == nom);

bool _porteDuTexte(ElementXml e) => _cherche(e, _texteAffiche);

/// Texte d'une forme (`a:t`) ou d'une équation (`m:t`, jamais lue : P2-1331).
bool _texteAffiche(ElementXml e) =>
    (e.nom == 'a:t' || e.nom == 'm:t') && e.texte.trim().isNotEmpty;
