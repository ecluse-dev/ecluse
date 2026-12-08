import 'dart:convert';
import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// P2-445 : date de naissance relâchée sur demande, date de référence
/// injectée. Toutes les dates sont synthétiques.
const ReferenceDate ref = (2026, 12, 8);

Future<RedactResult> masque(String texte, {EcluseReference? risque}) =>
    Ecluse.redact(texte, riskReference: risque);

void main() {
  group('lecture des formes du détecteur', () {
    const cas = <String, (String, String, String, String)>{
      // texte → (mois-année, année, tranche, décennie)
      'Elle est née le 14/03/1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14-03-1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14.03.1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14 / 03 / 1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14 03 1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 1958-03-14.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14 mars 1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 1er mars 1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14 MARS 1958.': (
        'mars 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'Il est né le 14 janv. 1958.': (
        'janvier 1958',
        '1958',
        '65-69 ans',
        'années 1950'
      ),
      'DOB: 14 March 1958': ('mars 1958', '1958', '65-69 ans', 'années 1950'),
      'Date de naissance : 14/03/1930': (
        'mars 1930',
        '1930',
        '85 ans et plus',
        'années 1930'
      ),
    };
    cas.forEach((texte, attendu) {
      test(texte, () async {
        final r = await masque(texte);
        final p = proposerGeneralisationsDates(r, reference: ref);
        expect(p.refusees, isEmpty);
        expect(p.suggestions, hasLength(1));
        final s = p.suggestions.single;
        expect(s.libelle(PalierDate.moisAnnee), attendu.$1);
        expect(s.libelle(PalierDate.annee), attendu.$2);
        expect(s.libelle(PalierDate.trancheAge), attendu.$3);
        expect(s.libelle(PalierDate.decennie), attendu.$4);
        expect(s.paliers, PalierDate.values);
      });
    });

    test('âge à la veille et le jour de l\'anniversaire', () async {
      final r = await masque('Née le 09/12/1961.');
      final veille = proposerGeneralisationsDates(r, reference: (2026, 12, 8));
      final jour = proposerGeneralisationsDates(r, reference: (2026, 12, 9));
      expect(veille.suggestions.single.libelle(PalierDate.trancheAge),
          '60-64 ans');
      expect(
          jour.suggestions.single.libelle(PalierDate.trancheAge), '65-69 ans');
    });
  });

  group('refus avec motif, jeton laissé en place', () {
    test('année sur deux chiffres : siècle ambigu', () async {
      final r = await masque('Né le 14/03/58.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.suggestions, isEmpty);
      expect(p.refusees.single.motif, contains('deux chiffres'));
      expect(p.refusees.single.jeton, '[DATE_NAISSANCE_1]');
    });

    test('jour inexistant', () async {
      final r = await masque('Né le 31/04/1958.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.refusees.single.motif, contains('inexistante'));
    });

    test('mois 13', () async {
      final r = await masque('Né le 14/13/1958.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.refusees.single.motif, contains('inexistante'));
    });

    test('postérieure à la référence', () async {
      final r = await masque('Née le 09/12/2026.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.suggestions, isEmpty);
      expect(p.refusees.single.motif, contains('postérieure'));
    });

    test('le jour même de la référence est accepté', () async {
      final r = await masque('Née le 08/12/2026.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.suggestions.single.libelle(PalierDate.trancheAge), '0-4 ans');
    });

    test('mois inconnu ou valeur absente de la table', () async {
      final r = await masque('Né le 14 mars 1958.');
      final vide = RedactResult(
          maskedText: r.maskedText,
          mapping: TableDeCorrespondance.depuis(
              {'[DATE_NAISSANCE_1]': '14 smarch 1958'}),
          entities: r.entities);
      final p = proposerGeneralisationsDates(vide, reference: ref);
      expect(p.refusees.single.motif, contains('illisible'));
      final sans = RedactResult(
          maskedText: r.maskedText,
          mapping:
              TableDeCorrespondance.depuis({'[DATE_NAISSANCE_1]': '14/03/1958'})
                ..vider(),
          entities: r.entities);
      // Table vidée : plus de jeton de date, donc rien à proposer ni à refuser.
      expect(proposerGeneralisationsDates(sans, reference: ref).suggestions,
          isEmpty);
    });

    test('date de référence invalide : message fixe', () async {
      final r = await masque('Né le 14/03/1958.');
      expect(
          () => proposerGeneralisationsDates(r, reference: (2026, 2, 30)),
          throwsA(isA<ArgumentError>().having(
              (e) => e.toString(), 'message', isNot(contains('2026')))));
    });

    test('aucun message ni toString ne contient la date', () async {
      final r = await masque('Né le 14/03/1958.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      final s = p.suggestions.single;
      for (final t in [
        s.toString(),
        p.suggestions.toString(),
        DateRefusee(jeton: '[DATE_NAISSANCE_1]', motif: 'x').toString(),
      ]) {
        expect(t, isNot(contains('1958')));
        expect(t, isNot(contains('mars')));
      }
      try {
        appliquerGeneralisationsDates(r, [ChoixDate(s, PalierDate.trancheAge)],
            reference: (2030, 1, 1));
        fail('attendu : refus (libellé de tranche d\'âge changé)');
      } on GeneralisationException catch (e) {
        expect('$e', isNot(contains('1958')));
      }
    });
  });

  group('application', () {
    test('« née le » devient « née en 1958 »', () async {
      final r = await masque('Mme Dupond est née le 14/03/1958 à Rioz.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref);
      expect(g.maskedText, contains('est née en 1958 à'));
      expect(g.maskedText, isNot(contains('[DATE_NAISSANCE')));
      expect(g.maskedText, isNot(contains('14/03')));
    });

    test('quatre paliers, deux occurrences du même jeton', () async {
      final r = await masque(
          'Née le 14/03/1958. Rappel : née le 14/03/1958, dossier clos.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      expect(s.positions, hasLength(2));
      String rend(PalierDate p) =>
          appliquerGeneralisationsDates(r, [ChoixDate(s, p)], reference: ref)
              .maskedText;
      expect(rend(PalierDate.moisAnnee), contains('née en mars 1958,'));
      expect(rend(PalierDate.decennie),
          'Née dans les années 1950. Rappel : née dans les années 1950, dossier clos.');
      expect(rend(PalierDate.trancheAge),
          'Née il y a 65-69 ans. Rappel : née il y a 65-69 ans, dossier clos.');
      for (final p in PalierDate.values) {
        expect(rend(p), isNot(contains('14')));
      }
    });

    test('sans « le » : libellé seul', () async {
      final r = await masque('Date de naissance : 14/03/1958');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref);
      expect(g.maskedText, 'Date de naissance : 1958');
    });

    test('deux personnes, deux jetons, un seul généralisé', () async {
      final r =
          await masque('Mme A, née le 14/03/1958. M. B, né le 02/07/1971.');
      final p = proposerGeneralisationsDates(r, reference: ref);
      expect(p.suggestions, hasLength(2));
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(p.suggestions.first, PalierDate.annee)],
          reference: ref);
      expect(g.maskedText, contains('née en 1958'));
      expect(g.maskedText, contains('[DATE_NAISSANCE_2]'));
    });

    test('rien ne bouge : résultat d\'origine, table et jetons', () async {
      final r = await masque('Née le 14/03/1958, tél. 06 12 34 56 78.');
      final avant = r.maskedText;
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref);
      expect(r.maskedText, avant);
      expect(r.mapping['[DATE_NAISSANCE_1]'], '14/03/1958');
      expect(g.maskedText, contains('[TELEPHONE_1]'));
      expect(g.mapping, same(r.mapping));
      expect(g.entities, r.entities);
    });

    test('restauration : la forme généralisée est rendue, le reste exact',
        () async {
      final r =
          await masque('Mme Dupond, née le 14/03/1958, tél. 06 12 34 56 78.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref);
      final rendu = Ecluse.restore(g.maskedText, g.mapping);
      expect(rendu, contains('née en 1958'));
      expect(rendu, contains('06 12 34 56 78'));
      expect(rendu, isNot(contains('14/03/1958')));
    });

    test('aucun choix : résultat rendu tel quel', () async {
      final r = await masque('Née le 14/03/1958.');
      expect(
          identical(
              appliquerGeneralisationsDates(r, const [], reference: ref), r),
          isTrue);
    });
  });

  group('refus à l\'application', () {
    test('texte masqué modifié depuis la proposition', () async {
      final r = await masque('Née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final autre = RedactResult(
          maskedText: 'Bonjour. ${r.maskedText}',
          mapping: r.mapping,
          entities: r.entities);
      expect(
          () => appliquerGeneralisationsDates(
              autre, [ChoixDate(s, PalierDate.annee)],
              reference: ref),
          throwsA(isA<GeneralisationException>()));
    });

    group('occurrences du jeton différentes de la proposition', () {
      // Sonde de #795, cas (d) : une occurrence ajoutée après la proposition
      // n'était pas refusée et se restaurait en date exacte.
      const jeton = '[DATE_NAISSANCE_1]';

      Future<void> refuse(
          String initial, String modifie, PalierDate palier) async {
        final r = await masque(initial);
        final s =
            proposerGeneralisationsDates(r, reference: ref).suggestions.first;
        final autre = RedactResult(
            maskedText: modifie.replaceAll('@', s.jeton),
            mapping: r.mapping,
            entities: r.entities);
        expect(
            () => appliquerGeneralisationsDates(autre, [ChoixDate(s, palier)],
                reference: ref),
            throwsA(isA<GeneralisationException>()
                .having((e) => e.message, 'message', isNot(contains('1958')))
                .having((e) => e.message, 'message', isNot(contains('14')))));
      }

      // Sonde de #795 (2e passage), cas RESTAURATION (d) : le contrôle ne
      // comptait que le jeton exact ; une forme que `Ecluse.restore` accepte
      // (casse, blancs, soulignements, échappements) ajoutée après la
      // proposition était acceptée puis restaurée en date exacte. Le contrôle
      // doit compter avec la même reconnaissance que la restauration.
      const formesTolerees = <String, String>{
        'minuscules': '[date_naissance_1]',
        'blancs intérieurs': '[ DATE_NAISSANCE_1 ]',
        'espaces à la place des soulignements': '[DATE NAISSANCE 1]',
        'un seul soulignement remplacé': '[DATE_NAISSANCE 1]',
        'espace après le premier mot': '[DATE_ NAISSANCE_1]',
        'soulignement doublé': '[DATE__NAISSANCE_1]',
        'sans soulignement': '[DATENAISSANCE1]',
        'crochets et soulignements échappés': r'\[DATE\_NAISSANCE\_1\]',
        'fermante échappée seule': r'[DATE_NAISSANCE_1\]',
        'mélange casse, blancs, échappement': r'\[ Date \_Naissance 1 \]',
        'retours à la ligne intérieurs': '[\nDATE_NAISSANCE_1\n]',
      };
      for (final e in formesTolerees.entries) {
        test('forme tolérée ajoutée (${e.key}) : refusée', () async {
          final r = await masque('Née le 14/03/1958.');
          final s = proposerGeneralisationsDates(r, reference: ref)
              .suggestions
              .single;
          final autre = RedactResult(
              maskedText: '${r.maskedText} Copie : ${e.value}',
              mapping: r.mapping,
              entities: r.entities);
          // La forme est bien restaurée en date exacte par la restauration.
          expect(
              Ecluse.restore(e.value, autre.mapping), contains('14/03/1958'));
          expect(
              () => appliquerGeneralisationsDates(
                  autre, [ChoixDate(s, PalierDate.annee)], reference: ref),
              throwsA(isA<GeneralisationException>()
                  .having((x) => x.message, 'message', isNot(contains('1958')))
                  .having((x) => x.message, 'message',
                      isNot(contains('naissance')))));
        });
      }

      test('forme tolérée au milieu d\'un mot ou d\'une phrase : refusée',
          () async {
        await refuse('Née le 14/03/1958.', 'Née le @, voir [date naissance 1].',
            PalierDate.decennie);
        await refuse('Née le 14/03/1958.', '[Date_Naissance_1] puis @.',
            PalierDate.moisAnnee);
      });

      test('formes que la restauration ne reconnaît pas : acceptées', () async {
        // Témoin : le contrôle ne refuse que ce qui se restaurerait.
        final r = await masque('Née le 14/03/1958.');
        final s =
            proposerGeneralisationsDates(r, reference: ref).suggestions.single;
        for (final ajout in [
          '[DATE_NAISSANCE_10]',
          '[DATE_NAISSANCE_01]',
          '[DATE_NAISSANCE_1.2]',
          'DATE_NAISSANCE_1',
        ]) {
          final autre = RedactResult(
              maskedText: '${r.maskedText} $ajout',
              mapping: r.mapping,
              entities: r.entities);
          expect(Ecluse.restore(ajout, autre.mapping),
              isNot(contains('14/03/1958')),
              reason: 'forme non restaurée : $ajout');
          final sortie = appliquerGeneralisationsDates(
              autre, [ChoixDate(s, PalierDate.annee)],
              reference: ref);
          expect(sortie.maskedText, contains('1958'));
        }
      });

      test(
          'forme tolérée présente dès la proposition : la proposition la '
          'refuse', () async {
        final r = await masque('Née le 14/03/1958.');
        final ajoute = RedactResult(
            maskedText: '${r.maskedText} Copie : [date_naissance_1]',
            mapping: r.mapping,
            entities: r.entities);
        final p = proposerGeneralisationsDates(ajoute, reference: ref);
        expect(p.suggestions, isEmpty);
        expect(p.refusees, hasLength(1));
      });

      test('occurrence ajoutée à la fin', () async {
        expect(jeton, contains('DATE_NAISSANCE'));
        await refuse(
            'Née le 14/03/1958.', 'Née le @. Encore @.', PalierDate.annee);
      });

      test('occurrence ajoutée au début', () async {
        await refuse(
            'Née le 14/03/1958.', '@ puis née le @.', PalierDate.moisAnnee);
      });

      test('occurrence retirée', () async {
        await refuse('Née le 14/03/1958. Rappel : née le 14/03/1958.',
            'Née le @. Rappel : née le 1.', PalierDate.annee);
      });

      test('occurrence déplacée (même nombre, autres positions)', () async {
        await refuse('Née le 14/03/1958. Suite du dossier.',
            'Suite du dossier. Née le @.', PalierDate.decennie);
      });

      test('occurrence dupliquée', () async {
        await refuse('Née le 14/03/1958. Rappel : née le 14/03/1958.',
            'Née le @. Rappel : née le @. Et @.', PalierDate.trancheAge);
      });

      test('jeton d\'une autre date mis à la place du jeton proposé', () async {
        final r =
            await masque('Né le 14/03/1958 ; sa sœur, née le 02/06/1960.');
        final props = proposerGeneralisationsDates(r, reference: ref);
        expect(props.suggestions, hasLength(2));
        final a = props.suggestions[0];
        final b = props.suggestions[1];
        final permute = RedactResult(
            maskedText: r.maskedText
                .replaceAll(a.jeton, '@@')
                .replaceAll(b.jeton, a.jeton)
                .replaceAll('@@', b.jeton),
            mapping: r.mapping,
            entities: r.entities);
        expect(
            () => appliquerGeneralisationsDates(
                permute, [ChoixDate(a, PalierDate.annee)],
                reference: ref),
            throwsA(isA<GeneralisationException>()));
      });

      test('résultat périmé : jeton ajouté, restauration non exacte', () async {
        final r = await masque('Née le 14/03/1958.');
        final s =
            proposerGeneralisationsDates(r, reference: ref).suggestions.single;
        final autre = RedactResult(
            maskedText: '${r.maskedText} Copie : ${s.jeton}',
            mapping: r.mapping,
            entities: r.entities);
        Object? erreur;
        RedactResult? sortie;
        try {
          sortie = appliquerGeneralisationsDates(
              autre, [ChoixDate(s, PalierDate.annee)],
              reference: ref);
        } on GeneralisationException catch (e) {
          erreur = e;
        }
        expect(erreur, isNotNull);
        expect(sortie, isNull);
      });

      test('texte inchangé : toujours accepté', () async {
        final r =
            await masque('Née le 14/03/1958. Rappel : née le 14/03/1958.');
        final s =
            proposerGeneralisationsDates(r, reference: ref).suggestions.single;
        final g = appliquerGeneralisationsDates(
            r, [ChoixDate(s, PalierDate.annee)],
            reference: ref);
        expect(g.maskedText, isNot(contains('DATE_NAISSANCE')));
      });
    });

    test('suggestion d\'un autre résultat (autre date)', () async {
      final a = await masque('Née le 14/03/1958.');
      final b = await masque('Née le 14/03/1960.');
      final s =
          proposerGeneralisationsDates(a, reference: ref).suggestions.single;
      expect(
          () => appliquerGeneralisationsDates(
              b, [ChoixDate(s, PalierDate.annee)],
              reference: ref),
          throwsA(isA<GeneralisationException>()));
    });

    test('deux choix pour le même jeton', () async {
      final r = await masque('Née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      expect(
          () => appliquerGeneralisationsDates(
              r,
              [
                ChoixDate(s, PalierDate.annee),
                ChoixDate(s, PalierDate.decennie)
              ],
              reference: ref),
          throwsA(isA<GeneralisationException>()));
    });

    test('rapport de risque présent : référence du risque obligatoire',
        () async {
      final reference =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await reference.preload();
      final r = await masque('Née le 14/03/1958.', risque: reference);
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      expect(
          () => appliquerGeneralisationsDates(
              r, [ChoixDate(s, PalierDate.annee)],
              reference: ref),
          throwsA(isA<GeneralisationException>()));
      final g = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.trancheAge)],
          reference: ref, referenceRisque: reference);
      expect(g.risque, isNotNull);
      expect(g.maskedText, contains('il y a 65-69 ans'));
    });
  });

  test('sans appel, Ecluse.redact est inchangé : jeton en place, table exacte',
      () async {
    final r = await masque('Née le 14/03/1958.');
    expect(r.maskedText, 'Née le [DATE_NAISSANCE_1].');
    expect(r.mapping['[DATE_NAISSANCE_1]'], '14/03/1958');
  });

  test('aucune horloge système dans le module (date de référence injectée)',
      () {
    final src = File('lib/src/generalisation_dates.dart').readAsStringSync();
    expect(src, isNot(contains('DateTime.now')));
    expect(src, isNot(contains('DateTime(')));
  });

  group('journalisation (P2-446)', () {
    DateTime horloge() => DateTime.utc(2026, 12, 8, 10, 30);

    test('une entrée : date_naissance.palier, jamais la date', () async {
      final sink = InMemoryAuditSink();
      final journal = JournalAudit(sink: sink, horloge: horloge);
      final r = await masque('Née le 14/03/1958. Rappel : née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final g = await appliquerGeneralisationsDatesJournalisees(
          r, [ChoixDate(s, PalierDate.trancheAge)],
          reference: ref, journal: journal);
      expect(g.maskedText, contains('65-69 ans'));
      final e = sink.entries.single;
      expect(e.op, AuditOp.generalisation);
      expect(e.counts, {'date_naissance.3': 2});
      final json = jsonEncode(e.toJson());
      for (final v in ['1958', '14/03', '65-69', 'mars']) {
        expect(json, isNot(contains(v)), reason: v);
      }
      expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
    });

    test('même résultat que sans journal', () async {
      final journal = JournalAudit(sink: InMemoryAuditSink(), horloge: horloge);
      final r = await masque('Née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final sans = appliquerGeneralisationsDates(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref);
      final avec = await appliquerGeneralisationsDatesJournalisees(
          r, [ChoixDate(s, PalierDate.annee)],
          reference: ref, journal: journal);
      expect(avec.maskedText, sans.maskedText);
    });

    test('refus : aucune trace', () async {
      final sink = InMemoryAuditSink();
      final journal = JournalAudit(sink: sink, horloge: horloge);
      final r = await masque('Née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      final ajoute = RedactResult(
          maskedText: '${r.maskedText} ${s.jeton}',
          mapping: r.mapping,
          entities: r.entities);
      await expectLater(
          appliquerGeneralisationsDatesJournalisees(
              ajoute, [ChoixDate(s, PalierDate.annee)],
              reference: ref, journal: journal),
          throwsA(isA<GeneralisationException>()));
      expect(sink.entries, isEmpty);
    });

    test('aucun choix : rien d\'écrit', () async {
      final sink = InMemoryAuditSink();
      final journal = JournalAudit(sink: sink, horloge: horloge);
      final r = await masque('Née le 14/03/1958.');
      final g = await appliquerGeneralisationsDatesJournalisees(r, const [],
          reference: ref, journal: journal);
      expect(identical(g, r), isTrue);
      expect(sink.entries, isEmpty);
    });

    test('écriture en échec : le texte n\'est pas rendu', () async {
      final journal = JournalAudit(sink: _SinkCasse(), horloge: horloge);
      final r = await masque('Née le 14/03/1958.');
      final s =
          proposerGeneralisationsDates(r, reference: ref).suggestions.single;
      await expectLater(
          appliquerGeneralisationsDatesJournalisees(
              r, [ChoixDate(s, PalierDate.annee)],
              reference: ref, journal: journal),
          throwsStateError);
    });
  });
}

final class _SinkCasse implements AuditSink {
  @override
  Future<void> append(AuditEntry entry) async =>
      throw StateError('stockage indisponible');
}
