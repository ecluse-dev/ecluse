import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1232 : numéro après « Cedex », ligne vide, arrondissement écrit
/// (tâches C et D de `agent/specs/P2-405.md`). Adresses inventées.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le numéro derrière « Cédex » et « Cedex 123 » est masqué', () async {
    for (final texte in const [
      'BP 42\n75001 Paris Cédex 07\nMerci.',
      'BP 42\n69001 Lyon Cedex 444\nMerci.',
      'BP 42\n33000 Bordeaux, Cédex 12\nMerci.',
    ]) {
      // P2-1668 : la boîte postale part avec l'adresse.
      expect(await masque(texte), '[ADRESSE_1]\nMerci.', reason: texte);
    }
  });

  test('« Cedex » derrière un arrondissement écrit', () async {
    expect(await masque('BP 47\n75019 Paris 19e Cedex\nMerci.'),
        '[ADRESSE_1]\nMerci.');
  });

  test('ligne vide entre le code postal et la commune', () async {
    for (final texte in const [
      'BP 88 75001\n\nParis Cedex 04\nMerci.',
      'BP 11\r\n69001\r\n\r\nLyon Cedex 07\r\nMerci.',
    ]) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('Cedex')), reason: texte);
      expect(sortie, isNot(contains(RegExp(r'\d{5}'))), reason: texte);
    }
  });

  test('en minuscules derrière un nom en casse ordinaire', () async {
    final sortie =
        await masque('Mme Vaurelec\n75001 paris cedex 01\nMerci de répondre.');
    expect(sortie, isNot(contains('paris')));
    expect(sortie, isNot(contains('cedex')));
  });

  test('ce qui n’est pas un numéro de Cedex reste hors de l’adresse', () async {
    const cas = {
      '75001 Paris Cedex\n444 dossiers': '\n444 dossiers',
      '75001 Paris Cédex 250 agents': ' 250 agents',
      '75001 Paris Cédex 9e étage': ' 9e étage',
      '75001 Paris Cédex 2026 dossiers': ' 2026 dossiers',
    };
    for (final MapEntry(key: texte, value: reste) in cas.entries) {
      expect(await masque(texte), endsWith(reste), reason: texte);
    }
  });

  test('un téléphone ou une date derrière « Cedex » restent entiers', () async {
    for (final texte in const [
      '75001 Paris Cédex 06 12 34 56 78',
      '75001 Paris Cédex 12/03/1980',
    ]) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('34 56')), reason: texte);
    }
    expect(await masque('75001 Paris Cédex 06 12 34 56 78'),
        endsWith('[TELEPHONE_1]'));
  });

  test('deux paragraphes séparés par une ligne vide restent lisibles',
      () async {
    const texte = 'Nous avons reçu 75001\n\nParis est agréable au printemps.';
    expect(await masque(texte), texte);
  });
}
