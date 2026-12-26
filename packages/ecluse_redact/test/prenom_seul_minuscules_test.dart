import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1167 : prénom seul dans un texte sans aucune majuscule. Phrases
/// fabriquées.
void main() {
  Future<String> rendu(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  test('un prénom sans homographe est masqué, même en tête', () async {
    expect(await rendu('colette et josette sont au salon.'),
        '[NOM_1] et [NOM_2] sont au salon.');
    expect(await rendu('elle réclame colette depuis ce matin'),
        'elle réclame [NOM_1] depuis ce matin');
  });

  test('un homographe n\'est lu que derrière un verbe ou une liaison',
      () async {
    expect(await rendu('on a vu rose hier'), 'on a vu [NOM_1] hier');
    for (final texte in const [
      'la rose est fanée',
      'porter la charlotte avant d\'entrer',
      'réunion en mai, puis en avril',
    ]) {
      expect(await rendu(texte), texte, reason: texte);
    }
  });

  test('rien de plus dès qu\'une majuscule est présente', () async {
    const texte = 'Elle réclame toujours josette.';
    final avant = (await Ecluse.redact(texte)).entities;
    expect(avant.where((e) => e.confidence == 0.55), isEmpty);
  });

  test('le dossier n\'apprend pas le prénom', () async {
    final dossier = Dossier();
    await Ecluse.redact('on a vu rose hier', dossier: dossier);
    final suite = await Ecluse.redact('la rose est fanée', dossier: dossier);
    expect(suite.maskedText, 'la rose est fanée');
  });
}
