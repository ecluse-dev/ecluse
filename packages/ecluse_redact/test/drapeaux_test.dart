/// P2-1081 (spec P2-1067, fiche 1) : un seul point de passage pour tout ce qui
/// change la lecture d'un détecteur. La mémoire des lectures (P2-1082) aura une
/// clé faite de ces drapeaux : un drapeau lu ailleurs n'y entrerait pas, et un
/// résultat passerait d'un réglage à l'autre sans bruit.
library;

import 'dart:io';

import 'package:ecluse_redact/src/drapeaux.dart';
import 'package:test/test.dart';

const _pointDePassage = 'lib/src/drapeaux.dart';

/// Lectures de zone faites hors des détecteurs, liste fermée. Les deux vues de
/// `normalisation_du_texte.dart` changent le texte lu (la clé « texte » suffit),
/// `_cleLiaisons` change les patronymes connus (dans la clé), le budget des
/// nombres dictés ne change la lecture d'aucun détecteur.
const _zonesAdmises = {
  'lib/src/ecluse.dart': ['_cleLiaisons', '_cleBudgetDictes'],
  'lib/src/normalisation_du_texte.dart': [
    '_cleLignesSeparees',
    '_cleTemoinTableau',
  ],
};

/// Variables modifiables hors du point de passage, liste fermée : des caches et
/// des notes posées sur les entités. Aucune ne change ce qu'un détecteur lit.
const _variablesAdmises = {
  // Données de référence découpées à la première demande, aucun texte lu.
  'lib/src/heuristics/adresse_detector.dart': {'_communesLues'},
  'lib/src/heuristics/name_detector.dart': {
    // D'un texte, vidés à la fin de la lecture.
    '_communeTexte',
    '_communeMemo',
    '_debutsVoisins',
    '_finsMaxVoisins',
    '_empansVoisinsTexte',
    // D'un mot ou d'une forme : le résultat n'en dépend pas.
    '_motsPatronymes',
    '_avantParticule',
  },
  // Zone des crochets du dernier texte examiné (P2-64).
  'lib/src/identites_de_noms.dart': {'_texteExamine', '_zoneExaminee'},
  // Notes posées sur les entités, perdues avec elles.
  'lib/src/ecluse.dart': {'_ajoutsCentraux', '_nomsSousCourriel'},
  'lib/src/extension_nom.dart': {'_empanAvant'},
};

/// Champ statique ni `const` ni `final`.
final _champStatique = RegExp(
    r'\bstatic\s+(?:late\s+)?(?!const\b|final\b)[^;={}\[]*?\b(\w+)\s*(?:=(?![>=])|;)');

/// Variable de haut niveau (sans retrait) ni `const` ni `final`.
final _variableDeTete = RegExp(
    r'^(?:late\s+)?(?!const\b|final\b|import\b|export\b|library\b|part\b|typedef\b|class\b|abstract\b|sealed\b|enum\b|mixin\b|extension\b|return\b)'
    r'[A-Za-z_(][^;={}\n]*?\s(\w+)\s*(?:=(?![>=])|;)',
    multiLine: true);

/// Collection `final` modifiable, de haut niveau ou statique : remplie pendant
/// une lecture, elle vaut une variable.
final _collectionModifiable = RegExp(
    r'^(?:\s*static\s+)?(?:late\s+)?final\b[^;={}]*?\b(\w+)\s*=\s*'
    r'(?:(?:<[^;={}()]*>)?\s*(?:\{\s*\}|\[\s*\])|(?:Map|Set|List|Expando)\b[^;]*\()',
    multiLine: true);

String _sansCommentaires(String source) =>
    source.split('\n').where((l) => !l.trimLeft().startsWith('//')).join('\n');

/// Lectures directes et variables modifiables de [source], servie par
/// [chemin] : ce qui devrait passer par le point de passage.
List<String> ecarts(String chemin, String source) {
  final code = _sansCommentaires(source);
  final trouves = <String>[];
  final zones = _zonesAdmises[chemin] ?? const <String>[];
  for (final m in RegExp(r'Zone\s*\.\s*current\b').allMatches(code)) {
    final suite = code.substring(m.end);
    if (!zones.any((z) => suite.startsWith('[$z]'))) {
      trouves.add('$chemin : lecture directe de la zone');
    }
  }
  final admises = _variablesAdmises[chemin] ?? const <String>{};
  final noms = <String>{
    for (final r in [_champStatique, _variableDeTete, _collectionModifiable])
      for (final m in r.allMatches(code)) m.group(1)!,
  };
  for (final nom in noms.difference(admises)) {
    trouves.add('$chemin : variable modifiable $nom');
  }
  return trouves;
}

