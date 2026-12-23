import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-974 (bloquée) : en minuscules, une adresse « code postal + commune »
/// reste masquée même quand la commune est mal écrite, est un lieu-dit ou
/// manque à la table. Exiger une commune connue pour écarter les « 25457
/// expédiée » la laisserait partir en clair (même arbitrage que P2-184).
/// Données synthétiques.
void main() {
  test('commune hors table, en minuscules : toujours masquée', () async {
    for (final (texte, secret) in [
      ('il habite 70000 vesou depuis mars.', 'vesou'),
      ('courrier au 25220 pré des combes.', 'pré des combes'),
      ('Dossier 12/O3/1950, habite 70000 vezoul.', 'vezoul'),
      ('résidence au 90000 belfaure.', 'belfaure'),
    ]) {
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, isNot(contains(secret)), reason: texte);
    }
  });
}
