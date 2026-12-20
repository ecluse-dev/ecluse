/// Lecture de `content.xml` et `styles.xml` d'un `.ods` (P2-816, spec P2-809,
/// § 4 et § 5).
///
/// Un `.ods` porte déjà le texte affiché de chaque case (`<text:p>`) : il est
/// rendu tel quel, sauf les dates, heures et booléens, écrits comme pour un
/// `.xlsx`. Même règle que pour ce dernier : tout élément inconnu est **signalé
/// ou refusé**, jamais ignoré en silence (règle 4).
library;

import 'format_nombre.dart';
import 'ingest_result.dart';
import 'motif_refus.dart';
import 'xlsx_xml.dart'
    show
        ContexteTableur,
        ElementXml,
        RefusTableur,
        TexteBorne,
        avertArrondis,
        avertFormats,
        avertFormules,
        avertPartiesIgnorees,
        avertZeroPerdu;
import 'xml_guards.dart';
import 'zip_guard.dart';

/// Dernière ligne et dernière colonne d'une feuille.
const int _ligneMax = 1048576;
const int _colonneMax = 16384;

/// Emboîtement le plus profond admis : la lecture est récursive. Un classeur
/// ordinaire reste sous la vingtaine.
const int _profondeurMax = 200;

/// Espaces de noms lus, avec le préfixe que la norme leur donne.
const Map<String, String> espacesOds = {
  'office': 'urn:oasis:names:tc:opendocument:xmlns:office:1.0',
  'table': 'urn:oasis:names:tc:opendocument:xmlns:table:1.0',
  'text': 'urn:oasis:names:tc:opendocument:xmlns:text:1.0',
  'style': 'urn:oasis:names:tc:opendocument:xmlns:style:1.0',
};

Never _illisible() => throw const FormatException('classeur illisible');

/// Un élément XML dont le texte et les enfants gardent leur ordre.
///
/// Pourquoi pas [ElementXml] : il sépare les deux, or « du `<span>`gras`</span>`
/// encore » n'a de sens que dans l'ordre.
final class NoeudOds {
  NoeudOds(this.nom, String attributs) : _entete = ElementXml(nom, attributs);

  final String nom;
  final ElementXml _entete;

  /// [NoeudOds] ou [String], dans l'ordre du fichier.
  List<Object> contenu = const [];

  Map<String, String> get attributs => _entete.attributs;

  /// Éléments enfants, là où un texte direct n'a pas de sens.
  Iterable<NoeudOds> get enfants sync* {
    for (final e in contenu) {
      if (e is NoeudOds) {
        yield e;
      } else if ((e as String).trim().isNotEmpty) {
        _illisible();
      }
    }
  }

  /// L'enfant unique [nom], `null` s'il est absent. Un doublon est ambigu.
  NoeudOds? enfant(String nom) {
    NoeudOds? trouve;
    for (final e in enfants) {
      if (e.nom != nom) continue;
      if (trouve != null) _illisible();
      trouve = e;
    }
    return trouve;
  }
}

/// Analyse [xml] en une passe. Lève une [FormatException] sans contenu si une
/// balise est coupée ou mal emboîtée, si une entité est inconnue, ou si un
/// préfixe lu ne désigne pas son espace de noms.
NoeudOds lisXmlOds(String xml, {required String racine}) {
  final document = NoeudOds('', '');
  final pile = [document];
  final declares = <String>{};
  void ajoute(Object o) {
    final parent = pile.last;
    if (parent.contenu.isEmpty) parent.contenu = [];
    parent.contenu.add(o);
  }

  int apres(int fin, int longueur) => fin < 0 ? _illisible() : fin + longueur;

  var i = 0;
  while (true) {
    final lt = xml.indexOf('<', i);
    final texte = xml.substring(i, lt < 0 ? xml.length : lt);
    if (texte.isNotEmpty) ajoute(_decode(texte));
    if (lt < 0) break;
    if (xml.startsWith('<!--', lt)) {
      i = apres(xml.indexOf('-->', lt + 4), 3);
    } else if (xml.startsWith('<?', lt)) {
      i = apres(xml.indexOf('?>', lt + 2), 2);
    } else if (xml.startsWith('<!', lt)) {
      i = apres(finDeclaration(xml, lt + 2), 1);
    } else {
      final fin = finBalise(xml, lt + 1);
      i = apres(fin, 1);
      if (xml.startsWith('</', lt)) {
        final nom = xml.substring(lt + 2, fin).trimRight();
        if (pile.length == 1 || pile.removeLast().nom != nom) _illisible();
        continue;
      }
      final vide = xml.codeUnitAt(fin - 1) == 0x2F;
      final corps = xml.substring(lt + 1, vide ? fin - 1 : fin);
      final blanc = corps.indexOf(_blanc);
      final nom = blanc < 0 ? corps : corps.substring(0, blanc);
      if (nom.isEmpty) _illisible();
      final attributs = blanc < 0 ? '' : corps.substring(blanc);
      final e = NoeudOds(nom, attributs);
      if (attributs.contains('xmlns')) _verifieEspaces(e, declares);
      final prefixe =
          nom.substring(0, nom.contains(':') ? nom.indexOf(':') : 0);
      if (espacesOds.containsKey(prefixe) && !declares.contains(prefixe)) {
        _illisible();
      }
      ajoute(e);
      if (!vide) {
        if (pile.length > _profondeurMax) _illisible();
        pile.add(e);
      }
    }
  }
  if (pile.length != 1) _illisible();
  final unique = document.enfants.toList();
  if (unique.length != 1 || unique.single.nom != racine) _illisible();
  return unique.single;
}

