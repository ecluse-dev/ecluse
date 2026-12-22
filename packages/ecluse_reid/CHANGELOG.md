# Changelog — ecluse_reid

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- Les canaux de texte donnent la tranche de risque, plus l'effectif exact (#380).
- `ReidTrace.toAuditMap` ne contient plus la valeur des quasi-identifiants (#375).
- `toString` et messages d'erreur ne recopient plus de valeur tirée du texte
  (#373) ; un âge illisible est refusé par un motif fixe (#1141).
- L'échelle du lieu passe par la région quand elle est calculable et plus
  peuplée que le département (#802).

**Ajouts.**

- Échelle de dates de naissance, dérivation d'âge et palier 85+ (#108).
- Généralisation d'une pathologie, sur demande (#308).
- Fonctions du médico-social et mesure de protection signalées, sans être
  chiffrées (#829, #840).
- Repérage des maladies rares plus rapide, mêmes détections (#1209).
