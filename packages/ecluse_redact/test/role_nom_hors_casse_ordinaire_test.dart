// P2-1231 : « la salariée x », « LE CLIENT X ». Noms inventés.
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
      'la salariée quorvaux est absente.',
      'le salarié quorvaux a démissionné.',
      'le stagiaire quorvaux arrive lundi.',
      "l'élève quorvaux mange peu.",
      'l’élève quorvaux, en retard.',
      'la cliente quorvaux rappelle.',
      'élève quorvaux : absent.',
      'le stagiaire de quorvaux.',
      'le client\u00A0quorvaux a payé.',
      'LE CLIENT QUORVAUX A PAYÉ.',
      'LA SALARIÉE QUORVAUX EST ABSENTE.',
      "L'ÉLÈVE QUORVAUX MANGE PEU.",
      'LE SALARIE QUORVAUX A DEMISSIONNE.',
    ]) {
      test(texte, () async {
        expect(
            (await _masque(texte)).toLowerCase(), isNot(contains('quorvaux')));
      });
    }
  });

  test('le nom est repris dans le texte et le dossier', () async {
    final dossier = Dossier();
    final a =
        await _masque('le client kerlovin a payé. kerlovin dort.', dossier);
    expect(a, isNot(contains('kerlovin')));
    final b = await _masque('il ne faut pas lever kerlovin.', dossier);
    expect(b, isNot(contains('kerlovin')));
  });

  group('rien n\'est masqué', () {
    for (final texte in const [
      'le client régulier.',
      'la salariée absente.',
      'le stagiaire infirmier.',
      'le client de la banque.',
      'le client a payé.',
      'le salarié en arrêt.',
      "l'élève est parti.",
      'LE CLIENT RÉGULIER.',
      'LA SALARIÉE ABSENTE.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });
}
