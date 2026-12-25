import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/homonymes_patronymes.dart';
import 'package:ecluse_redact/src/heuristics/verbes_conjugues.dart';
import 'package:test/test.dart';

// P2-1128. Données synthétiques : listes et gabarits écrits, noms inventés.

/// Les 60 mots de la mesure P2-1103, puis ceux de ses notes de soin.
const _mots = [
  'absent', 'agité', 'calme', 'confus', 'douloureux', 'épuisé', 'fatigué', //
  'fébrile', 'stable', 'souriant', 'triste', 'opposant', 'somnolent',
  'refuse', 'bien',
  'médecin', 'infirmier', 'juge', 'cardiologue', 'kinésithérapeute',
  'psychologue', 'éducateur', 'veilleur', 'cuisinier', 'secrétaire',
  'pharmacien', 'brancardier', 'animateur', 'comptable', 'directeur',
  'repas', 'déjeuner', 'dîner', 'goûter', 'soupe', 'compote', 'purée',
  'yaourt', 'pain', 'café', 'tisane', 'dessert', 'potage', 'collation', 'eau',
  'lever', 'coucher', 'marcher', 'manger', 'boire', 'dormir', 'sortir',
  'appeler', 'prévenir', 'surveiller', 'noter', 'classer', 'signer',
  'envoyer', 'attendre',
  'mange', 'dort', 'marche', 'sort', 'appelle', 'attend', 'signe', 'boit',
  'crie', 'déambule', 'somnole', 'pleure', 'chute', 'tousse', 'anxieux',
  'algique', 'absente', 'agitée', 'confuse', 'épuisée', 'fatiguée',
  'infirmière', 'éducatrice',
];

/// Ceux de [_mots] qui ne sont le nom de personne au fichier INSEE : seuls
/// ceux-là redeviennent lisibles. Les autres restent masqués.
final _lisibles = [
  for (final m in _mots)
    if (!NameDetector.estAussiPatronyme(m)) m
];

const _tournures = [
  'Mme {w} la toilette.',
  'M. {w} ce matin.',
  'Le docteur {w} ce lundi.',
  'Le docteur {w} de venir.',
];

const _avant = 'Compte rendu du Service de Nuit. La Chambre Douze reste calme. '
    'Le Repas du soir est servi à l’Étage. La Famille passe Samedi. ';
const _apres = ' Le Point sera fait Mardi avec l’Équipe.';

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

/// 200 noms inventés, en minuscules.
final _inventes = [
  for (final a in ['vaur', 'quen', 'tall', 'morv', 'briss', 'drouv', 'pelm'])
    for (final b in ['elec', 'ardin', 'ivet', 'anec', 'elot', 'ouquet'])
      for (final c in ['', 'x', 'eau', 'at', 'iez']) '$a$b$c',
].take(200).toList();

