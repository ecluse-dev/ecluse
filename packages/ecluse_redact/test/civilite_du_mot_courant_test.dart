import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1251 : derrière « mme du », « mr des », « mme de la », un mot du
/// vocabulaire courant reste lisible ; un nom reste masqué et se restaure.
void main() {
  for (final t in const [
    'vu mme du fauteuil ce matin',
    'mr des lunettes est reparti',
    'mme de la serviette est partie',
    'vu mme du bracelet ce matin',
  ]) {
    test('reste lisible : $t', () async {
      expect((await Ecluse.redact(t)).maskedText, t);
    });
  }

  for (final t in const [
    'vu mme du quorvaux ce matin',
    'mr des quorvaux est reparti',
    'mme de la quorvaux est partie',
    'vu mme du chèze ce matin',
    'vu mme du gardère ce matin',
    'mme du\u00a0quorvaux va bien',
  ]) {
    test('masqué et restauré : $t', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('quorvaux')));
      expect(r.maskedText, isNot(contains('chèze')));
      expect(r.maskedText, isNot(contains('gardère')));
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    });
  }
}
