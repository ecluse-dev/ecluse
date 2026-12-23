import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1027 : nom inconnu derrière un introducteur fort (`agent/specs/P2-1003.md`).
/// Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('forme « Mot I. Mot » derrière les six introducteurs', () {
    const cas = [
      'Je soussigné, Charlie T. Ward, atteste être présent.',
      'Je soussignée Zainab R. Chaudhry atteste la visite.',
      'Signé : U. Halvorsen',
      'En présence de Zainab R. Chaudhry, la clé est remise.',
      'À l\'attention de U. Halvorsen.',
      'Nous recevons notre client, Charlie T. Ward, jeudi.',
      'JE SOUSSIGNÉ Charlie T. Ward atteste.',
    ];
    for (final texte in cas) {
      test(texte, () async {
        final sortie = await masque(texte);
        for (final nom in [
          'Ward',
          'Chaudhry',
          'Halvorsen',
          'Zainab',
          'Charlie'
        ]) {
          expect(sortie, isNot(contains(nom)));
        }
      });
    }
  });

  group('tout nom derrière « représenté(e) par »', () {
    for (final (texte, nom) in const [
      (
        'Représenté par Obinna Ikwuemesi, le bailleur donne congé.',
        'Ikwuemesi'
      ),
      ('La société, représentée par Wojtkowiak, accepte.', 'Wojtkowiak'),
      ('Représenté(e) par : Agnieszka WRÓBEL', 'WRÓBEL'),
    ]) {
      test(texte, () async {
        expect(await masque(texte), isNot(contains(nom)));
      });
    }
  });

  group('ce qui n\'est pas un nom reste lisible', () {
    for (final (texte, lisible) in const [
      ('À l\'attention de la salle B. Étage.', 'Étage'),
      ('À l\'attention de Bâtiment C. Accueil', 'Accueil'),
      ('Signé : Lot A. Peinture', 'Peinture'),
      ('Représenté par son Président.', 'Président'),
      ('Représenté par La Direction.', 'Direction'),
      ('Représenté par l\'UDAF.', 'UDAF'),
      ('Représenté par Monsieur le Maire.', 'Maire'),
      ('Représentée par Cabinet Juridique.', 'Juridique'),
      ('Représenté par CCAS.', 'CCAS'),
      // Devant l'initiale, un mot qui n'est pas un prénom.
      ('À l\'attention de Désenfumage B. Nord.', 'Désenfumage'),
      ('Signé : Balnéothérapie C. Matin', 'Balnéothérapie'),
      // Hors des six introducteurs, rien ne change.
      ('Voir Salle B. Étage.', 'Étage'),
      ('Signé à Dole le 3 mai.', 'Dole'),
    ]) {
      test(texte, () async {
        expect(await masque(texte), contains(lisible));
      });
    }
  });

  test('le dossier n\'apprend rien de cette seule lecture', () async {
    const suite = 'Vu Ikwuemesi hier.';
    final dossier = Dossier();
    await Ecluse.redact('Représenté par Obinna Ikwuemesi.', dossier: dossier);
    final dansLeDossier = await Ecluse.redact(suite, dossier: dossier);
    expect(dansLeDossier.maskedText, await masque(suite));
  });

  test('la restauration rend le texte d\'origine', () async {
    const texte = 'Je soussigné, Charlie T. Ward, atteste être présent.';
    final resultat = await Ecluse.redact(texte);
    expect(Ecluse.restore(resultat.maskedText, resultat.mapping), texte);
  });
}
