import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// P2-930 : une commune écrite exactement n'est pas calculée sur une autre.
void main() {
  late EcluseReference ref;
  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
  });

  List<String> communes(String texte) => [
        for (final q in evaluateText(ref, texte).qis)
          if (q.type == QiType.lieu) ref.geo.communeByCode(q.value)!.libelle,
      ];

  test('la graphie exacte, accents compris, l\'emporte', () {
    expect(communes('Elle habite à Lure.'), ['Lure']);
    expect(communes('Elle habite à Luré.'), ['Luré']);
    expect(communes('Elle habite à Lemé.'), ['Lemé']);
    expect(communes('Elle habite à LEMÉ.'), ['Lemé']);
  });

  test('en capitales sans accent, le cas prudent reste retenu', () {
    expect(communes('Elle habite à LURE.'), ['Luré']);
  });

  test('un nom à particules est lu en entier', () {
    for (final nom in [
      'Argences en Aubrac',
      'Vandœuvre-lès-Nancy',
      'Sarroux - Saint Julien',
      'Château-Chinon (Campagne)',
    ]) {
      expect(communes('Elle habite à $nom.'), [nom]);
    }
  });

  test('le span couvre tout le nom écrit', () {
    const texte = 'Elle habite à Argences en Aubrac.';
    final span = evaluateText(ref, texte).spans.single;
    expect(texte.substring(span.start, span.end), 'Argences en Aubrac');
  });

  test('deux lieux distincts restent deux', () {
    expect(communes('Entre Lure et Vesoul.'), ['Lure', 'Vesoul']);
  });
}
