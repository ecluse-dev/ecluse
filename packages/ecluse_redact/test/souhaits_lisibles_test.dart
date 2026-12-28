import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const souhaits = [
  'Bonne Journée',
  'Bonne Soirée',
  'Belle Soirée',
  'Bonne Année',
  'Bon Courage',
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  test('les cinq suites suivies de « ! » restent lisibles', () async {
    for (final s in souhaits) {
      for (final forme in [s, s.toLowerCase(), s.toUpperCase()]) {
        for (final t in [
          '$forme !',
          'Merci beaucoup. $forme !',
          'Cordialement,\n$forme !',
          'Cordialement, $forme !',
          'Merci et $forme !',
          'Bonjour,\n\n$forme !',
          'Le point est fait.\n$forme !',
          'Le point est fait.\n\n$forme !',
        ]) {
          expect(await masque(t), t, reason: t);
        }
      }
    }
  });

  // Cas de la sonde de #2175 : chacun reste masqué comme avant le filtre.
  test('sans « ! », rien ne change', () async {
    for (final (t, attendu) in [
      ('Nom;Prénom\nBonne Année', 'Nom;Prénom\n[NOM_1]'),
      ('Nom.\nBonne Année', 'Nom.\n[NOM_1]'),
      ('MM. Bonne Année.', 'MM. [NOM_1].'),
      ('1. Bonne Année\n2. Paul Morel', '1. [NOM_1]\n2. [NOM_2]'),
      ('Cordialement, Bonne Année.', 'Cordialement, [NOM_1].'),
      ('Identité\nBonne Année', 'Identité\n[NOM_1]'),
    ]) {
      expect(await masque(t), attendu, reason: t);
    }
    final d = Dossier();
    expect(await masque('Nom : Bonne Année', d), 'Nom : [NOM_1]');
    expect(await masque('Merci. Bonne Année.', d), 'Merci. [NOM_1].');
  });

  test('avec « ! », un en-tête, une liste ou un nom avant retient le masque',
      () async {
    for (final avant in [
      'Nom;Prénom\n',
      'Nom.\n',
      'Identité\n',
      'Présents :\n',
      'Présents :\n\n',
      'Présents :\nPaul Morel\n',
      '- ',
      '1. ',
      'M. ',
      'MM. ',
      'm. ',
      'Monsieur. ',
      'J. ',
      'Julie. ',
      'DURAND.\n',
      'DURAND, ',
      'Julie ',
      'Julie\n',
      'Il faut appeler M.\n',
      'Qui est absent ? ',
      '| Nom |\n',
      'id;Nom;Ville\n12;Paul Morel;Dole\n',
    ]) {
      // « Bon Courage » n'est pas toujours lu comme un nom, filtre ou non.
      for (final s in souhaits.take(4)) {
        final t = '$avant$s !';
        final r = await masque(t);
        expect(r, isNot(endsWith('$s !')), reason: t);
      }
    }
  });

  test('un nom après le souhait reste masqué', () async {
    for (final s in souhaits) {
      for (final suite in ['\nJulie Quorvaux', ' Julie Quorvaux']) {
        final r = await masque('$s !$suite');
        expect(r, startsWith('$s !'), reason: r);
        expect(r, isNot(contains('Quorvaux')), reason: r);
      }
    }
  });

  test('un mot du souhait écrit ailleurs avec sa majuscule : masqué', () async {
    for (final t in [
      'Mme Journée est passée.\nMerci. Bonne Journée !',
      'Mme Bonne Journée est passée.\nMerci. Bonne Journée !',
    ]) {
      expect(await masque(t), isNot(contains('Journée')), reason: t);
    }
  });
}
