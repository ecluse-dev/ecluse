import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/vocabulaire_courant.dart';
import 'package:test/test.dart';

/// P2-1495 : des noms d'objets seulement. « Imprimante LEXMARK » reste
/// lisible ; aucun mot qui peut précéder le nom d'une personne n'est versé.
/// Personnes et marques inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final mot in const [
    'Imprimante',
    'Routeur',
    'Cartouche',
    'Aspirateur'
  ]) {
    final texte = 'Nous avons reçu $mot LEXMARK ce matin.';
    test('reste lisible : $texte', () async {
      expect(await masque(texte), texte);
    });
  }

  // Les cas de la sonde de #2027, et les mots retirés par prudence : la
  // personne reste masquée.
  for (final mot in const [
    'Victime', 'Victimes', 'Accusé', 'Accusée', 'Juriste', 'Magistrat', //
    'Légataire', 'Héritiers', 'Cohéritier', 'Preneur', 'Avoué', 'Économe',
    'Créanciers', 'Transporteur', 'Tuteur', 'Indivision', 'Litige', 'Héritier',
    'Garage', 'Visière', 'Valve',
  ]) {
    test('« $mot QUORVAUX » : le nom reste masqué', () async {
      for (final t in ['$mot QUORVAUX', '- $mot QUORVAUX : absent']) {
        expect(await masque(t), isNot(contains('QUORVAUX')), reason: t);
      }
    });
  }

  test('la paire à prénom inconnu reste masquée', () async {
    expect(await masque('Merci de prévenir Ylonia LE GALL.'),
        'Merci de prévenir [NOM_1].');
    expect(
        await masque('Imprimante de Soanig DURAND.'), 'Imprimante de [NOM_1].');
  });

  test('les noms d’objets comptent au singulier et au pluriel', () {
    expect(
        vocabulaireCourant, containsAll(['imprimante', 'routeur', 'routeurs']));
  });

  test('les mots retirés ne sont pas versés', () {
    for (final mot in const [
      'victime', 'accuse', 'juriste', 'heritiers', 'transporteur', //
      'gelule', 'indivision',
    ]) {
      expect(vocabulaireCourant, isNot(contains(mot)));
    }
  });

  test('un nom commun qui est aussi un nom de l’Insee n’est pas versé', () {
    expect(vocabulaireCourant, isNot(contains('marteau')));
  });
}
