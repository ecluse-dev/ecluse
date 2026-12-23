import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-921 : adresse coupée par une fin de ligne (règle V1 + C1 de
/// `agent/specs/P2-880.md`). Adresses synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  Future<void> masque(String texte, String mot) async =>
      expect(await redige(texte), isNot(contains(mot)), reason: texte);

  test('voie coupée après le type de voie ou le mot de liaison', () async {
    await masque('Habite 12 rue\ndes Zanloquins 25000 Besançon.', 'Zanloquins');
    await masque('Habite 12 rue des\nZanloquins 25000 Besançon.', 'Zanloquins');
    await masque('Habite 3 bis, avenue de la\nZanloquine.', 'Zanloquine');
    await masque("Habite 8 chemin de\nl'Orbillet.", 'Orbillet');
    await masque('Habite 12 rue\r\ndes Zanloquins.', 'Zanloquins');
  });

  test('code postal coupé de la commune, voie numérotée sur la ligne',
      () async {
    await masque(
        'Habite 12 rue des Lilas 25000\nZanloquinville.', 'Zanloquinville');
    await masque(
        'Habite 12 rue des Lilas, 25000\nZanloquinville.', 'Zanloquinville');
  });

  test('sans voie numérotée, les lignes restent séparées', () async {
    for (final t in [
      'Code postal : 25000\nZanloquin à revoir.',
      'Référence du lot 25000\nLivraison prévue.',
      'Voir la rue\nbarrée depuis lundi.',
      'Il a suivi 3 cours\nPatient à revoir.',
      'Prévoir 2 passage\nMerci de confirmer.',
    ]) {
      final sortie = await redige(t);
      expect(sortie, contains('\n${t.split('\n')[1]}'), reason: t);
    }
  });

  // Reprise (décision 258) : recoller ne doit jamais démasquer un caractère.
  // Les deux lectures, avec et sans recollement, sont unies.
  test('un nom masqué sans recollement le reste', () async {
    for (final (texte, nom) in [
      ('paul 3 rue des lilas 70112\nSaint\nMalo vasseur', 'vasseur'),
      (
        'mme durand habite 3 rue des tilleuls 70112\nSaint\nMalo vasseur',
        'vasseur'
      ),
      (
        'solène martin FR77 2809\t7617 3526 8883 6997 602\n'
            '31 place du\nMarché à 14h.',
        'martin'
      ),
    ]) {
      await masque(texte, nom);
    }
  });

  // Sonde de #1471 : un nom avalé par l'adresse recollée n'était plus appris
  // par le dossier et partait en clair dans la pièce suivante.
  test('dossier : les noms appris sans recollement le restent', () async {
    for (final (piece, suite, nom) in [
      (
        'Adresse : 12 rue des Lilas 25000\nMme Vuillemot Lucie',
        'Appeler Vuillemot.',
        'Vuillemot'
      ),
      (
        '12 rue des Lilas 25000\nPaul Brisemotte, né le 3 mai 1950',
        'Brisemotte refuse le traitement.',
        'Brisemotte'
      ),
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(piece, dossier: dossier);
      final r = await Ecluse.redact(suite, dossier: dossier);
      expect(r.maskedText, isNot(contains(nom)), reason: piece);
    }
  });
}
