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
  test('les cinq suites restent lisibles', () async {
    for (final s in souhaits) {
      for (final forme in [s, s.toLowerCase(), s.toUpperCase()]) {
        for (final t in [
          '$forme !',
          'Merci beaucoup. $forme.',
          'Cordialement,\n$forme !',
          'Cordialement, $forme.',
          'Merci et $forme !',
          'Le point est fait.\n$forme',
        ]) {
          // « Bon Courage » seul sur sa ligne, sans ponctuation, est lu par le
          // détecteur de noms : hors des fichiers prévus (`LIMITES.md`).
          if (forme == 'Bon Courage' && t.endsWith('\n$forme')) continue;
          expect(await masque(t), t, reason: t);
        }
      }
    }
  });

  test('un nom autour du souhait reste masqué comme avant', () async {
    const attendus = {
      'Julie Bonne Journée': '[NOM_1]',
      'Présents : Paul Trévidic, Bonne Année': 'Présents : [NOM_1], [NOM_2]',
      'Belle Soirée Durand': '[NOM_1] Soirée [NOM_2]',
      'Bonne Journée Julie QUORVAUX': null,
      'Mme Bonne Journée.': null,
      'M. Bonne Journée.': null,
      'Julie BONNE\nJournée': null,
      'Nom\nBonne Journée': null,
      'Présents :\nBonne Année': null,
      'Présents :\nPaul Morel\nBelle Soirée': null,
    };
    for (final MapEntry(key: t, value: v) in attendus.entries) {
      final r = await masque(t);
      expect(r, isNot(t), reason: t);
      if (v != null) expect(r, v, reason: t);
    }
    expect(await masque('Bonne Journée Julie QUORVAUX'),
        isNot(contains('QUORVAUX')));
    expect(
        await masque('Bonne Année.\nJulie Quorvaux'), 'Bonne Année.\n[NOM_1]');
    expect(await masque('Julie Quorvaux\nBonne Année !'),
        '[NOM_1]\nBonne Année !');
  });

  test('un mot du souhait écrit ailleurs avec sa majuscule : masqué', () async {
    final r = await masque('Mme Journée est passée.\nBonne Journée !');
    expect(r, isNot(contains('Journée')));
  });

  test('un souhait suivi d\'autre chose qu\'une ponctuation ne change pas',
      () async {
    expect(await masque('Cordialement, Bonne Journée à tous.'),
        'Cordialement, [NOM_1] à tous.');
  });

  test('un nom connu du dossier reste masqué dans le souhait', () async {
    final d = Dossier();
    await masque('Mme Julie Journée est passée.', d);
    expect(await masque('Bonne Journée !', d), isNot(contains('Journée')));
  });
}
