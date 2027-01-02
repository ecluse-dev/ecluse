import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-400, reprise 1 : tout littéral du texte d'entrée qui a la syntaxe d'un
/// jeton (`[LIBELLE_n]` ou `[LIBELLE_n.k]`, tous types) est protégé dès
/// `redact` : il reçoit un jeton neuf `[LITTERAL_n]` dont la valeur est le
/// littéral, jamais confondu avec un jeton émis. La restauration rend donc le
/// texte d'origine, à l'octet près. Les cas du « Dossier » et de la session
/// viennent du rapport de la sonde sur #725 (noms inventés).
const _litteraux = [
  '[NOM_1]',
  '[NOM_1.2]',
  '[NOM_1.7]',
  '[NOM_2.2]',
  '[NOM_1.1]',
  '[NOM_01.2]',
  '[ADRESSE_1.2]',
  '[ADRESSE_1]',
  '[NIR_1]',
  '[DATE_NAISSANCE_2]',
  '[LITTERAL_1]',
  '[ nom_1 ]',
  '[nom_1.2]',
  '[NOM 1.2]',
  '\\[NOM_1.3\\]',
  '\\[NOM_1.3]',
  '[NOM_1.3\\]',
  '[NOM1]',
];

Future<void> _aller(String texte, {Dossier? dossier}) async {
  final r = await Ecluse.redact(texte, dossier: dossier);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'aller-retour par la table du résultat');
  if (dossier != null) {
    expect(dossier.restore(r.maskedText), texte,
        reason: 'aller-retour par le dossier');
    expect(dossier.restoreAvecRapport(r.maskedText).$1, texte);
  }
  expect(Ecluse.restoreAvecRapport(r.maskedText, r.mapping).$1, texte);
}

