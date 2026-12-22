import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Une paire « Prénom Nom » masquée grâce à l'INSEE établit son patronyme
/// (P2-879, fiche A de `agent/specs/P2-847.md` § 5) : « Vu Allard hier. »
/// restait en clair 299 / 300. « Solène » et « Josiane » ne sont pas dans la
/// liste de prénoms écrite à la main. Noms inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const phrases = [
    'Solène Allard est venue.\n\nVu Allard hier.',
    'Josiane Quorvaux est venue. Quorvaux revient demain.',
    'Solène QUORVAUX est venue.\n\nVu Quorvaux hier.',
    'Vu Quorvaux hier. Solène Quorvaux attend.',
    'Solène\u00A0Quorvaux attend. Appeler la fille de QUORVAUX.',
  ];
  for (final phrase in phrases) {
    test('rattrapé : $phrase', () async {
      final sortie = (await masque(phrase)).toLowerCase();
      expect(sortie, isNot(contains('quorvaux')), reason: sortie);
      expect(sortie, isNot(contains('allard')), reason: sortie);
    });
  }

  // Variante étroite : avec un article, en minuscules ou sans contexte, le mot
  // reste lisible, comme avant.
  const lisibles = [
    'La Quorvaux du soir.',
    'Vu quorvaux hier.',
    'Quorvaux du soir.',
  ];
  for (final suite in lisibles) {
    test('lisible : $suite', () async {
      expect(await masque('Solène Quorvaux attend.\n$suite'), endsWith(suite));
    });
  }

  // Un second mot courant n'établit rien.
  const temoins = {
    'Solène Lundi est notée. Revoir lundi.': 'Revoir lundi.',
    'Solène Santé ouvre. La Santé publique.': 'La Santé publique.',
    'Josiane Marie attend. Sonner Marie.': null,
  };
  for (final MapEntry(:key, :value) in temoins.entries) {
    if (value == null) continue;
    test('non établi : $key', () async {
      expect(await masque(key), endsWith(value));
    });
  }

  test('sans la table des prénoms, rien ne change', () async {
    const texte = 'Solène Quorvaux est venue. Vu Quorvaux hier.';
    final r = await Ecluse.redact(texte, prenomsInsee: PrenomsInsee.desactive);
    expect(r.maskedText, texte);
  });
}
