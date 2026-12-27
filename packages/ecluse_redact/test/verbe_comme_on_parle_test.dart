import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1336 (décision 332) : « gauthier veux sortir ».
void main() {
  const prenoms = [
    'gauthier', 'julien', 'sophie', 'karim', 'léa', //
    'paul', 'nadia', 'hugo', 'claire', 'mehdi',
  ];
  const verbes = ['veux', 'peux', 'sest'];

  test('le verbe reste lisible, le prénom masqué', () async {
    final fautes = <String>[];
    for (final prenom in prenoms) {
      for (final verbe in verbes) {
        for (final texte in [
          '$prenom $verbe sortir',
          'bonjour, $prenom $verbe sortir',
          'mme $prenom $verbe sortir',
        ]) {
          final r = (await Ecluse.redact(texte)).maskedText;
          if (!r.contains('$verbe sortir') || r.contains(prenom)) {
            fautes.add('$texte -> $r');
          }
        }
      }
    }
    expect(fautes, isEmpty);
  });

  test('le dossier n’apprend pas le verbe', () async {
    for (final verbe in verbes) {
      final dossier = Dossier();
      await Ecluse.redact('gauthier $verbe sortir', dossier: dossier);
      final r = await Ecluse.redact('je $verbe partir', dossier: dossier);
      expect(r.maskedText, 'je $verbe partir');
    }
  });

  test('« bosse » et un nom à majuscule restent masqués', () async {
    for (final (texte, secret) in [
      ('gauthier bosse demain', 'bosse'),
      ('Vu Paul Veux ce matin', 'Veux'),
      ('vu paul veuxin ce matin', 'veuxin'),
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, isNot(contains(secret)),
          reason: texte);
    }
  });
}