/// Un préfixe connu lié à un autre espace de noms, ou l'inverse, ferait lire
/// une balise pour une autre.
void _verifieEspaces(NoeudOds e, Set<String> declares) {
  for (final MapEntry(key: nom, value: espace) in e.attributs.entries) {
    if (nom != 'xmlns' && !nom.startsWith('xmlns:')) continue;
    final prefixe = nom == 'xmlns' ? '' : nom.substring(6);
    final attendu = espacesOds[prefixe];
    if (attendu == null) {
      if (espacesOds.containsValue(espace)) _illisible();
    } else if (espace != attendu) {
      _illisible();
    } else {
      declares.add(prefixe);
    }
  }
}

final RegExp _blanc = RegExp(r'[ \t\r\n]');

const String _corpsEntite =
    '#x([0-9A-Fa-f]{1,6})|#([0-9]{1,7})|(amp|lt|gt|quot|apos)';
final RegExp _entite = RegExp('&(?:$_corpsEntite);');
final RegExp _esperluetteSeule = RegExp('&(?!(?:$_corpsEntite);)');

/// Décode les entités ; une « & » qui n'en ouvre aucune est une erreur : son
/// contenu manquerait sans signal.
String _decode(String brut) {
  if (!brut.contains('&')) return brut;
  if (_esperluetteSeule.hasMatch(brut)) _illisible();
  return brut.replaceAllMapped(_entite, (m) {
    final nomme = m[3];
    if (nomme != null) {
      return const {
        'amp': '&', 'lt': '<', 'gt': '>', 'quot': '"', 'apos': "'", //
      }[nomme]!;
    }
    return String.fromCharCode(
        m[1] != null ? int.parse(m[1]!, radix: 16) : int.parse(m[2]!));
  });
}

final RegExp _controles = RegExp('[\\x00-\\x1F\\x7F\\x85\\u2028\\u2029]+');

/// Une case tient sur une ligne, et la tabulation sépare les cases.
String _surUneLigne(String brut) => brut.replaceAll(_controles, ' ').trim();

// --- Classeur --------------------------------------------------------------

/// Écrit dans [sortie] les feuilles visibles de [contenu] (`content.xml`), et
/// relève dans [contexte] ce qui n'est pas lu. Rend `true` si aucune feuille
/// visible ne porte de valeur.
bool ecrisClasseurOds(NoeudOds contenu, NoeudOds? styles,
    ContexteTableur contexte, TexteBorne sortie) {
  final masquants = <String>{
    ..._stylesMasquants(contenu.enfant('office:automatic-styles')),
    ..._stylesMasquants(styles?.enfant('office:automatic-styles')),
    ..._stylesMasquants(styles?.enfant('office:styles')),
  };
  // Une mise en forme conditionnelle peut citer un nom entre guillemets.
  if (_citeUnTexte(contenu.enfant('office:automatic-styles'), 'style:map') ||
      _enTeteAvecTexte(styles?.enfant('office:master-styles'))) {
    contexte.avertissements.add(avertPartiesIgnorees);
  }

  final classeur = contenu.enfant('office:body')?.enfant('office:spreadsheet');
  if (classeur == null) _illisible();
  final espaces = _Espaces();
  var aucuneValeur = true;
  var aucuneFeuille = true;
  for (final e in classeur.enfants) {
    if (e.nom != 'table:table') {
      if (_nonLu(e)) contexte.avertissements.add(avertPartiesIgnorees);
      continue;
    }
    aucuneFeuille = false;
    final nom = e.attributs['table:name'];
    if (nom == null) _illisible();
    final masquee =
        masquants.contains('table/${e.attributs['table:style-name']}');
    final feuille = _FeuilleOds(contexte, masquants, espaces, masquee: masquee)
      ..lis(e);
    if (masquee) continue;
    if (sortie.longueur > 0) sortie.ecris('\n');
    sortie
      ..ecris('Feuille : ')
      ..ecris(_surUneLigne(nom))
      ..ecris('\n');
    if (feuille.vide) continue;
    aucuneValeur = false;
    feuille.ecris(sortie);
  }
  if (aucuneFeuille) _illisible();
  return aucuneValeur;
}

