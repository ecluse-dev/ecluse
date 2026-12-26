import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1254 : « sa fille quorvaux », « son fils tassvaux » en minuscules, avec un
/// patronyme inconnu des listes : en clair 200 fois sur 200. Toutes les valeurs
/// sont inventées.
void main() {
  const masques = {
    'sa fille quorvaux passera demain': 'quorvaux',
    'vu son fils tassvaux ce matin.': 'tassvaux',
    'appel de la fille nervaux, à rappeler.': 'nervaux',
    'le fils brelard': 'brelard',
    'sa fille aînée tassvaux est venue': 'tassvaux',
    'sa petite-fille, malvier, appelle.': 'malvier',
    'sa fille yvette quorvaux': 'quorvaux',
    'Sa fille quorvaux passera.': 'quorvaux',
    'SA FILLE QUORVAUX EST VENUE': 'QUORVAUX',
    'sa\u00A0fille\u00A0quorvaux passera': 'quorvaux',
  };
  for (final MapEntry(key: texte, value: nom) in masques.entries) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  const intacts = [
    'sa fille aînée viendra',
    'son fils dort',
    'sa fille est venue',
    'sa mère habite à côté',
    'son fils cadet travaille de nuit',
    'sa fille jumelle appelle souvent',
    'son mari veuf depuis peu',
    'sa fille tutrice signe le contrat',
    'sa femme de ménage passe lundi',
    'le fils de la voisine',
    'sa fille diabétique',
    'son père hospitalisé',
  ];
  for (final texte in intacts) {
    test('intact : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    });
  }

  test('le patronyme établi est repris dans la pièce suivante', () async {
    final dossier = Dossier(regle: RegleNoms.inclusion);
    await Ecluse.redact('sa fille brelard vient.', dossier: dossier);
    final r = await Ecluse.redact('brelard dort.', dossier: dossier);
    expect(r.maskedText, isNot(contains('brelard')));
    expect(Ecluse.restore(r.maskedText, r.mapping), 'brelard dort.');
  });
}