void main() {
  test('aucun drapeau de lecture hors du point de passage', () {
    final trouves = <String>[];
    var lus = 0;
    for (final paquet in ['.', '../ecluse_core']) {
      final fichiers = Directory('$paquet/lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final f in fichiers) {
        final chemin =
            f.path.replaceAll(r'\', '/').substring(paquet.length + 1);
        if (paquet == '.' && chemin == _pointDePassage) continue;
        lus++;
        trouves.addAll(ecarts(chemin, f.readAsStringSync()));
      }
    }
    expect(lus, greaterThan(40), reason: 'le balayage doit lire les sources');
    expect(trouves, isEmpty);
  });

  group('le test de garde voit ce qu\'on ajouterait', () {
    const chemin = 'lib/src/heuristics/neuf_detector.dart';
    const ajouts = {
      'une lecture de zone': 'bool f() => Zone.current[_cle] == true;',
      'une zone gardée dans une variable': 'final z = Zone.current;',
      'un interrupteur statique': 'class A {\n  static bool actif = true;\n}',
      'un champ statique sans valeur': 'class A {\n  static String? _vu;\n}',
      'un champ au type sur deux lignes':
          'class A {\n  static List<\n      int>? _vus;\n}',
      'une variable de haut niveau': 'var _actif = true;',
      'un entier de haut niveau': 'int _compte = 0;',
      'une mémoire statique':
          'class A {\n  static final Map<int, int> m = {};\n}',
      'une mémoire de haut niveau': 'final _vus = <String>{};',
    };
    for (final MapEntry(key: nom, value: source) in ajouts.entries) {
      test(nom, () => expect(ecarts(chemin, source), isNotEmpty));
    }

    test('une zone admise ne l\'est que dans son fichier', () {
      const lecture = 'final a = Zone.current[_cleLiaisons];';
      expect(ecarts('lib/src/ecluse.dart', lecture), isEmpty);
      expect(ecarts(chemin, lecture), isNotEmpty);
    });

    test('constantes, méthodes et accesseurs ne sont pas signalés', () {
      const source = '''
const a = 1;
final Object _cle = Object();
class A {
  static const b = 2;
  static final RegExp r = RegExp('x');
  static Set<String> get s => _s;
  static (int, int) f(int x) => (x, x);
  static void g({int? y}) {}
  static void h(String t, [bool defaut = false, int n = 27]) {}
}''';
      expect(ecarts(chemin, source), isEmpty);
    });
  });

  test('chaque interrupteur du point de passage entre dans etat()', () {
    final source = _sansCommentaires(File(_pointDePassage).readAsStringSync());
    final champs = [
      for (final m in _champStatique.allMatches(source)) m.group(1)!
    ];
    final etat =
        RegExp(r'static String etat\(\)[^;]*;').firstMatch(source)!.group(0)!;
    // `coupeTitreAppliquee` est un effet de la lecture, pas un réglage.
    for (final champ in champs.where((c) => c != 'coupeTitreAppliquee')) {
      expect(etat, matches(RegExp('\\b$champ\\b')), reason: champ);
    }
    expect(champs, hasLength(11));
  });

  test('basculer un réglage change etat(), et lui seul', () {
    final reglages = <(bool Function(), void Function(bool))>[
      (() => Interrupteurs.regleProf, (v) => Interrupteurs.regleProf = v),
      (() => Interrupteurs.coupeTitre, (v) => Interrupteurs.coupeTitre = v),
      (
        () => Interrupteurs.regleParticule,
        (v) => Interrupteurs.regleParticule = v
      ),
      (() => Interrupteurs.regleListe, (v) => Interrupteurs.regleListe = v),
      (
        () => Interrupteurs.regleIntroducteur,
        (v) => Interrupteurs.regleIntroducteur = v
      ),
      (
        () => Interrupteurs.regleEtiquette,
        (v) => Interrupteurs.regleEtiquette = v
      ),
      (
        () => Interrupteurs.lectureDesVoisins,
        (v) => Interrupteurs.lectureDesVoisins = v
      ),
      (() => Interrupteurs.filetEnCours, (v) => Interrupteurs.filetEnCours = v),
      (() => Interrupteurs.gardeSuite, (v) => Interrupteurs.gardeSuite = v),
      (
        () => Interrupteurs.enVerification,
        (v) => Interrupteurs.enVerification = v
      ),
    ];
    final depart = Interrupteurs.etat();
    final vus = <String>{depart};
    for (final (lire, ecrire) in reglages) {
      final avant = lire();
      ecrire(!avant);
      try {
        expect(vus.add(Interrupteurs.etat()), isTrue);
      } finally {
        ecrire(avant);
      }
    }
    expect(Interrupteurs.etat(), depart);
  });
}