/// Noms, précédés de leur famille, des styles qui cachent une feuille, une
/// ligne ou une colonne (affichage coupé, hauteur ou largeur nulle).
Iterable<String> _stylesMasquants(NoeudOds? conteneur) sync* {
  for (final s in conteneur?.enfants ?? const <NoeudOds>[]) {
    if (s.nom != 'style:style') continue;
    final cache = s.enfants.any((p) => switch (p.nom) {
          'style:table-properties' => p.attributs['table:display'] == 'false',
          'style:table-row-properties' =>
            _nulle.hasMatch(p.attributs['style:row-height'] ?? ''),
          'style:table-column-properties' =>
            _nulle.hasMatch(p.attributs['style:column-width'] ?? ''),
          _ => false,
        });
    if (cache) {
      yield '${s.attributs['style:family']}/${s.attributs['style:name']}';
    }
  }
}

final RegExp _nulle = RegExp(r'^0+(?:\.0*)?[a-z]*$');

/// Vrai si un élément [nom] de [racine], à toute profondeur (tout élément si
/// [nom] est nul), porte un attribut qui cite un texte entre guillemets.
bool _citeUnTexte(NoeudOds? racine, [String? nom]) {
  if (racine == null) return false;
  return ((nom == null || racine.nom == nom) &&
          racine.attributs.values.any((v) => v.contains('"'))) ||
      racine.contenu.any((e) => e is NoeudOds && _citeUnTexte(e, nom));
}

/// Vrai si un en-tête ou un pied de page porte un texte de l'utilisateur.
///
/// LibreOffice écrit dans tout classeur un en-tête et un pied par défaut : nom
/// de feuille, « Page » et des champs. Les signaler mettrait l'avertissement
/// partout, où il ne dirait plus rien.
bool _enTeteAvecTexte(NoeudOds? n) {
  bool texte(NoeudOds n) => n.contenu.any((e) => e is String
      ? !_enTeteParDefaut.hasMatch(e)
      : !_champs.contains((e as NoeudOds).nom) && texte(e));
  return n != null && texte(n);
}

final RegExp _enTeteParDefaut = RegExp(r'^[\s(),/]*(?:Page)?[\s(),/]*$');

/// Champs calculés : leur texte est celui que l'utilisateur voit.
const Set<String> _champs = {
  'text:sheet-name', 'text:title', 'text:page-number', 'text:page-count', //
  'text:date', 'text:time', 'text:file-name',
};

/// Vrai si [e], hors des lignes et des colonnes, porte un contenu qui n'est pas
/// lu. Liste fermée des éléments neutres : un oubli est signalé, jamais tu.
bool _nonLu(NoeudOds e) => switch (e.nom) {
      'table:calculation-settings' ||
      'table:table-protection' ||
      'loext:table-protection' ||
      'office:event-listeners' =>
        false,
      // Écrits vides dans presque tous les classeurs.
      'office:forms' ||
      'text:variable-decls' ||
      'text:sequence-decls' ||
      'text:user-field-decls' =>
        e.enfants.isNotEmpty,
      // Filtre automatique : sans critère ni nom choisi, rien à signaler.
      'table:database-ranges' => e.enfants.any((p) =>
          !(p.attributs['table:name'] ?? '').startsWith('__Anonymous_') ||
          p.enfants.isNotEmpty),
      // `_xlnm.` : noms internes du tableur (zone d'impression, filtre).
      'table:named-expressions' => e.enfants
          .any((n) => !(n.attributs['table:name'] ?? '').startsWith('_xlnm.')),
      'calcext:conditional-formats' => _citeUnTexte(e),
      _ => true,
    };

