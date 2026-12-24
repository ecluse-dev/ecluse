import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Sonde de #1671 : un mot en italique derrière un libellé de secret n'est pas
/// un secret. Pris pour tel, il ne revient jamais : un secret n'est pas
/// restitué.
void main() {
  for (final texte in [
    'Changez votre mot de passe _provisoire_ avant ce soir.',
    'Mot de passe : _obligatoire_',
    'Code wifi : __obligatoire__ à l’accueil.',
    'password = null_',
    'Mot de passe : A_______\nDigicode : A_______',
  ]) {
    test('reste tel quel : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  test('un nom suivi de « _ » reste un nom, donc restituable', () async {
    const texte = 'Mot de passe : Delmasure_ Marie a appelé.';
    final r = await Ecluse.redact(texte, dossier: Dossier());
    expect(r.maskedText, isNot(contains('SECRET')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
