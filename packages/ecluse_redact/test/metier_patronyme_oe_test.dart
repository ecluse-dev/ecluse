import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « œ » et « Œ » sont hors de la classe de lettres du patronyme : derrière un
/// métier, « Lebœuf » sortait « [NOM_1]œuf » (P2-972, `agent/specs/P2-962.md`).
/// Noms fabriqués.
void main() {
  const metiers = [
    "L'infirmière",
    'L’infirmier',
    "L'aide-soignante",
    'Le médecin',
    'Le psychologue',
    "L'assistante sociale",
    'La cadre de santé',
    'Le kiné',
    'L’avocat',
    'La secrétaire',
  ];
  const noms = [
    'Lebœuf',
    'Rœlandt',
    'Crœquant',
    'Dubœuq',
    'Mahœdic',
    'Sœlvin',
    'Œuvrard',
    'Œillard',
    'Bœlle-Quorvaux',
    'Quorvaux-Lebœuf',
  ];
  const suites = [' a appelé.', ' est là.'];

  final cas = [
    for (final metier in metiers)
      for (final nom in noms)
        for (final suite in suites) (metier, nom, suite),
  ];

  test('métier + patronyme à « œ » : 200 cas masqués en entier', () async {
    expect(cas, hasLength(200));
    var enClair = 0;
    final exemples = <String>[];
    for (final (metier, nom, suite) in cas) {
      final texte = '$metier $nom$suite';
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      if (r.maskedText != '$metier [NOM_1]$suite') {
        enClair++;
        if (exemples.length < 5) exemples.add(r.maskedText);
      }
    }
    expect(enClair, 0, reason: exemples.join(' | '));
  });

  // Le nom lu derrière un métier seul n'est pas repris dans la pièce suivante,
  // avec ou sans « œ » : seule la restauration du dossier est contrôlée ici.
  test('dossier de deux pièces : masqué en pièce 1, restauration exacte',
      () async {
    for (final nom in noms) {
      final dossier = Dossier();
      final premiere = "L'infirmière $nom a appelé.";
      final seconde = 'Vu $nom lundi.';
      final un = await Ecluse.redact(premiere, dossier: dossier);
      final deux = await Ecluse.redact(seconde, dossier: dossier);
      expect(un.maskedText, "L'infirmière [NOM_1] a appelé.", reason: nom);
      expect(dossier.restore(un.maskedText), premiere);
      expect(dossier.restore(deux.maskedText), seconde);
    }
  });

  test('particule devant un patronyme à « œ »', () async {
    expect((await Ecluse.redact('Le kiné Le Bœuf vient.')).maskedText,
        'Le kiné [NOM_1] vient.');
  });
}
