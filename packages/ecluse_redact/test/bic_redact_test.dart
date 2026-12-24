import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1008 : le BIC est masqué par le moteur, pas seulement par son détecteur.
/// Codes inventés.
void main() {
  for (final texte in [
    'BIC : QZXWFRPP',
    'Code BIC/SWIFT : QZXWFRPPXXX.',
    'Virement sur le SWIFT QZXWDEFF500 demain.',
  ]) {
    test('masqué et restauré : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('[IDENTIFIANT_1]'));
      expect(r.maskedText, isNot(contains('QZXW')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('le BIC garde le même jeton dans la pièce suivante', () async {
    final dossier = Dossier();
    final un = await Ecluse.redact('BIC : QZXWFRPP', dossier: dossier);
    final deux = await Ecluse.redact('SWIFT : QZXWFRPP', dossier: dossier);
    expect(un.maskedText, 'BIC : [IDENTIFIANT_1]');
    expect(deux.maskedText, 'SWIFT : [IDENTIFIANT_1]');
  });

  test('un mot en capitales sans contexte reste lisible', () async {
    const texte = 'VIREMENT À FAIRE, REUNIONS ANNULÉES.';
    expect((await Ecluse.redact(texte)).maskedText, texte);
  });
}
