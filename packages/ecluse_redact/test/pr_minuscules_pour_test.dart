import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1335 (décision 332) : « pr » en minuscules abrège « pour ».
void main() {
  const lisibles = [
    'toi', 'moi', 'eux', 'ça', 'prendre', 'info', 'repas', 'famille', 'rdv', //
  ];

  test('les mots de la liste restent lisibles derrière « pr »', () async {
    for (final mot in lisibles) {
      for (final texte in ['ok pr $mot', 'ok pr $mot.', 'Ok pr $mot']) {
        expect((await Ecluse.redact(texte)).maskedText, texte);
      }
    }
  });

  test('le dossier ne les apprend pas', () async {
    final dossier = Dossier();
    await Ecluse.redact('ok pr toi', dossier: dossier);
    final r = await Ecluse.redact('et toi tu viens', dossier: dossier);
    expect(r.maskedText, 'et toi tu viens');
  });

  test('le reste est masqué comme avant', () async {
    for (final (texte, secret) in [
      ('vu pr martin', 'martin'),
      ('vu Pr Moi', 'Moi'),
      ('vu pr lundi', 'lundi'),
      ('vu pr. toi', 'toi'),
      ('vu PR TOI', 'TOI'),
      ('vu dr toi', 'toi'),
    ]) {
      expect(
        (await Ecluse.redact(texte)).maskedText,
        isNot(contains(secret)),
        reason: texte,
      );
    }
  });
}
