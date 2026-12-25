import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1156 (décision 307) : un patronyme homonyme d'un mot courant, appris
/// derrière une civilité, n'est plus repris en minuscules derrière un
/// déterminant, un pronom ou un auxiliaire. Textes inventés.
void main() {
  Future<String> memePiece(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  Future<String> pieceSuivante(String premiere, String suite) async {
    final dossier = Dossier();
    await Ecluse.redact(premiere, dossier: dossier);
    final r = await Ecluse.redact(suite, dossier: dossier);
    dossier.fermer();
    return r.maskedText;
  }

  const lisibles = {
    'Petit': 'Il a eu un petit malaise.',
    'Porte': 'Il porte ses lunettes.',
    'Court': 'Le séjour sera court.',
    'Blanc': 'Il range le blanc.',
    'Brun': 'Un brun est passé.',
    'Doux': 'Le temps est doux.',
    'Grand': 'Il dort dans le grand lit.',
    'Marchand': 'Il est parti chez le marchand.',
    'Berger': 'Le berger passe le soir.',
    'Chevalier': 'Il joue avec un chevalier en bois.',
  };

  test('même pièce : le mot courant reste lisible', () async {
    for (final e in lisibles.entries) {
      final sortie = await memePiece('Mme ${e.key} est arrivée. ${e.value}');
      expect(sortie, contains(e.value), reason: e.key);
      expect(sortie, isNot(contains('Mme ${e.key}')), reason: e.key);
    }
  });

  test('pièce suivante du dossier : le mot courant reste lisible', () async {
    for (final e in lisibles.entries) {
      expect(await pieceSuivante('Mme ${e.key} est arrivée.', e.value), e.value,
          reason: e.key);
    }
  });

  test('un texte tout en minuscules reprend toujours le nom', () async {
    // « Blanc » (adjectif) n’est déjà pas repris en minuscules sur `main`.
    for (final e in lisibles.entries.where((e) => e.key != 'Blanc')) {
      final mot = e.key.toLowerCase();
      final suite = e.value.toLowerCase();
      expect(await pieceSuivante('Mme ${e.key} est arrivée.', suite),
          isNot(contains(mot)),
          reason: e.key);
      expect(
          await memePiece('mme $mot est arrivée. $suite'), isNot(contains(mot)),
          reason: e.key);
    }
  });

  test('sans déterminant, pronom ni auxiliaire : le nom est repris', () async {
    for (final suite in const [
      'Vu petit ce matin.',
      'Appel de petit à 14 h.',
      'Voir avec petit demain.',
      'Sa fille rappelle : petit refuse.',
      'Il a vu petit.',
      'Chambre 4, petit, douche faite.',
      'Vu le.\npetit dort.',
    ]) {
      final sortie = await pieceSuivante('Mme Petit est arrivée.', suite);
      expect(sortie, isNot(contains('petit')), reason: suite);
    }
  });

  test('derrière une civilité, un rôle ou un prénom : le nom est repris',
      () async {
    for (final suite in const [
      'Il voit mme petit demain.',
      'Vu le docteur petit hier.',
      'Le tuteur julie petit a signé.',
    ]) {
      final sortie = await pieceSuivante('Mme Petit est arrivée.', suite);
      expect(sortie, isNot(contains('petit')), reason: suite);
    }
  });

  test('un patronyme qui n’est pas un mot courant est toujours repris',
      () async {
    for (final suite in const [
      'Le quorvaux dort.',
      'Il quorvaux ce matin.',
      'Le référent est quorvaux.',
    ]) {
      final sortie = await pieceSuivante('Mme Quorvaux est arrivée.', suite);
      expect(sortie, isNot(contains('quorvaux')), reason: suite);
    }
  });

  test('avec sa capitale, le mot reste masqué', () async {
    for (final suite in const ['Le Petit dort.', 'Il voit Petit.']) {
      expect(await pieceSuivante('Mme Petit est arrivée.', suite),
          isNot(contains('Petit')),
          reason: suite);
    }
  });

  test('un nom à article (« Le Petit ») est repris derrière son article',
      () async {
    expect(
        await pieceSuivante('Mme Le Petit est arrivée.', 'Vu le petit hier.'),
        isNot(contains('petit')));
    expect(
        await pieceSuivante('Mme Le Petit est arrivée.', 'Un petit malaise.'),
        'Un petit malaise.');
  });

  test('nom à particule : le mot reste repris', () async {
    for (final texte in const [
      'M. Rose De La Tour est là. claude de la tour aussi.',
      'Usager;Nom\nocéane de la tour;ALLARD Océane\nLe Goff;R. De La Tour',
      'Mme Petit est là. paul le petit signe. Vu le petit.',
      'Mme Pont est là. Vu jean du pont.',
    ]) {
      final sortie = await memePiece(texte);
      expect(sortie, isNot(contains('la tour')), reason: texte);
      expect(sortie, isNot(contains('le petit')), reason: texte);
      expect(sortie, isNot(contains('du pont')), reason: texte);
    }
  });

  test('tout en capitales : rien ne change', () async {
    expect(await pieceSuivante('Mme Petit est arrivée.', 'LE PETIT DORT.'),
        isNot(contains('PETIT')));
  });
}
