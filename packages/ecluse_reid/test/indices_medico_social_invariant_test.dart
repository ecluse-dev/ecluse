import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

import 'temoins_sonde_840.dart';

/// Invariant de P2-481 (reprise 3/5, « additif par construction ») : les
/// signalements de la tête sont ceux de `main`, moins ceux qu'une liste fermée
/// d'exclusions retire, plus les formes nouvelles. Ce test garde une **copie
/// de l'extracteur de `main`** (P2-471, avant P2-481) et vérifie, sur tous les
/// témoins des trois passages de la sonde de #840 et sur un balayage généré,
/// qu'aucun signalement de `main` n'est perdu hors de cette liste. Textes
/// synthétiques, jamais de donnée réelle.

// --- Copie de l'extracteur de `main` (ne pas « corriger ») -----------------

const _avant = r'(?<![\p{L}\p{N}])';
const _apres = r'(?![\p{L}\p{N}])';
const _apos = r"['’ʼ]";

RegExp _insensible(List<String> formes) => RegExp(
      '$_avant(?:${formes.join('|')})$_apres',
      unicode: true,
      caseSensitive: false,
    );

final _fonctionsMain = _insensible([
  '(?:moniteurs?|monitrices?)\\s+d${_apos}ateliers?',
  r'(?:moniteurs?\s+[ée]ducateurs?|monitrices?\s+[ée]ducatrices?)',
  r'[ée]ducat(?:eurs?|rices?)\s+(?:techniques?\s+)?sp[ée]cialis[ée]e?s?',
  r'r[ée]f[ée]rente?s?\s+[ée]ducati(?:fs?|ves?)',
  r'mandataires?\s+judiciaires?',
  r'tuteurs?',
  r'tutrices?',
  r'curateurs?',
  r'curatrices?',
]);
final _siglesMain = RegExp('$_avant(?:AES|AMP)$_apres', unicode: true);
final _protectionsMain = _insensible([
  r'mesures?\s+de\s+protection(?:\s+juridique)?',
  r'protection\s+juridique\s+des\s+majeurs',
  r'tutelles?',
  r'curatelles?',
  r'sauvegarde\s+de\s+justice',
  r'habilitation\s+familiale',
]);

List<IndiceMedicoSocial> extraireMain(String text) {
  final bruts = <IndiceMedicoSocial>[
    for (final m in _fonctionsMain.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _siglesMain.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.fonction, start: m.start, end: m.end),
    for (final m in _protectionsMain.allMatches(text))
      IndiceMedicoSocial(
          type: TypeIndiceMedicoSocial.mesureProtection,
          start: m.start,
          end: m.end),
  ]..sort((a, b) {
      final c = a.start.compareTo(b.start);
      return c != 0 ? c : (b.end - b.start).compareTo(a.end - a.start);
    });
  final retenus = <IndiceMedicoSocial>[];
  for (final i in bruts) {
    if (retenus.isEmpty || i.start >= retenus.last.end) retenus.add(i);
  }
  return retenus;
}

// --- Oracle de la liste d'exclusions (écrit à part du code testé) ----------

final _tuteurStageProjet = RegExp(
  r'^(?:tuteurs?|tutrices?|curateurs?|curatrices?)$',
  caseSensitive: false,
);
final _suiteStage = RegExp(
  r"^[ \t ]+de[ \t ]+(?:la[ \t ]+|l['’ʼ])?stages?(?![\p{L}\p{N}])",
  unicode: true,
  caseSensitive: false,
);
final _suiteProjet = RegExp(
  r"^[ \t ]+de[ \t ]+(?:la[ \t ]+|l['’ʼ])?projets?(?![\p{L}\p{N}])",
  unicode: true,
  caseSensitive: false,
);

