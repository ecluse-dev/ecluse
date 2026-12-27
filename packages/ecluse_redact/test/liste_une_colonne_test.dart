import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1340 : une liste à une seule colonne sous « Nom » ou « Patient » partait
/// en clair, faute de séparateur. Tout est inventé.
void main() {
  Future<List<String>> lignes(String t) async =>
      (await Ecluse.redact(t)).maskedText.split('\n');

  for (final titre in ['Nom', 'Patient', 'Nom du patient', 'NOM :']) {
    test('« $titre » puis des patronymes en capitales', () async {
      const noms = ['QUORVAUX', 'VASTREDELMAS', 'ZORVI-MONTIER', "D'BRELAN"];
      final sortie = await lignes('$titre\n${noms.join('\n')}');
      for (final n in noms) {
        expect(sortie, isNot(contains(n)));
      }
      expect(sortie.first, titre);
    });
  }

  test('la liste s’arrête à la première ligne d’une autre forme', () async {
    final sortie = await lignes(
        'Nom\nQUORVAUX\nVASTREDELMAS\nZORVIMONTIER\n\nSUITE DU DOCUMENT');
    expect(sortie.last, 'SUITE DU DOCUMENT');
  });

  test('une colonne de mots courants reste lisible', () async {
    const t = 'Nom\nCOMPRESSES\nCUISINE\nMATIN\nACCUEIL';
    expect((await Ecluse.redact(t)).maskedText, t);
  });

  test('sous « Désignation », rien ne change', () async {
    const t = 'Désignation\nQUORVAUX\nVASTREDELMAS\nZORVIMONTIER';
    expect((await Ecluse.redact(t)).maskedText, t);
  });
}