void main() {
  group('un mot courant en minuscules derrière une civilité reste lisible', () {
    for (final tournure in _tournures) {
      test(tournure, () async {
        final masques = <String>[];
        for (final mot in _lisibles) {
          final note = tournure.replaceAll('{w}', mot);
          for (final texte in [note, '$_avant$note$_apres']) {
            if (await _masque(texte) != texte) masques.add(texte);
          }
        }
        expect(masques.length, 0, reason: 'textes synthétiques modifiés');
      });
    }

    test('autres civilités, blanc insécable', () async {
      for (final civilite in [
        'Madame', 'Monsieur', 'Mlle', 'Mademoiselle', 'Dr', 'Docteur', //
        'La docteur', 'Le professeur', 'Mme.',
      ]) {
        for (final blanc in [' ', '\u00A0', '\u202F']) {
          final texte = '$civilite${blanc}refuse de venir.';
          expect(await _masque(texte), texte);
        }
      }
    });

    test('la pièce suivante d’un dossier n’apprend rien', () async {
      for (final mot in ['refuse', 'absent', 'infirmière', 'repas']) {
        final dossier = Dossier();
        await Ecluse.redact('Mme $mot la toilette.', dossier: dossier);
        final phrase =
            'Il ne faut pas la lever, très bien. La suite $mot encore.';
        // Ce que la pièce donne sans dossier : rien de la première n’est appris.
        expect((await Ecluse.redact(phrase, dossier: dossier)).maskedText,
            await _masque(phrase));
      }
    });
  });

  test('un mot qui n’est pas un patronyme, en fin de proposition', () async {
    for (final texte in ['M. absent.', 'Mme somnole, à revoir.']) {
      expect(await _masque(texte), texte);
    }
  });

  group('reste masqué', () {
    test('200 noms inventés en minuscules, les quatre tournures', () async {
      expect(_inventes.toSet(), hasLength(200));
      var clairs = 0;
      for (final nom in _inventes) {
        for (final tournure in _tournures) {
          final masque = await _masque(tournure.replaceAll('{w}', nom));
          if (masque.contains(nom)) clairs++;
        }
      }
      expect(clairs, 0);
    });

    for (final texte in [
      // Rien n'est écrit avec une majuscule : le mot peut être le nom.
      'mme juge est venue',
      'vu mme porte ce matin.',
      'Vu ce jour le docteur juge et la famille.',
      // En capitales, inchangé.
      'MME REFUSE LA TOILETTE.',
      // Le mot qui suit dit qu'il s'agit d'un nom.
      'Mme juge Martine est venue.',
      // La suite ne dit pas que c’est un verbe : le mot peut être le nom.
      'Mme serre est venue.',
      'Mme porte a signé.',
      'Vu Mme serre.',
      'Rdv avec M. pain, à revoir.',
      'Mme juge et son fils.',
      'Mme court 82 ans.',
      'Mme juge Quorvaux est venue.',
      'Mme porte julie ce matin.',
      // La majuscule du mot : lu comme un nom.
      'Mme Juge est venue.',
    ]) {
      test(texte, () async => expect(await _masque(texte), isNot(texte)));
    }

    test('un patronyme établi par le dossier', () async {
      final dossier = Dossier();
      await Ecluse.redact('Mme Juge est venue.', dossier: dossier);
      final suite =
          await Ecluse.redact('Vu Mme juge ce jour.', dossier: dossier);
      expect(suite.maskedText, isNot(contains('juge')));
    });

    test('un patronyme établi dans le même texte', () async {
      final masque = await _masque('Mme Juge est venue. Vu Mme juge ce soir.');
      expect(masque.toLowerCase(), isNot(contains('juge')));
    });
  });

  test('au moins la moitié des mots de la mesure redeviennent lisibles', () {
    expect(_lisibles.length, greaterThan(_mots.length ~/ 2));
  });

  // Les fuites que la sonde de #1700 a montrées : un mot qui est aussi un nom
  // de famille ne redevient jamais lisible.
  group('un patronyme reste masqué', () {
    const gabarits = [
      'Mme {w} de Dole.', 'Vu M {w} de Dole.', 'Vu MME {w} ce jour.', //
      'LE DOCTEUR {w} de Dole.', 'Vu m. {w} ce matin.', 'Vu dr {w} ce matin.',
      'Mme {w} la toilette.', 'M. {w} ce matin.', 'Mme {w} le goff est venue.',
    ];
    for (final gabarit in gabarits) {
      test(gabarit, () async {
        var clairs = 0;
        for (final mot in [
          'serre',
          'porte',
          'juge',
          'pain',
          'court',
          'marche'
        ]) {
          final texte = gabarit.replaceAll('{w}', mot);
          final masque = await _masque(texte);
          if (RegExp('(?<![A-Za-z])$mot(?![A-Za-z])').hasMatch(masque)) {
            clairs++;
          }
        }
        expect(clairs, 0);
      });
    }

    for (final entete in ['Nom : SERRE', 'Cordialement,\nPaul Serre']) {
      test('appris par le dossier : $entete', () async {
        final dossier = Dossier();
        await Ecluse.redact(entete, dossier: dossier);
        final suite =
            await Ecluse.redact('Vu M. serre ce matin.', dossier: dossier);
        expect(suite.maskedText, isNot(contains('serre')));
      });
    }

    // Un nom absent de l'INSEE et identique à un mot de la liste.
    for (final avant in [
      'Paul Refuse est là.', 'Nom : Refuse\n', 'M. Refuse est là.' //
    ]) {
      test('écrit ailleurs dans le même texte : $avant', () async {
        final masque = await _masque('$avant Vu Mme refuse de venir.');
        expect(masque, isNot(contains('Mme refuse')));
      });
    }
  });

  test('la liste des patronymes suit le fichier INSEE', () {
    String plie(String m) {
      for (final (accents, lettre) in const [
        ('[éèêë]', 'e'), ('[àâä]', 'a'), ('[îï]', 'i'), ('[ôö]', 'o'), //
        ('[ùûü]', 'u'), ('ç', 'c'),
      ]) {
        m = m.replaceAll(RegExp(accents), lettre);
      }
      return m;
    }

    final octets =
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
            .readAsBytesSync();
    final noms = {
      for (final l
          in const LineSplitter().convert(utf8.decode(gzip.decode(octets))))
        if (l.isNotEmpty && !l.startsWith('#'))
          plie(l.split('\t')[0].toLowerCase())
    };
    // Tous les mots que la règle peut rendre, verbes conjugués compris.
    expect([
      for (final mot in {..._mots, ...verbesConjuguesCourants})
        if (NameDetector.estMotCourantApresCivilite(mot) &&
            noms.contains(plie(mot)) &&
            !NameDetector.estAussiPatronyme(mot))
          mot
    ], isEmpty);
    expect([
      for (final mot in NameDetector.motsCourantsPatronymes)
        if (!noms.contains(plie(mot)) ||
            motsHomonymesDePatronymes.contains(plie(mot)))
          mot
    ], isEmpty);
  });
}
