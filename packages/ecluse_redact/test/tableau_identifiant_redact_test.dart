import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1033 (décision 277) : la colonne lue par `cellulesDIdentifiants` est bien
/// masquée dans ce que reçoit le LLM, et se restaure.
void main() {
  for (final sep in const [';', ',', '\t', '|']) {
    for (final entete in const ['Matricule', 'ID client', 'customer_id']) {
      test('masqué : « $entete », séparateur « ${sep == '\t' ? 'tab' : sep} »',
          () async {
        final texte = '$entete${sep}Service\nEMP212968${sep}Cardiologie\n'
            'EMP212969${sep}Pharmacie';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('EMP')));
        expect(r.maskedText, contains('Cardiologie'));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  test('lisible : colonnes « Référence produit » et « Lot »', () async {
    const texte = 'Référence produit;Lot\nGX212968;B2026';
    expect((await Ecluse.redact(texte)).maskedText, texte);
  });
}
