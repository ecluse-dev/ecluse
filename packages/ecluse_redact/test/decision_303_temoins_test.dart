import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Témoins du pilote (décision 303) : un logiciel n'est pas un prénom. Le
/// comparatif publié comptait 11 documents masqués à tort sur 480 ; `main` en
/// était à 29, dont 18 pour « Excel ».
void main() {
  for (final texte in [
    'Livraison Excel prévue lundi.',
    'Formation Excel reportée à mardi.',
    'Formation Osiris terminée.',
    'Le matériel livré par Renault Master est rangé.',
  ]) {
    test('reste tel quel : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  test('un prénom rare devant un participe reste masqué', () async {
    final r = await Ecluse.redact('Visite Solène prévue lundi.');
    expect(r.maskedText, isNot(contains('Solène')));
  });

  test('« Nom : EL HADJ X » est repris dans la pièce suivante', () async {
    for (final tete in ['EL HADJ', 'BEN HADJ']) {
      final dossier = Dossier();
      await Ecluse.redact('Nom : $tete ZAVRILLEC', dossier: dossier);
      final r = await Ecluse.redact('$tete ZAVRILLEC AUSSI.', dossier: dossier);
      expect(r.maskedText, isNot(contains(tete)), reason: r.maskedText);
    }
  });
}
