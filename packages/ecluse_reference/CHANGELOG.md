# Changelog — ecluse_reference

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- Les erreurs de lecture des données (`FormatException`) ne recopient plus le
  contenu du fichier : clé de l'asset et, quand il y en a un, numéro de ligne
  (#1106, #1142).
- `GeoHierarchy.generalize` refuse un code de commune inconnu par un
  `ArgumentError` au motif fixe, sans le code (#1108).

**Ajouts.**

- Prénoms de l'INSEE avec effectifs (seuil 20) (#346).
- `FirstNameFrequencies.integre()` : la même table compilée en Dart, sans
  lecture de fichier (#1015).
- Patronymes de l'INSEE (Licence Ouverte 2.0) (#482).
- `RareDiseaseCatalog` : nomenclature Orphanet des maladies rares (#278, #279).
- `populationOfRegion` : population d'une région, refusée quand elle est
  incomplète (#798).
