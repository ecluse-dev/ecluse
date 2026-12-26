// P2-1204 : « La petite X », « La jeune X », « Le couple X ». Noms inventés.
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
      'La petite Quorvaux dort.',
      'Le petit Quorvaux mange.',
      'La jeune Quorvaux est là.',
      'Le jeune Quorvaux arrive.',
      'Vu la jeune Quorvaux.',
      'Le couple Quorvaux vient.',
      'Ce couple Quorvaux refuse.',
      'Couple Quorvaux : entretien.',
      'La petite\u00A0Quorvaux pleure.',
      'Les petits Quorvaux dorment.',
    ]) {
      test(texte, () async {
        expect(await _masque(texte), isNot(contains('Quorvaux')));
      });
    }
  });

  test('le nom est repris dans le texte et le dossier', () async {
    final dossier = Dossier();
    final a =
        await _masque('La petite Kerlovin dort. Kerlovin mange.', dossier);
    expect(a, isNot(contains('Kerlovin')));
    final b = await _masque('Il ne faut pas lever Kerlovin.', dossier);
    expect(b, isNot(contains('Kerlovin')));
  });

  group('rien n\'est masqué', () {
    for (final texte in const [
      'La petite Sieste du matin.',
      'La jeune Femme est là.',
      'Le couple Marié vient.',
      'La petite sieste du matin.',
      'La jeune femme est là.',
      'Le petit Déjeuner est servi.',
      'La petite Toilette est faite.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });
}
