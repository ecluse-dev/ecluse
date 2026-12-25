import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-411 : le premier prénom d'une liste, en tête de ligne et absent de la
/// liste écrite des prénoms, restait en clair devant le patronyme masqué.
/// Toutes les personnes sont fictives.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  /// Vrai si aucun des [mots] ne reste dans le texte masqué de [texte].
  Future<void> attendMasques(String texte, List<String> mots) async {
    final sortie = await masque(texte);
    for (final mot in mots) {
      expect(sortie, isNot(contains(mot)), reason: texte);
    }
  }

  group('premier prénom de la liste en tête', () {
    const tetes = ['', 'Synthèse.\n', 'Synthèse. ', '- ', '• ', '  '];
    const prenoms = ['Nolwenn', 'Soizic', 'Mathurin', 'Elouan', 'Yaëlle'];
    for (final tete in tetes) {
      for (final prenom in prenoms) {
        test('« $tete$prenom, … »', () async {
          final texte = '$tete$prenom, Joris et Maëlle Querlin sont venus.';
          await attendMasques(texte, [prenom, 'Joris', 'Maëlle', 'Querlin']);
        });
      }
    }

    test('liste de quatre', () async {
      await attendMasques(
          'Nolwenn, Soizic, Joris et Maëlle Querlin sont venus.', //
          ['Nolwenn', 'Soizic', 'Joris', 'Maëlle', 'Querlin']);
    });

    test('la restauration reste exacte', () async {
      const texte = 'Nolwenn, Joris et Maëlle Querlin sont venus.';
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  group('voisins laissés lisibles', () {
    for (final mot in [
      'Merci', 'Bonjour', 'Absents', 'Présents', 'Depuis', 'Ensuite', //
      'Famille', 'Objet', 'Réunion', 'Lundi', 'Demain', 'Urgent', //
      'Besançon', 'Vesoul', 'Sinon', 'Ensemble',
    ]) {
      test('« $mot, Joris et Maëlle Querlin »', () async {
        expect(await masque('$mot, Joris et Maëlle Querlin sont venus.'),
            startsWith('$mot, '));
      });
    }

    test('« Lundi, mardi et mercredi Martin »', () async {
      expect(await masque('Lundi, mardi et mercredi Martin était absent.'),
          startsWith('Lundi, mardi et mercredi '));
    });

    test('pas de « et » : la liste n\'est pas reconnue', () async {
      expect(await masque('Nolwenn, Maëlle Querlin est venue.'),
          startsWith('Nolwenn, '));
    });
  });
}
