import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-346 : départager un SIREN et un FINESS (même structure, même clé de
/// Luhn) par le libellé et le voisinage. Le nombre reste **toujours masqué** :
/// seul son type change. Valeurs synthétiques à clé calculée.
void main() {
  const detector = FinessDetector();
  const siren = '732829320';
  const finess = '570000125';

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  Future<DetectedEntity> unique(String text) async {
    final entites = await detect(text);
    expect(entites, hasLength(1), reason: 'un nombre, une entité');
    return entites.single;
  }

  group('mot du registre ou de l\'entreprise : un SIREN, masqué', () {
    for (final texte in [
      'Société immatriculée au RCS de Metz sous le numéro $siren.',
      'Extrait Kbis : immatriculation $siren.',
      'Entreprise enregistrée sous le numéro $siren.',
      'Inscrit au registre du commerce sous $siren.',
      'Société inscrite 732 829 320.',
    ]) {
      test(texte, () async {
        final e = await unique(texte);
        expect(e.type, EntityType.siren);
        expect(e.confidence, 0.9);
      });
    }
  });

  group('un FINESS sans mot reste un FINESS', () {
    for (final texte in [
      'Structure d\'accueil n° $finess.',
      'Établissement n° $finess, secteur médico-social.',
      finess,
    ]) {
      test(texte, () async {
        final e = await unique(texte);
        expect(e.type, EntityType.finess);
        expect(e.confidence, 0.5);
      });
    }
  });

  group('les deux nombres voisins : le mot le plus proche décide', () {
    Future<void> deux(String texte) async {
      final entites = await detect(texte);
      expect(entites, hasLength(2), reason: 'les deux nombres sont masqués');
      final types = {
        for (final e in entites) e.value: e.type,
      };
      expect(types[siren], EntityType.siren);
      expect(types[finess], EntityType.finess);
    }

    test('« SIREN s ; FINESS f »',
        () => deux('Rattachement : SIREN $siren ; FINESS $finess.'));
    test(
        '« FINESS f, rattaché à la société SIREN s »',
        () => deux(
            'Établissement FINESS $finess, rattaché à la société SIREN $siren.'));
    test('« la société s exploite la structure FINESS f »',
        () => deux('La société $siren exploite la structure FINESS $finess.'));
    test('« structure f, gérée par la société SIREN s »', () async {
      final entites =
          await detect('Structure $finess, gérée par la société SIREN $siren.');
      expect(entites, hasLength(2));
      final s = entites.firstWhere((e) => e.value == siren);
      expect(s.type, EntityType.siren);
    });
  });

  group('le FINESS nommé garde son type', () {
    test('« société » plus loin que « FINESS »', () async {
      final e = await unique(
          'Géré par la société Alpha, établissement FINESS $finess.');
      expect(e.type, EntityType.finess);
      expect(e.confidence, 0.9);
    });
    test('« FINESS » et « SIREN » à égale distance : le FINESS (avant)',
        () async {
      final e = await unique('FINESS $finess SIREN');
      expect(e.type, EntityType.finess);
    });
  });

  test('clé de Luhn fausse : rien, même après « RCS »', () async {
    expect(await detect('RCS de Metz 732829321'), isEmpty);
  });

  test('« entrepreneur » n\'est pas « entreprise »', () async {
    final e = await unique('Entrepreneur individuel, n° $finess.');
    expect(e.type, EntityType.finess);
  });
}
