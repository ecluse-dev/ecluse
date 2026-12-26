import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// P2-1161 : un téléphone ou un RPPS qui commence dans une carte bancaire et
// déborde sur la date voisine ne laisse plus de morceau masqué dans la date.
// Données synthétiques.

const _carte = '4422 4007 0724 5621';

DetectedEntity _e(EntityType t, String texte, int debut, int fin, double c,
        [DetectorTier? tier]) =>
    DetectedEntity(
      type: t,
      start: debut,
      end: fin,
      value: texte.substring(debut, fin),
      confidence: c,
      tier: tier,
    );

/// La carte, puis [suite] ; la lecture écartée commence dans le dernier groupe et va à la fin.
List<String> _restes(String suite,
    {EntityType type = EntityType.telephone,
    double confiance = CarteBancaireDetector.confiance,
    String apres = '',
    bool avecTexte = true}) {
  final texte = '$_carte$suite$apres';
  final entites = [
    _e(EntityType.carteBancaire, texte, 0, _carte.length, confiance),
    _e(type, texte, 15, _carte.length + suite.length, 0.8,
        DetectorTier.pattern),
  ];
  return [
    for (final e in resolveOverlaps(entites, texte: avecTexte ? texte : null))
      if (e.type == type) e.value
  ];
}

void main() {
  for (final type in [
    EntityType.telephone,
    EntityType.rpps,
    EntityType.finess
  ]) {
    test('$type : le début d’une date entière reste lisible', () {
      for (final (suite, apres) in [
        (' 0', '4 07 1984'),
        (' 04', ' 07 1984'),
        ('.04.07.19', '84'),
        ('-31-12-1985', ''),
        ('/04', '/07/1984'),
      ]) {
        expect(_restes(suite, apres: apres, type: type), isEmpty,
            reason: '$suite$apres');
      }
    });
  }

  test('un dépassement sans date entière derrière la carte reste masqué', () {
    for (final (suite, apres) in [
      (' 06', ' 75 96 09 39 12 ans'),
      (' 06 10 19', ' 21 39'),
      (' 12', ' 27'),
      (' 12', ' 345 678'),
      (' 04', ''),
      ('-04', '/29'),
      (' 04', ' 07 84'),
      (' 04', ' 07-1984'),
      (' 42', ''),
      (' 04 07 1984 12', ''),
    ]) {
      expect(_restes(suite, apres: apres), isNotEmpty, reason: '$suite$apres');
    }
  });

  test('sans le texte, rien ne change', () {
    expect(_restes(' 04', apres: ' 07 1984', avecTexte: false), isNotEmpty);
  });

  test('une carte à clé fausse ne change rien', () {
    expect(
        _restes(' 04',
            apres: ' 07 1984',
            confiance: CarteBancaireDetector.confianceCleFausse),
        isNotEmpty);
  });

  test('un numéro qui commence après la carte reste entier', () {
    const tel = '06 12 34 56 78';
    const texte = '$_carte $tel';
    final r = resolveOverlaps([
      _e(EntityType.carteBancaire, texte, 0, _carte.length,
          CarteBancaireDetector.confiance),
      _e(EntityType.telephone, texte, _carte.length + 1, texte.length, 0.8,
          DetectorTier.pattern),
    ]);
    expect(r.map((e) => e.value), [_carte, tel]);
  });
}