// --- Feuille ---------------------------------------------------------------

/// Espaces demandées par `<text:s text:c="…"/>` dans tout le classeur : trente
/// octets peuvent en demander des milliards, feuille après feuille.
final class _Espaces {
  int _total = 0;

  void compte(int n) {
    _total += n;
    if (_total > maxSafeExtractedChars) throw const ExtractedTextTooLong();
  }
}

/// Des cases identiques : première place parmi les colonnes visibles, nombre de
/// cases, texte.
typedef _Cases = (int, int, String);

/// Des lignes identiques. `apresVide` : une ligne vide visible les précède.
typedef _Lignes = ({int fois, bool apresVide, List<_Cases> cases});

/// Une feuille lue. Les répétitions (`number-columns-repeated`) ne sont jamais
/// déroulées ici : elles ne coûtent qu'à l'écriture, sous le plafond de texte.
final class _FeuilleOds {
  _FeuilleOds(this._contexte, this._masquants, this._espaces,
      {required this.masquee});

  final ContexteTableur _contexte;
  final Set<String> _masquants;
  final _Espaces _espaces;
  final bool masquee;

  final List<_Lignes> _lignes = [];
  bool get vide => _lignes.isEmpty;

  /// Nombre de colonnes visibles parmi les `i` premières ; une case répétée
  /// 16 384 fois se juge ainsi sans parcourir ses colonnes.
  final List<int> _visibles = [0];
  int _numero = 0;
  bool _vide = false;

  void lis(NoeudOds table) => _lis(table, false);

  void _lis(NoeudOds parent, bool cache) {
    for (final e in parent.enfants) {
      switch (e.nom) {
        case 'table:table-columns' ||
              'table:table-header-columns' ||
              'table:table-column-group' ||
              'table:table-rows' ||
              'table:table-header-rows' ||
              'table:table-row-group':
          _lis(e, cache || e.attributs['table:display'] == 'false');
        case 'table:table-column':
          _colonnes(e, cache || _cachee(e, 'table-column'));
        case 'table:table-row':
          _ligne(e, masquee || cache || _cachee(e, 'table-row'));
        default:
          if (!masquee && _nonLu(e)) {
            _contexte.avertissements.add(avertPartiesIgnorees);
          }
      }
    }
  }

  bool _cachee(NoeudOds e, String famille) =>
      const {'collapse', 'filter'}.contains(e.attributs['table:visibility']) ||
      _masquants.contains('$famille/${e.attributs['table:style-name']}');

  void _colonnes(NoeudOds e, bool cache) {
    final n = _repetition(e, 'table:number-columns-repeated');
    // Une colonne déclarée après les lignes changerait leur lecture.
    if (_numero > 0 || _visibles.length - 1 + n > _colonneMax) _illisible();
    for (var i = 0; i < n; i++) {
      _visibles.add(_visibles.last + (cache ? 0 : 1));
    }
  }

  /// Colonnes visibles parmi les [n] premières ; une colonne non déclarée est
  /// visible.
  int _vues(int n) => n < _visibles.length
      ? _visibles[n]
      : _visibles.last + n - _visibles.length + 1;

  void _ligne(NoeudOds l, bool cache) {
    final fois = _repetition(l, 'table:number-rows-repeated');
    _numero += fois;
    if (_numero > _ligneMax) _illisible();
    final cases = <_Cases>[];
    var colonne = 0;
    for (final c in l.enfants) {
      final couverte = c.nom == 'table:covered-table-cell';
      if (!couverte && c.nom != 'table:table-cell') _illisible();
      final n = _repetition(c, 'table:number-columns-repeated');
      final place = _vues(colonne);
      colonne += n;
      if (colonne > _colonneMax) _illisible();
      final vues = cache || couverte ? 0 : _vues(colonne) - place;
      final texte = _valeur(c, visible: vues > 0);
      if (texte == null) {
        _contexte.masquees += fois * n;
      } else if (texte.isNotEmpty) {
        _contexte.masquees += fois * (n - vues);
        if (vues > 0) cases.add((place, vues, texte));
      }
    }
    if (cache) return;
    if (cases.isEmpty) {
      _vide = true;
      return;
    }
    _lignes.add((fois: fois, apresVide: _vide && !vide, cases: cases));
    _vide = false;
  }

