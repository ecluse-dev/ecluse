import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-440, 3e reprise de #793 (rapport de la sonde, 3e passage) : trois
/// défauts de la règle « particule en capitales », écrits d'abord en tests.
///
/// 1. Mode Dossier : « Claire DE FABRE est venue. » puis « De Fabre rappelle. »
///    laissait « De » en clair (`main` le masquait) : l'état du dossier de
///    `main` (patronyme « DE » retenu) n'était plus celui de la lecture sans
///    règle.
/// 2. Fusion d'empans : « Claire DE FABRE » répété ne donnait qu'UNE entité.
///    Seuls des empans qui se chevauchent interagissent ; deux personnes
///    voisines n'ont jamais le même jeton.
/// 3. Coût : × 72 à 16 Kio, quadratique ; il doit rester linéaire.
///
/// Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM), puis restauration.
void main() {
  const noms = <(String, String)>[
    ('DE FABRE', 'De Fabre'),
    ('LE GALL', 'Le Gall'),
    ('DU PONT', 'Du Pont'),
    ('DE LA ROCHE', 'De La Roche'),
    ('VAN DER BERG', 'Van Der Berg'),
    ('DA SILVA', 'Da Silva'),
    ('EL AMRANI', 'El Amrani'),
    ('LE FORT', 'Le Fort'),
    ('LA FONTAINE', 'La Fontaine'),
    ('DES ROCHES', 'Des Roches'),
  ];
  const formes = <String>[
    '{T} Pierre a appelé.',
    '{T} rappelle.',
    '{T}, Pierre.',
    'Vu {T} hier.',
    '{T} Thomas ?',
  ];

  group('1. mode Dossier : la seconde mention garde sa particule', () {
    for (final (cap, titre) in noms) {
      for (final forme in formes) {
        final m2 = forme.replaceAll('{T}', titre);
        test('Claire $cap | $m2', () async {
          final d = Dossier();
          await Ecluse.redact('Claire $cap est venue.', dossier: d);
          final r = await Ecluse.redact(m2, dossier: d);
          // Première particule et patronyme : ce que `main` masquait toujours.
          // Une particule du milieu (« La » de « De La Roche ») restait lisible
          // sur `main` pour « <Nom> Pierre » : pas de régression, pas de gain.
          final mots = titre.split(' ');
          for (final mot in [mots.first, mots.last]) {
            expect(
              r.maskedText.contains(mot),
              isFalse,
              reason: '« $mot » en clair : ${r.maskedText}',
            );
          }
          expect(d.restore(r.maskedText), m2);
        });
      }
    }

    test('« de fabre » en minuscules : comme main (état « de » retenu)',
        () async {
      final d = Dossier();
      await Ecluse.redact('Claire DE FABRE est venue.', dossier: d);
      final r = await Ecluse.redact('de fabre rappelle.', dossier: d);
      expect(r.maskedText, isNot(contains('de fabre')));
      expect(d.restore(r.maskedText), 'de fabre rappelle.');
    });

    test('patronyme seul d\'un message suivant : masqué', () async {
      final d = Dossier();
      await Ecluse.redact('Claire DE FABRE est venue.', dossier: d);
      final r = await Ecluse.redact('FABRE rappelle.', dossier: d);
      expect(r.maskedText, isNot(contains('FABRE')));
    });
  });

  group('2. fusion : deux personnes, deux jetons', () {
    test('Claire DE FABRE Jean DUBOIS : deux entités, deux jetons', () async {
      const t = 'Claire DE FABRE Jean DUBOIS';
      final r = await Ecluse.redact(t);
      expect(r.entities.length, greaterThanOrEqualTo(2));
      expect(r.maskedText, isNot(contains('DUBOIS')));
      expect(r.maskedText, isNot(contains('FABRE')));
      final jetons = RegExp(r'\[NOM_\d+(?:\.\d+)?\]')
          .allMatches(r.maskedText)
          .map((m) => m.group(0))
          .toSet();
      expect(jetons.length, greaterThanOrEqualTo(2), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('Claire DE FABRE Pierre DE FABRE Marie DE FABRE : trois jetons',
        () async {
      const t = 'Claire DE FABRE Pierre DE FABRE Marie DE FABRE';
      final r = await Ecluse.redact(t);
      final jetons = RegExp(r'\[NOM_\d+(?:\.\d+)?\]')
          .allMatches(r.maskedText)
          .map((m) => m.group(0))
          .toList();
      expect(jetons.toSet().length, 3, reason: r.maskedText);
      expect(r.maskedText, isNot(contains('FABRE')));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('Jean DUBOIS ne devient pas une variante de Claire', () async {
      const t = 'Claire DE FABRE Jean DUBOIS. Jean DUBOIS rappelle.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('DUBOIS')));
      expect(r.maskedText, isNot(contains('FABRE')));
      // « Claire » et « Jean » : deux personnes, aucun jeton `[NOM_1.x]` pour
      // Jean (les variantes appartiennent à la personne du jeton de base).
      expect(
        RegExp(r'\[NOM_1\.\d+\]').hasMatch(r.maskedText),
        isFalse,
        reason: r.maskedText,
      );
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('1 024 mentions répétées : 1 024 entités (comme main)', () async {
      final t = List.filled(1024, 'Claire DE FABRE').join(' ');
      final e = const NameDetector().detect(t);
      expect(e.length, 1024);
      final r = await Ecluse.redact(t);
      expect(r.entities.length, 1024);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });

    test('empans contigus ou séparés d\'un blanc : jamais fusionnés', () {
      const t = 'Claire DE FABRE Pierre DUBOIS';
      final e = const NameDetector().detect(t)
        ..sort((a, b) => a.start - b.start);
      for (var i = 1; i < e.length; i++) {
        expect(e[i].start, greaterThanOrEqualTo(e[i - 1].end));
      }
      expect(e.length, greaterThanOrEqualTo(2));
    });
  });

  group('3. coût linéaire', () {
    String rep(String unite, int octets) {
      final b = StringBuffer();
      while (b.length < octets) {
        b.write(unite);
      }
      return b.toString().substring(0, octets);
    }

    Future<int> mesure(String texte) async {
      final sw = Stopwatch()..start();
      await Ecluse.redact(texte);
      return sw.elapsedMilliseconds;
    }

    for (final unite in [
      'Claire DE FABRE ',
      'Claire DE FABRE est venue lundi. Le dossier de Pierre LE GALL est '
          'clos. Mme Martin appelle. Rendez-vous avec DU PONT Marie. ',
    ]) {
      test('croissance linéaire de 4 à 64 Kio ($unite)', () async {
        // Mise en température du chargement paresseux des tables.
        await Ecluse.redact(rep(unite, 2048));
        final t4 = await mesure(rep(unite, 4 * 1024));
        final t16 = await mesure(rep(unite, 16 * 1024));
        final t64 = await mesure(rep(unite, 64 * 1024));
        final base = t4 < 30 ? 30 : t4;
        // Linéaire : × 16 de 4 à 64 Kio ; quadratique : × 256 (la tête de la
        // reprise 2 : 64 Kio ≈ 2 minutes). Marge large pour une machine chargée.
        expect(t64, lessThan(base * 64),
            reason: '4 Kio $t4 ms, 16 Kio $t16 ms, '
                '64 Kio $t64 ms');
        expect(t64, lessThan(15000));
        final base16 = t16 < 30 ? 30 : t16;
        expect(t64, lessThan(base16 * 24),
            reason: '16 Kio $t16 ms, 64 Kio '
                '$t64 ms');
      });
    }
  });
}
