import 'package:ecluse_redact/src/heuristics/casse.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût de `casseDuTexte` sur un titre à capitale répété (P2-451, mesure
/// P2-435).
///
/// Constat sur `main` (`tool/mesure_cout_hostile.dart --redact`) : « Mme et »
/// répété, `casseDuTexte` 91 ms à 64 Kio, 1,0 s à 256 Kio, 12,5 s à 512 Kio ;
/// `Ecluse.redact` 91 s à 512 Kio. Pour chaque titre suivi d'un mot en
/// minuscules, la suite était lue sur une copie de tout le reste du texte
/// (`text.substring(m.end)`). Texte synthétique, aucun nom.
void main() {
  const motif = 'Mme et ';

  test('« Mme et » répété : casseDuTexte en coût linéaire', () async {
    await expectCroissanceLineaire(
      (n) => casseDuTexte(motif * n),
      n: 64 * 1024 ~/ motif.length,
      raison: 'casseDuTexte',
    );
  });

  // Le titre n'est neutre que suivi d'un mot en minuscules : la lecture de la
  // suite garde ses bornes après la correction.
  for (final (texte, attendu) in [
    ('Mme et le reste', CasseTexte.minuscules),
    ('Mme. dupont viendra', CasseTexte.minuscules),
    ('le rdv de Mme dupont', CasseTexte.minuscules),
    ('Mme Dupont viendra', CasseTexte.ordinaire),
    ('la note de Mme', CasseTexte.ordinaire),
    ('la note de Mme.', CasseTexte.ordinaire),
    ('rdv Mme 12 mai', CasseTexte.ordinaire),
  ]) {
    test('casse de « $texte » : $attendu', () {
      expect(casseDuTexte(texte), attendu);
    });
  }
}
