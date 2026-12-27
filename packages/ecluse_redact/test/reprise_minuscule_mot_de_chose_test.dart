import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1341 : « un petit pain » après « Mme Petit ». Personnes inventées.
void main() {
  Future<String> suite(String premiere, String seconde) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    return (await Ecluse.redact(seconde, dossier: dossier)).maskedText;
  }

  group('le mot d\'un groupe désignant une chose reste lisible', () {
    const cas = {
      'Mme Petit est venue.': [
        'Il a mangé un petit pain blanc.',
        'Il a pris le petit déjeuner.',
        'petit-déjeuner servi.',
        'Il avance petit à petit.',
        'Elle en veut un petit peu.',
      ],
      'M. Blanc est venu.': [
        'Il a mangé un petit pain blanc.',
        'Changer le drap blanc.',
        'Il reste du pain blanc, merci.',
      ],
    };
    cas.forEach((premiere, secondes) {
      for (final seconde in secondes) {
        test(seconde, () async {
          expect(await suite(premiere, seconde), seconde);
        });
      }
    });

    test('dans le même texte', () async {
      const texte = 'Mme Anne Petit est venue. Il a mangé un petit pain.';
      expect((await Ecluse.redact(texte)).maskedText,
          '[NOM_1] est venue. Il a mangé un petit pain.');
    });
  });

  group('là où le mot peut être le nom, il reste masqué', () {
    const cas = [
      'petit va mieux.',
      'petit a bien dormi.',
      'Vu petit ce matin.',
      'Le dossier de petit est clos.',
      'le petit dort.',
      'les petit sont venus.',
      'chambre petit',
      'la fille petit.',
      'Elle a donné le pain à petit.',
      'un verre pour petit.',
    ];
    for (final seconde in cas) {
      test(seconde, () async {
        final sortie = await suite('Mme Petit est venue.', seconde);
        expect(sortie, isNot(contains('petit')), reason: sortie);
      });
    }

    test('un nom qui n\'est pas un mot', () async {
      final sortie = await suite('Mme Quorvaux est venue.', 'le quorvaux pain');
      expect(sortie, isNot(contains('quorvaux')), reason: sortie);
    });
  });
}
