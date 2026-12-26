// P2-1173 : « la famille x », « les époux x » en minuscules. Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte, [Dossier? dossier]) async {
  final r = await Ecluse.redact(texte, dossier: dossier);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  group('le nom est masqué', () {
    for (final texte in const [
      'la famille quorvaux appelle.',
      'les époux quorvaux sont là.',
      'les enfants quorvaux viennent.',
      'famille quorvaux : absente.',
      'les consorts quorvaux refusent.',
      'le couple quorvaux vient.',
      'avec la famille\u00A0quorvaux ce jour.',
      'la famille de quorvaux.',
    ]) {
      test(texte, () async {
        expect(await _masque(texte), isNot(contains('quorvaux')));
      });
    }
  });

  test('le nom est repris dans le texte et le dossier', () async {
    final dossier = Dossier();
    final a =
        await _masque('la famille kerlovin appelle. kerlovin attend.', dossier);
    expect(a, isNot(contains('kerlovin')));
    final b = await _masque('il ne faut pas lever kerlovin.', dossier);
    expect(b, isNot(contains('kerlovin')));
  });

  group('rien n\'est masqué', () {
    for (final texte in const [
      'la famille appelle.',
      'les enfants dorment.',
      'la famille proche.',
      'la famille de la résidente.',
      'les enfants sont là.',
      'les époux sont présents.',
      'la famille inquiète.',
      'des enfants à charge.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });
}
