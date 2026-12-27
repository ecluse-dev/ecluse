import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1375 : « Réf. » sous « c/ Nom », suivi d'un numéro, reste lisible.
/// Noms et numéros inventés.
void main() {
  for (final t in [
    'c/ Martin\nRéf. 24/0153',
    'c/ MARTIN\nRéf. 24/0153',
    'c/ Durand Paul\r\nRéf.\u00A02024-15',
    'Affaire Lenoir c/ Durand\nRéf. 12',
    'c/ Mme Durand\nRéf.3',
  ]) {
    test('« Réf. » lisible : ${t.replaceAll('\n', ' ⏎ ')}', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, contains(RegExp(r'\]\r?\nRéf\.')));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });
  }

  for (final t in [
    'c/ Martin\nRéf 24/0153',
    'c/ Martin\nRef. 24/0153',
    'c/ Martin\nRÉF. 24/0153',
    'c/ Martin\nRéf. dossier',
    'c/ Martin\nRéf. : 24/0153',
    'M. Martin\nRéf. 24/0153',
  ]) {
    test('inchangé : ${t.replaceAll('\n', ' ⏎ ')}', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains(RegExp('R[eéÉ][fF]'))));
    });
  }
}
