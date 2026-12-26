import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Compte les lectures complètes du texte : la façade interroge ce détecteur
/// une fois par lecture, sans dépendre de la durée.
final class _Compteur implements Detector {
  int lectures = 0;

  @override
  String get name => 'compteur';

  @override
  DetectorTier get tier => DetectorTier.values.first;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async {
    lectures++;
    return const [];
  }
}

/// P2-1168 : la règle P2-1119 (« libellé de rôle : nom ») relit sous le témoin
/// des colonnes de personnes. Les corpus de `bench/` ne la voient pas : ces
/// cas la voient. Noms inventés.
void main() {
  const formulaire = 'Nom : Allard\nTuteur : Quorvaux\nCuratrice : Zelmande';
  const tableau = 'Patient;Chambre\nBrelard;12';

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  Future<int> lectures(String texte) async {
    final compteur = _Compteur();
    await Ecluse.redact(texte,
        detectors: [...Ecluse.defaultDetectors, compteur]);
    return compteur.lectures;
  }

  test('seule, la règle masque les noms derrière un rôle', () async {
    final sortie = await masque(formulaire);
    expect(sortie, isNot(contains('Quorvaux')));
    expect(sortie, isNot(contains('Zelmande')));
  });

  test('avec une colonne de personnes : noms masqués, pas de lecture en plus',
      () async {
    final sortie = await masque('$formulaire\n\n$tableau');
    for (final nom in ['Quorvaux', 'Zelmande', 'Brelard']) {
      expect(sortie, isNot(contains(nom)));
    }
    expect(await lectures('$formulaire\n\n$tableau'), await lectures(tableau),
        reason: 'un témoin de plus doublait les lectures');
  });
}