void main() {
  group('Ecluse.redact seul', () {
    for (final litteral in _litteraux) {
      test('littéral $litteral, seul et près d\'un nom', () async {
        await _aller('Gabarit $litteral sans personne.');
        await _aller('Gabarit $litteral. Mme Albane Querlin arrive.');
        await _aller(
            'Mme Albane Querlin arrive. Gabarit $litteral. Mme Querlin dort.');
        await _aller('$litteral$litteral');
      });
    }

    test('le littéral est masqué par un jeton neuf, de valeur le littéral',
        () async {
      final r = await Ecluse.redact('Voir [NOM_1.7] et M. Jean Dupont.');
      expect(r.maskedText, 'Voir [LITTERAL_1] et [NOM_1].');
      expect(r.mapping['[LITTERAL_1]'], '[NOM_1.7]');
      expect(r.mapping['[NOM_1]'], 'M. Jean Dupont');
      // Les entités gardent leurs positions dans le texte d'origine.
      expect(r.entities.single.value, 'M. Jean Dupont');
    });

    test('le même littéral deux fois : un seul jeton', () async {
      final r = await Ecluse.redact('[NOM_1] puis [NOM_1].');
      expect(r.maskedText, '[LITTERAL_1] puis [LITTERAL_1].');
    });

    test('deux littéraux distincts : deux jetons', () async {
      final r = await Ecluse.redact('[NOM_1] puis [NOM_2.2].');
      expect(r.maskedText, '[LITTERAL_1] puis [LITTERAL_2].');
      expect(
          Ecluse.restore(r.maskedText, r.mapping), '[NOM_1] puis [NOM_2.2].');
    });

    test('un texte sans jeton littéral est inchangé, numérotation comprise',
        () async {
      final r = await Ecluse.redact('M. Jean Dupont et Mme Alice Martin');
      expect(r.mapping.jetons.toSet(), {'[NOM_1]', '[NOM_2]'});
      expect(r.warnings.where((w) => w.contains('forme d')), isEmpty);
    });

    test('crochets sans forme de jeton : laissés tels quels', () async {
      // `[NOM_1,2]` n'est plus ici : il se lit comme `[NOM_1` au crochet
      // fermant perdu, forme que la restauration signalerait, donc neutralisée
      // (P2-654, voir `litteral_jeton_deforme_test.dart`).
      const texte = 'Voir [a] [] [NOM_X] [NOM_1.2.3] [NOM_1. 2].';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
      expect(r.mapping.isEmpty, isTrue);
    });

    test('le numéro 10 n\'est pas pris pour 1 ([NOM_10] reste un littéral)',
        () async {
      await _aller('Voir [NOM_10] et M. Jean Dupont.');
    });

    test('un avertissement signale le nombre de passages, jamais la valeur',
        () async {
      final r = await Ecluse.redact('A [NOM_1.7] B [NIR_9].');
      final w = r.warnings.where((w) => w.contains('LITTERAL')).toList();
      expect(w, hasLength(1));
      expect(w.single, contains('2'));
      expect(w.single, isNot(contains('NOM_1.7')));
      expect(w.single, isNot(contains('NIR_9')));
    });

    test('réponse du LLM : le littéral recopié est rendu à l\'identique',
        () async {
      const texte = 'Gabarit [NOM_1.2]. Mme Albane Querlin rappelle.';
      final r = await Ecluse.redact(texte);
      final reponse = 'Réponse : ${r.maskedText} Merci.';
      expect(Ecluse.restore(reponse, r.mapping), 'Réponse : $texte Merci.');
    });

    test('un littéral dans une adresse masquée : aller-retour exact', () async {
      await _aller(
          'Mme Albane Querlin, 12 rue [NOM_1] 25000 Besançon. Mme Querlin '
          'rappelle.');
    });

    test('textes aléatoires (graine 42)', () async {
      final hasard = Random(42);
      const morceaux = [
        'Mme Albane Querlin',
        'Mme Querlin',
        'M. Hugo Roux',
        'Dr Nadia Costa',
        '12 rue des Lilas 25000 Besançon',
        'tél 01 99 00 12 34',
        's.verdier@example.fr',
        'est arrivée.',
        '\n',
        '  ',
        '[NOM_1]',
        '[NOM_2]',
        '[NOM_1.2]',
        '[NOM_2.3]',
        '[ADRESSE_1]',
        '[TELEPHONE_1]',
        '[EMAIL_1.2]',
        '[ nom_1 ]',
        '\\[NOM_1\\]',
        '[LITTERAL_1]',
        '[x]',
        '[NOM_1.2.3]',
      ];
      for (var i = 0; i < 150; i++) {
        final texte = [
          for (var k = 0; k < 2 + hasard.nextInt(7); k++)
            morceaux[hasard.nextInt(morceaux.length)]
        ].join(hasard.nextBool() ? ' ' : '');
        await _aller(texte);
      }
    });
  });

  group('coût', () {
    // Le motif de forme de jeton ne doit pas avoir de retour arrière
    // quadratique : crochets nombreux, blancs et soulignements répétés.
    // Taille propre à chaque marque (P2-1892) : réduite pour les plus lentes.
    for (final (marque, taille) in [
      ('[NOM_1] ', 3300),
      ('[ ', 6000),
      ('[NOM ', 6000),
      ('[NOM_ _ _ ', 3200),
      ('[NOM_1 ', 3500),
      ('\\[NOM_1.2 ', 2500),
      ('[x] ', 6000),
    ]) {
      test('« $marque » répété : coût linéaire', () async {
        await expectCroissanceLineaire((n) async {
          await Ecluse.redact(marque * n);
        }, n: taille, raison: marque);
      });
    }
  });

  group('Dossier (cas de la sonde sur #725)', () {
    for (final regle in RegleNoms.values) {
      test('${regle.name} : littéral de variante après une base attribuée',
          () async {
        final d = Dossier(regle: regle);
        await Ecluse.redact('Mme Albane Querlin arrive.', dossier: d);
        await _aller('Gabarit [NOM_1.7]. Mme Albane Querlin rappelle.',
            dossier: d);
      });

      test('${regle.name} : littéral sans personne dans le document', () async {
        final d = Dossier(regle: regle);
        await Ecluse.redact('Mme Albane Querlin arrive.', dossier: d);
        await _aller('Gabarit [NOM_1.2] sans personne.', dossier: d);
        await _aller('Gabarit [NOM_1] sans personne.', dossier: d);
      });

      test('${regle.name} : littéral et mention partielle', () async {
        final d = Dossier(regle: regle);
        await Ecluse.redact('Mme Albane Querlin arrive.', dossier: d);
        await _aller('Gabarit [NOM_1.2]. Mme Querlin rappelle.', dossier: d);
      });

      test('${regle.name} : trois documents, littéral au troisième', () async {
        final d = Dossier(regle: regle);
        await Ecluse.redact('Mme Albane Querlin arrive.', dossier: d);
        await Ecluse.redact('Mme Querlin rappelle.', dossier: d);
        final r = await Ecluse.redact('Gabarit [NOM_1.2]. Mme Querlin encore.',
            dossier: d);
        // Le littéral et le jeton émis ne se confondent jamais.
        expect(r.maskedText, startsWith('Gabarit [LITTERAL_1]. '));
        expect(
            d.restore(r.maskedText), 'Gabarit [NOM_1.2]. Mme Querlin encore.');
      });

      test('${regle.name} : un même littéral dans deux documents', () async {
        final d = Dossier(regle: regle);
        await _aller('Voir [NOM_1] puis M. Hugo Roux.', dossier: d);
        await _aller('Encore [NOM_1] et M. Hugo Roux.', dossier: d);
      });
    }

    test('le dossier rend l\'ancien document comme au premier jour', () async {
      final d = Dossier();
      final r1 =
          await Ecluse.redact('[NOM_1] puis Mme Alice Martin.', dossier: d);
      await Ecluse.redact('Gabarit [NOM_1.2]. M. Hugo Roux.', dossier: d);
      expect(d.restore(r1.maskedText), '[NOM_1] puis Mme Alice Martin.');
    });
  });

  group('Aperçu', () {
    test('« tout accepté » reste identique à redact avec un littéral',
        () async {
      const texte = 'Gabarit [NOM_1.7]. Mme Albane Querlin rappelle.';
      final direct = await Ecluse.redact(texte);
      final p = await Apercu.propose(texte);
      final r = await Apercu.applique(p, const DecisionApercu(),
          texteAEnvoyer: texte);
      expect(r.maskedText, direct.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });
}
