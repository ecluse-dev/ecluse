# Changelog — ecluse_lexique

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- `FormesVerbales.charger` refuse par un motif fixe, sans chemin ni contenu,
  et refuse un gzip tronqué (auparavant accepté, lexique partiel) (#1160).

**Ajouts.**

- Formes verbales dérivées de Morphalou 3.1, sous LGPL-LR (#483).
- `FormesVerbales.charger` (fichier remplaçable) et
  `FormesVerbales.depuisTexte` ; un lexique vide est refusé (#488).
