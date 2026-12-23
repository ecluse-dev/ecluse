# ecluse_reference

Données de référence publiques françaises pour
[Écluse](https://github.com/ecluse-dev/ecluse) : communes et populations,
rareté des professions de santé, pyramide des âges, prénoms, maladies rares.
Le paquet fournit des données ; il ne masque rien et ne décide rien. Un nom de
commune peut désigner plusieurs communes : tous les candidats sont rendus.

Paquet pas encore publié sur pub.dev (`publish_to: none`).

## Exemple

L'accès aux fichiers est injecté (`AssetBytes`). `fileAssets` les lit sur le
disque (ligne de commande, serveur, tests).

```dart
import 'dart:isolate';

import 'package:ecluse_reference/ecluse_reference.dart';

Future<void> main() async {
  // Les données voyagent avec le paquet : on retrouve son dossier `assets/`.
  final lib = await Isolate.resolvePackageUri(
      Uri.parse('package:ecluse_reference/ecluse_reference.dart'));
  final assets = lib!.resolve('../assets').toFilePath();

  final ref = EcluseReference(fileAssets(assetsDir: assets));
  await ref.preload();

  for (final commune in ref.geo.communesByName('Besançon')) {
    print('${commune.code} ${commune.libelle} : ${commune.pmun} habitants');
    print('département : ${ref.geo.generalize(commune.code, 1)}');
    print('région : ${ref.geo.generalize(commune.code, 2)}');
  }
}
```

Sortie :

```text
25056 Besançon : 118489 habitants
département : 25
région : Bourgogne-Franche-Comté
```

## Sources des données

- Insee : Code officiel géographique au 1er janvier 2026, populations légales
  2023, population au 1er janvier par sexe et âge, fichier des prénoms, fichier
  des noms (naissances de 1891 à 2000, paru le 22/05/2018).
- DREES : La démographie des professionnels de santé depuis 2012 (RPPS).
- Orphanet : pack de nomenclature Orphanet en français, version 2026.

Les conditions de réutilisation de chaque jeu sont dans
[NOTICE](NOTICE), livré avec le paquet ; le détail des fichiers est dans
[DATA_SOURCES.md](https://github.com/ecluse-dev/ecluse/blob/main/DATA_SOURCES.md).

## Limites

Les données ont une date : elles ne suivent pas les changements de communes ou
d'effectifs. Paris, Lyon, Marseille et Mayotte n'ont pas de population
complète : le total de leur département est refusé plutôt que rendu faux. Voir
[LIMITES.md, § 7](https://github.com/ecluse-dev/ecluse/blob/main/LIMITES.md#7-estimation-de-ré-identification-ecluse_reid-ecluse_reference).
