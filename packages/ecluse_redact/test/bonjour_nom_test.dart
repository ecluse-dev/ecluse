import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1725 (mesure `agent/specs/P2-1716.md`) : « Bonjour Zelgof, » en tête de
/// texte laissait le nom en clair.
void main() {
  test('le nom salué en tête de texte est masqué', () async {
    for (final (texte, nom) in [
      ('Bonjour Zelgof,\nVoici le planning.', 'Zelgof'),
      ('\n  Bonsoir Quorvaux , à demain.', 'Quorvaux'),
      ('Bonjour Roux,\nVoici le planning.', 'Roux'),
      ('Bonjour Zelgof-Brimaudel,\nMerci.', 'Brimaudel'),
      ("Bonjour D'Arnot,\nMerci.", 'Arnot'),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('ce qu’on salue sans nommer personne reste lisible', () async {
    for (final mot in [
      'Équipe', 'Madame', 'Docteur', 'Accueil', 'Cuisine', 'Coordination', //
      'Lundi', 'Esat', 'Finess', 'Pavillon', 'Internat', 'Vesoul', 'Merci',
    ]) {
      final texte = 'Bonjour $mot,\nVoici le planning.';
      expect((await Ecluse.redact(texte)).maskedText, texte, reason: mot);
    }
    for (final texte in [
      'Bonjour à tous,\nVoici le planning.',
      'Il a dit Bonjour Zelgof, puis il est parti.',
      'Bonjour Zelgof et merci.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte, reason: texte);
    }
  });

  test('le nom salué n’est pas appris par le dossier', () async {
    final d = Dossier();
    await Ecluse.redact('Bonjour Zelgof,\nVoici le planning.', dossier: d);
    const suite = 'Vu Zelgof lundi.';
    final r = await Ecluse.redact(suite, dossier: d);
    final seul = await Ecluse.redact(suite);
    expect(r.maskedText.contains('Zelgof'), seul.maskedText.contains('Zelgof'));
  });
}