  /// Écrit la feuille : même nombre de champs sur chaque ligne, sinon l'en-tête
  /// n'est plus reconnu et des noms restent en clair (P2-754).
  void ecris(TexteBorne sortie) {
    var premiere = _colonneMax;
    var fin = 0;
    for (final l in _lignes) {
      final (debut, _, _) = l.cases.first;
      final (place, n, _) = l.cases.last;
      if (debut < premiere) premiere = debut;
      if (place + n > fin) fin = place + n;
    }
    for (final l in _lignes) {
      if (l.apresVide) sortie.ecris('\n');
      for (var i = 0; i < l.fois; i++) {
        var champ = premiere;
        for (final (place, n, texte) in l.cases) {
          for (var c = place; c < place + n; c++) {
            sortie
              ..repete('\t', c - champ)
              ..ecris(texte);
            champ = c;
          }
        }
        sortie
          ..repete('\t', fin - 1 - champ)
          ..ecris('\n');
      }
    }
  }

  /// Texte de la case [c] ; vide si elle est vide, `null` si elle porte une
  /// valeur que son format cache. Une case non [visible] est seulement jugée
  /// vide ou non : elle ne signale rien d'autre.
  String? _valeur(NoeudOds c, {required bool visible}) {
    final brouillon = StringBuffer();
    var sansAffichage = true;
    for (final e in c.enfants) {
      if (e.nom == 'text:p' || e.nom == 'text:h') {
        sansAffichage = false;
        _paragraphe(e, brouillon, visible: visible);
        brouillon.write('\n');
      } else if (visible) {
        // Commentaire, dessin, tableau imbriqué : jamais dans la valeur.
        _contexte.avertissements.add(avertPartiesIgnorees);
      }
    }
    final affiche = _surUneLigne(brouillon.toString());
    final type = c.attributs['office:value-type'];
    final brut = _surUneLigne(switch (type) {
          null => '',
          'string' => c.attributs['office:string-value'] ?? '',
          'float' || 'percentage' || 'currency' => c.attributs['office:value'],
          'boolean' || 'date' || 'time' => c.attributs['office:$type-value'],
          _ => _illisible(),
        } ??
        '');

    final typee = type != null && type != 'string';
    final formule = c.attributs.containsKey('table:formula');
    // LibreOffice écrit un paragraphe vide pour une formule au résultat vide.
    final absente =
        formule && (typee ? brut.isEmpty : type == null && sansAffichage);
    if (!visible) {
      if (absente) return 'formule';
      return affiche.isEmpty && brut.isNotEmpty ? null : affiche;
    }
    if (absente) {
      throw const RefusTableur(IngestRefused(
        'Fichier .ods refusé : une formule n\'a pas de valeur enregistrée '
        '(la case afficherait un résultat que le fichier ne contient pas). '
        'Ouvrez le fichier dans votre tableur, enregistrez-le, puis '
        'recommencez.',
        code: refusValeurFormuleAbsente,
      ));
    }
    if (typee && brut.isEmpty) _illisible();
    if (formule) _contexte.avertissements.add(avertFormules);
    // Affichage vide et valeur présente : le format la cache (`;;;`). Sans
    // aucun paragraphe, en revanche, le logiciel n'a pas écrit l'affichage.
    if (!sansAffichage && affiche.isEmpty) return brut.isEmpty ? '' : null;
    return switch (type) {
      null => affiche,
      'string' => sansAffichage ? brut : affiche,
      'boolean' => switch (brut) {
          'true' => 'VRAI',
          'false' => 'FAUX',
          _ => _illisible(),
        },
      // Aucune date ne s'affiche ainsi : la recherche d'une heure n'a pas à
      // parcourir des millions de caractères.
      'date' || 'time' when affiche.length > 255 => _nonApplique(brut, affiche),
      'date' => _date(brut, affiche) ?? _nonApplique(brut, affiche),
      'time' => _heure(brut, affiche) ?? _nonApplique(brut, affiche),
      _ => _nombre(brut, affiche),
    };
  }

  String _nonApplique(String brut, String affiche) {
    _contexte.avertissements.add(avertFormats);
    return affiche.isEmpty ? brut : affiche;
  }