/// Vrai si la perte de [i] (signalement de `main` absent de la tête) est
/// couverte par la liste fermée d'exclusions.
bool perteAutorisee(String text, IndiceMedicoSocial i) {
  final mot = text.substring(i.start, i.end);
  final suite = text.substring(i.end);
  if (i.type == TypeIndiceMedicoSocial.fonction) {
    return _tuteurStageProjet.hasMatch(mot) &&
        (_suiteStage.hasMatch(suite) || _suiteProjet.hasMatch(suite));
  }
  if (mot.toLowerCase() != 'tutelle') return false;
  // Phrase de « tutelle » : depuis la dernière fin de phrase avant elle.
  final avant = text.substring(0, i.start);
  final cut = avant.lastIndexOf(RegExp(r'[.!?]'));
  final phrase = avant.substring(cut + 1).trimLeft();
  final ouverture = RegExp(
    r"^(?:l['’ʼ]\s?(?:établissement|etablissement|association|organisme)s?|"
    r'le\s+services?|la\s+structures?)(?![\p{L}\p{N}])',
    unicode: true,
    caseSensitive: false,
  ).firstMatch(phrase);
  if (ouverture == null) return false;
  final entre = phrase.substring(ouverture.end);
  // Aucun saut de ligne ni tiret entre l'ouverture et « sous tutelle ».
  if (RegExp(r'[\r\n\u000B\u000C\u0085  \-‐-―−]').hasMatch(entre)) {
    return false;
  }
  return RegExp(r'sous\s+(?:la\s+)?$', caseSensitive: false).hasMatch(entre);
}

bool contient(List<IndiceMedicoSocial> l, IndiceMedicoSocial x) =>
    l.any((i) => i.type == x.type && i.start == x.start && i.end == x.end);

/// Pertes non autorisées de [t] : signalements de `main` absents de la tête.
List<String> pertes(String t) => [
      for (final i in extraireMain(t))
        if (!contient(extraireIndicesMedicoSocial(t), i) &&
            !perteAutorisee(t, i))
          '${i.type.name} ${i.start}-${i.end}',
    ];

