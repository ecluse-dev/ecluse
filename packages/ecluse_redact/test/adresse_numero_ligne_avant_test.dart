import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1319 : le numéro de voie resté en fin de ligne (« demeurant 12⏎rue
/// Pasteur ») partait en clair. Adresses synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('avec code postal, le numéro rejoint sa voie', () async {
    for (final t in [
      'demeurant 12\nrue Pasteur, 39100 Dole.',
      'demeurant 12 \r\nRue Pasteur, 39100 Dole.',
      'demeurant 12,\nrue Pasteur, 39100 Dole.',
      'demeurant 12 bis\nrue Pasteur, 39100 Dole.',
      'Adresse : 12\nrue Pasteur\n39100 Dole.',
      '12\nrue Pasteur, 39100 Dole.',
    ]) {
      final sortie = await redige(t);
      expect(sortie, isNot(contains('12')), reason: t);
      expect(sortie, isNot(contains('Pasteur')), reason: t);
    }
  });

  test('sans code postal, derrière un mot d’adresse ou en tête de ligne',
      () async {
    for (final t in [
      'demeurant 12\nrue des Zanloquins.',
      'Il habite au 12\nrue Pasteur.',
      'Domiciliée : 12\navenue de la Gare.',
      '12\nrue des Zanloquins.',
    ]) {
      final sortie = await redige(t);
      expect(sortie, isNot(contains('12')), reason: t);
      expect(sortie, isNot(matches('Zanloquins|Pasteur|Gare')), reason: t);
    }
  });

  test('ce qui n’est pas un numéro de voie reste lisible', () async {
    for (final t in [
      'Il y a 12\nrésidents présents.',
      'Voir page 3\nchemin de soins.',
      'Voir page 3\nChemin de Ronde.',
      'Il a suivi 3\ncours de français.',
      'Prévoir 2\nPassage à 8 h.',
    ]) {
      expect(await redige(t), t);
    }
  });

  test('un nombre qui n’est pas un numéro de voie ne rejoint pas l’adresse',
      () async {
    for (final (texte, garde) in [
      ('Voir page 3\nrue Pasteur, 39100 Dole.', 'page 3\n'),
      ('Chambre 4\nrue Pasteur, 39100 Dole.', 'Chambre 4\n'),
      ('Installé depuis 2019\nrue Pasteur, 39100 Dole.', '2019\n'),
      ('Le 03/12\nrue Pasteur, 39100 Dole.', '03/12\n'),
    ]) {
      expect(await redige(texte), contains(garde), reason: texte);
    }
  });

  test('un numéro de téléphone en fin de ligne reste masqué en entier',
      () async {
    final sortie =
        await redige('Tél. 06 39 98 12 34\nrue Pasteur, 39100 Dole.');
    expect(sortie, isNot(matches(r'\d\d')));
  });

  test('un code postal qui suit la voie n’est jamais coupé', () async {
    final r = await Ecluse.redact('Habite 77\nrue des Lilas 70704\nVesoul');
    expect(r.maskedText, isNot(contains(']4')));
  });
}