  String _nombre(String brut, String affiche) {
    final valeur = _general.rendre(brut);
    if (valeur.arrondi) _contexte.avertissements.add(avertArrondis);
    // Notation `E` ou colonne trop étroite (`###`) : un NIR n'y serait plus
    // reconnaissable.
    final texte = affiche.isEmpty || _sansChiffres.hasMatch(affiche)
        ? _nonApplique(valeur.texte, '')
        : affiche;
    if (_zeroPerdu.hasMatch(texte)) {
      _contexte.avertissements.add(avertZeroPerdu);
    }
    return texte;
  }

  static final FormatNombre _general = FormatNombre('General');
  static final RegExp _sansChiffres =
      RegExp(r'^(?:#+|[+-]?\d+(?:[.,]\d+)?[eE][+-]?\d+)$');
  static final RegExp _zeroPerdu = RegExp(r'^[1-9][0-9]{7,8}$');

  static final RegExp _formeDate = RegExp(r'^(\d{4})-(\d\d)-(\d\d)'
      r'(?:T(\d\d):(\d\d)(?::(\d\d)(?:[.,]\d+)?)?Z?)?$');
  static final RegExp _formeHeure =
      RegExp(r'^PT(\d{1,9})H(\d\d?)M(\d\d?)(?:[.,]\d+)?S$');

  /// Une heure dans le texte affiché : « 8:30 », « 08h30 », « 8:30:05 ».
  static final RegExp _horloge =
      RegExp(r'(\d{1,9})\s?[:hH]\s?(\d\d)(?:\s?[:mM]\s?(\d\d))?');

  /// Date en `jj/mm/aaaa` (choix D2), avec l'heure si la case la montre.
  static String? _date(String brut, String affiche) {
    final m = _formeDate.firstMatch(brut);
    if (m == null) return null;
    final jour = '${m[3]}/${m[2]}/${m[1]}';
    final horloge = _horloge.firstMatch(affiche);
    if (horloge == null && (affiche.isNotEmpty || m[4] == null)) return jour;
    return '$jour ${m[4] ?? '00'}:${m[5] ?? '00'}'
        '${horloge?[3] == null ? '' : ':${m[6] ?? '00'}'}';
  }

  /// Heure en `hh:mm`, secondes si la case les montre. `null` si la valeur et
  /// l'affichage ne se correspondent pas : une heure seule peut cacher un jour
  /// (le 12/03/1950 à 08:30 s'écrit `PT440024H30M`).
  static String? _heure(String brut, String affiche) {
    final m = _formeHeure.firstMatch(brut);
    if (m == null) return null;
    final h = int.parse(m[1]!);
    final minutes = m[2]!.padLeft(2, '0');
    final courte = '${'$h'.padLeft(2, '0')}:$minutes';
    final longue = '$courte:${m[3]!.padLeft(2, '0')}';
    if (affiche.isEmpty) return longue;
    final vue = _horloge.firstMatch(affiche);
    if (vue == null) return null;
    final a = int.parse(vue[1]!);
    if (vue[2] == minutes && (a == h || h < 24 && a % 12 == h % 12)) {
      return vue[3] == null ? courte : longue;
    }
    // « mm:ss ».
    return h == 0 && a == int.parse(minutes) && vue[3] == null ? longue : null;
  }

  void _paragraphe(NoeudOds n, StringBuffer sortie, {required bool visible}) {
    for (final e in n.contenu) {
      if (e is String) {
        sortie.write(e);
        continue;
      }
      final nom = (e as NoeudOds).nom;
      switch (nom) {
        case 'text:s':
          final c = _repetition(e, 'text:c');
          _espaces.compte(c);
          sortie.write(' ' * c);
        case 'text:tab' || 'text:line-break':
          sortie.write('\n');
        case 'text:a':
          // Le texte du lien est lu ; sa cible ne l'est pas.
          if (visible) _contexte.avertissements.add(avertPartiesIgnorees);
          _paragraphe(e, sortie, visible: visible);
        case 'text:span' || 'text:ruby' || 'text:ruby-base' || 'text:meta':
          _paragraphe(e, sortie, visible: visible);
        // Guide phonétique : il répète le texte et n'est pas dans la case.
        case 'text:ruby-text' || 'text:soft-page-break':
          break;
        default:
          if (_champs.contains(nom)) {
            _paragraphe(e, sortie, visible: visible);
          } else if (visible) {
            _contexte.avertissements.add(avertPartiesIgnorees);
          }
      }
    }
  }
}

int _repetition(NoeudOds e, String attribut) {
  final brut = e.attributs[attribut];
  if (brut == null) return 1;
  final n = int.parse(brut);
  if (n < 1) _illisible();
  return n;
}
