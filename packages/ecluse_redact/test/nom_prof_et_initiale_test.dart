import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-900 : « Prof. » et l'initiale de prénom annoncent un patronyme.
/// Noms synthétiques, absents des listes d'Écluse pour la plupart.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  Future<void> masque(String texte, List<String> noms) async {
    final sortie = await redige(texte);
    for (final nom in noms) {
      expect(sortie, isNot(contains(nom)), reason: texte);
    }
  }

  Future<void> intact(String texte) async {
    expect(await redige(texte), texte);
  }

  test('« Prof. » devant un patronyme', () async {
    for (final t in [
      'Avis du Prof. Zanloquin demandé.',
      'Le Prof. Zanloquin passera jeudi.',
      'Vu par le Prof Zanloquin hier.',
      'AVIS DU PROF. ZANLOQUIN DEMANDÉ.',
      'Avis du Prof. Dr Zanloquin demandé.',
    ]) {
      await masque(t, ['Zanloquin', 'ZANLOQUIN'].where(t.contains).toList());
    }
  });

  test('le titre reste lisible, et le nom est retrouvé seul ensuite', () async {
    final sortie =
        await redige('Avis du Prof. Zanloquin. Zanloquin rappellera.');
    expect(sortie, contains('Prof. '));
    expect(sortie, isNot(contains('Zanloquin')));
  });

  test('« Prof » devant un mot du métier ne nomme personne', () async {
    for (final t in [
      'Le Prof. Remplaçant arrive lundi.',
      'Voir le Prof de Sport demain.',
      "Cours du Prof d'Anglais annulé.",
      'Le Prof. Référent sera là.',
    ]) {
      await intact(t);
    }
  });

  test('initiale derrière un mot qui annonce une personne', () async {
    await masque('Transmis à J. Zanloquin ce soir.', ['Zanloquin']);
    await masque('Point fait avec M.-L. Vaurizeau.', ['Vaurizeau']);
    await masque('Ordonnance signée par A.Korvic hier.', ['Korvic']);
    await masque('Réunion avec S. Plofoulx, T. Zanloquin et le service.',
        ['Plofoulx', 'Zanloquin']);
    await masque(
        'Vu avec M. Faure, P. Trenand et le service.', ['Faure', 'Trenand']);
  });

  test('le patronyme lu derrière une initiale est retrouvé seul ensuite',
      () async {
    await masque(
        'Transmis à J. Zanloquin. Zanloquin rappellera.', ['Zanloquin']);
  });

  test("« M. » suivi d'un prénom et d'un nom reste masqué en entier", () async {
    await masque(
        '13 avril 1992 M.\nKarim Brisemotte de M. Claude Petit 02/04/2019.',
        ['Claude', 'Petit', 'Brisemotte']);
  });

  test("une lettre suivie d'un point n'est pas une initiale", () async {
    for (final t in [
      'A. Bilan',
      'Il faut passer à B. Traitement en cours.',
      'Passage de la classe A à C. Amélioration notée.',
      'On est passé de A à B. Puis retour.',
      'Tension relevée à T. Haute ce matin.',
      'Voir avec la salle B. Prévoir le matériel.',
      "Sérologie de l'hépatite B. Contrôle prévu.",
      'Carence en vitamine D. Bilan à revoir.',
      'Repas servi à la table C. Patient calme.',
    ]) {
      await intact(t);
    }
  });
}
