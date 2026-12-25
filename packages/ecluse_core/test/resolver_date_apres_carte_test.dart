import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// P2-1147 : un téléphone ou un RPPS qui commence dans une carte bancaire et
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
    double confiance = CarteBancaireDetector.confiance}) {
  final texte = '$_carte$suite';
  final entites = [
    _e(EntityType.carteBancaire, texte, 0, _carte.length, confiance),
    _e(type, texte, 15, texte.length, 0.8, DetectorTier.pattern),
  ];
  return [
    for (final e in resolveOverlaps(entites))
      if (e.type == type) e.value
  ];
}

void main() {
  const dates = [' 0', ' 04', ' 04 07', '.04.07.19', '-31-12-1985'];
  for (final type in [
    EntityType.telephone,
    EntityType.rpps,
    EntityType.finess
  ]) {
    test('$type : le début d’une date reste lisible', () {
      for (final d in dates) {
        expect(_restes(d, type: type), isEmpty, reason: d);
      }
    });
  }

  test('ce qui n’a pas la forme d’une date reste masqué', () {
    for (final suite in [' 42', ' 0475', ' 12 34', '04', ' 04 13', ' 32']) {
      expect(_restes(suite), isNotEmpty, reason: suite);
    }
  });

  test('une carte à clé fausse ne change rien', () {
    expect(_restes(' 04', confiance: CarteBancaireDetector.confianceCleFausse),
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