void main() {
  group('invariant additif : aucun signalement de main perdu hors exclusions',
      () {
    for (final (nom, liste) in [
      ('témoins du 1er passage de la sonde', temoinsSondePassage1),
      ('témoins du 2e passage de la sonde', temoinsSondePassage2),
      ('témoins du 3e passage de la sonde', temoinsSondePassage3),
      ('variantes d’espacement', temoinsVariantes),
    ]) {
      test(nom, () {
        expect(liste, isNotEmpty);
        for (final t in liste) {
          expect(pertes(t), isEmpty, reason: t);
        }
      });
    }

    test('balayage généré : formes × séparateurs × voisins', () {
      const debuts = [
        '',
        'Hugo Delmas est suivi. ',
        'Mme Varenne, 39100 Dole - ',
        'Le résident de\n',
        'Le résident de ',
        'Nom : DELMAS\n',
        '• ',
        '- ',
      ];
      const etablissements = [
        "l'IME",
        'le foyer Les Tilleuls',
        "L'établissement",
        "L'association Les Genêts",
        'Le service',
        'La structure',
        "l'établissement",
        'Foyer',
      ];
      const liens = [' ', '\n', ' - ', ' – ', ', ', ' et ', ' • ', ' '];
      const verbes = [
        'est sous tutelle',
        'placé sous tutelle',
        'placée sous la tutelle',
        'reste sous tutelle administrative',
        'demeure sous tutelle',
      ];
      const cibles = [
        "de l'État",
        'du département',
        'de la mairie',
        "de l'ARS",
        'du ministère public',
        'de la collectivité',
        'de Mme Varenne',
      ];
      const fins = ['.', '', ', Mme Varenne est sous curatelle.', '\nSuite'];
      var n = 0;
      for (final d in debuts) {
        for (final e in etablissements) {
          for (final l in liens) {
            for (final v in verbes) {
              for (final c in cibles) {
                for (final f in fins) {
                  final t = '$d$e$l$v $c$f';
                  n++;
                  final p = pertes(t);
                  if (p.isNotEmpty) fail('perte $p : $t');
                }
              }
            }
          }
        }
      }
      expect(n, greaterThan(40000));
    });

    test('balayage généré : fonctions et mesures × suites', () {
      const mots = [
        'tuteur',
        'Tutrice',
        'curateur',
        'CURATRICE',
        'mandataire judiciaire',
        'mesure de protection',
        'mesure de protection juridique',
        'sauvegarde de justice',
        'habilitation familiale',
        'curatelle',
        'tutelle',
        "moniteur d'atelier",
        'éducateur spécialisé',
        'AES',
        'AMP',
        'moniteur éducateur',
        'moniteur\néducateur',
      ];
      const suites = [
        '',
        ' de stage',
        ' de la stage',
        " de l'stage",
        ' de projet',
        ' de projet a validé',
        ' de projet de vie',
        ' de projet personnalisé',
        ' de projet de Mme Varenne',
        ' des données',
        ' contre le froid',
        ' de Mme Varenne',
        ' du musée',
        ' en bois',
        ' de la stagiaire',
        ' de stage Hugo Delmas',
        ' de projets',
      ];
      const avants = ['', 'Le ', 'Sous ', 'sous ', 'Mme Varenne, ', 'Hugo - '];
      var n = 0;
      for (final a in avants) {
        for (final m in mots) {
          for (final s in suites) {
            final t = '$a$m$s.';
            n++;
            final p = pertes(t);
            if (p.isNotEmpty) fail('perte $p : $t');
          }
        }
      }
      expect(n, greaterThan(1500));
    });
  });

  group('la liste fermée retire bien ce qu’elle annonce', () {
    test('tuteur / curateur de stage ou de projet', () {
      for (final t in [
        'Le tuteur de stage a validé la convention.',
        'La tutrice de projet est absente.',
        "Le curateur de l'stage est absent.",
      ]) {
        expect(extraireMain(t), isNotEmpty, reason: t);
        expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
      }
    });
    test('sous tutelle d’une institution en tête de phrase', () {
      const t = "L'établissement Les Genêts est sous tutelle de l'ARS.";
      expect(extraireMain(t), hasLength(1));
      expect(extraireIndicesMedicoSocial(t), isEmpty);
    });
  });

  group('formes nouvelles : trait d’union collé, et seulement elles', () {
    test('moniteur-éducateur (-, U+2010, U+2011) : signalé, absent de main',
        () {
      for (final f in [
        'moniteur-éducateur',
        'Monitrice-éducatrice',
        'moniteurs-éducateurs',
        'moniteur‐éducateur',
        'moniteur‑éducateur',
      ]) {
        final t = 'Hugo Delmas est suivi par le $f du groupe.';
        expect(extraireMain(t), isEmpty, reason: f);
        final r = extraireIndicesMedicoSocial(t);
        expect(r, hasLength(1), reason: f);
        expect(t.substring(r.single.start, r.single.end), f, reason: f);
      }
    });

    test('puce, tiret isolé, saut de ligne : ni main ni tête', () {
      for (final t in [
        'Métiers :\n- moniteur\n- éducateur',
        'Métiers : moniteur - éducateur - psychologue',
        'moniteur- éducateur',
        'moniteur -éducateur',
        'moniteur--éducateur',
      ]) {
        expect(extraireMain(t), isEmpty, reason: t);
        expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
      }
    });

    test('une forme nouvelle ne recouvre jamais un signalement conservé', () {
      const t = 'Le moniteur-éducateur spécialisé et le référent éducatif.';
      final r = extraireIndicesMedicoSocial(t);
      for (final i in extraireMain(t)) {
        expect(contient(r, i), isTrue);
      }
      for (var k = 1; k < r.length; k++) {
        expect(r[k].start, greaterThanOrEqualTo(r[k - 1].end));
      }
    });
  });
}
