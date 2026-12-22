# ecluse_reid

Estimation du risque de ré-identification pour
[Écluse](https://github.com/ecluse-dev/ecluse) : repère des
quasi-identifiants (profession de santé, lieu, âge), estime le nombre F de
personnes qui partagent la combinaison, sur les données de `ecluse_reference`,
et peut suggérer une généralisation. **Il informe ; il ne masque rien.**

Paquet pas encore publié sur pub.dev (`publish_to: none`).

## Exemple

```dart
import 'dart:isolate';

import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';

Future<void> main() async {
  final lib = await Isolate.resolvePackageUri(
      Uri.parse('package:ecluse_reference/ecluse_reference.dart'));
  final ref = EcluseReference(
      fileAssets(assetsDir: lib!.resolve('../assets').toFilePath()));
  await ref.preload();

  for (final texte in [
    'Habite à Besançon, 58 ans.',
    'Compte rendu de la réunion de service.',
  ]) {
    final e = evaluateText(ref, texte);
    print(e.statut.name);
    final estimation = e.estimate;
    if (estimation != null) {
      print('tranche de risque : ${estimation.band.name}');
    }
    print(e.notes.first);
  }
}
```

Sortie :

```text
evalue
tranche de risque : faible
Estimation transparente, ordre de grandeur — calculée sur des données publiques françaises, sous hypothèse d'indépendance des critères. Aide à la décision, pas une garantie. Écluse réduit le risque, ne l'annule pas.
aucunQi
Estimation transparente, ordre de grandeur — calculée sur des données publiques françaises, sous hypothèse d'indépendance des critères. Aide à la décision, pas une garantie. Écluse réduit le risque, ne l'annule pas.
```

`aucunQi` **ne veut pas dire « risque faible »** : rien n'a été évalué. Et une
tranche « faible » ne porte que sur ce qui a été repéré : les professions sont
reconnues sur une liste courte, et une profession hors liste est ignorée.
« Orthophoniste à Besançon, 58 ans. » rend ainsi la même sortie que la première
phrase, comme si le métier n'était pas écrit.

## Limites

Rappel limité, hypothèse d'indépendance lieu × âge, plusieurs personnes dans un
même texte mal gérées. Voir
[LIMITES.md, § 7](https://github.com/ecluse-dev/ecluse/blob/main/LIMITES.md#7-estimation-de-ré-identification-ecluse_reid-ecluse_reference).
