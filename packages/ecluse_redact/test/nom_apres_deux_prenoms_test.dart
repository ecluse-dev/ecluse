import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1000 : « Jean Paul Quorvaux » laissait le patronyme en clair. Tous les
/// noms sont inventés.
void main() {
  const premiers = ['Jean', 'Marie', 'Brigitte', 'Anne', 'Pierre', 'Sophie'];
  const seconds = ['Paul', 'Claude', 'Louise', 'Marie', 'Jacques', 'Rose'];
  const debuts = ['Qu', 'Vr', 'Kel', 'Dr', 'Str', 'Br', 'Tr', 'Z'];
  const fins = ['ovaux', 'abrun', 'elin', 'orach', 'ivant', 'uquet', 'ozyk'];
  const contextes = [
    '{}',
    '{} est là.',
    '{} ce matin.',
    'Compte rendu de {}.',
    '{}, 80 ans.',
    'Vu {} à 10 h.',
    '{} a appelé.',
    '{} dort bien.',
  ];

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final capitales in [false, true]) {
    test('200 noms après deux prénoms, capitales $capitales', () async {
      final r = Random(1000);
      var enClair = 0;
      for (var i = 0; i < 200; i++) {
        final nom =
            debuts[r.nextInt(debuts.length)] + fins[r.nextInt(fins.length)];
        var mention = '${premiers[r.nextInt(premiers.length)]} '
            '${seconds[r.nextInt(seconds.length)]} $nom';
        if (capitales) mention = mention.toUpperCase();
        final sortie = await masque(
            contextes[i % contextes.length].replaceFirst('{}', mention));
        if (sortie.toLowerCase().contains(nom.toLowerCase())) enClair++;
      }
      expect(enClair, 0);
    });
  }

  test('patronyme en capitales, second prénom aussi patronyme', () async {
    expect(
        await masque('Brigitte Thomas QUORVAUX'), isNot(contains('QUORVAUX')));
  });

  test('le patronyme vaut pour le texte et pour le dossier', () async {
    expect(await masque('Jean Paul Quorvaux est là. Quorvaux repart.'),
        isNot(contains('Quorvaux')));
    final dossier = Dossier();
    await Ecluse.redact('Jean Paul Quorvaux est là.', dossier: dossier);
    final suite =
        await Ecluse.redact('Rappeler Quorvaux demain.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Quorvaux')));
  });

  test('témoins : le mot qui suit « Prénom Nom » reste lisible', () async {
    const suites = [
      'Cardiologie',
      'Cuisine',
      'Dole',
      'Lundi',
      'Toilette',
      'Refus',
    ];
    for (final nom in ['Martin', 'Thomas', 'Bernard', 'Petit', 'Moreau']) {
      for (final suite in suites) {
        expect(await masque('Jean $nom $suite'), endsWith(suite), reason: nom);
      }
    }
  });
}
