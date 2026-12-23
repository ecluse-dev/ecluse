# Changelog — ecluse_redact

## Non publié

- `NameDetector.estTitreProfessionnel` : dit si un mot est un titre
  professionnel de la liste de la détection (« Dr », « Pr », « Me »…), comme
  `estCiviliteDeGenre` pour les civilités. Le sas Claude Code s'en sert pour ne
  jamais retenir un titre comme patronyme. « Mgr » et « Abbé », déjà reconnus
  par la détection, manquaient à cette liste : ajoutés.
- `NameDetector.estMotDeFichier` : dit si un mot est un mot de document ou un
  mot courant d'un nom de fichier (« Bilan_Pierre_Dupont.pdf »). Ajout d'API
  seul, pour le sas Claude Code.

**Changement de comportement par défaut (P2-615, décisions 132 et 133).**

- `prenomsInsee` est **actif par défaut** dans `Ecluse.redact`, `Ecluse.detect`
  et `Apercu.propose` : un prénom du fichier de l'INSEE absent de la liste
  écrite à la main, d'effectif au moins égal à 20, suivi d'un patronyme
  (« Souleymane Aubry »), est masqué. La table est compilée dans
  `ecluse_reference` (`FirstNameFrequencies.integre()`), sans asset ni accès
  disque ni application.
- **Désactiver** : `prenomsInsee: PrenomsInsee.desactive` (sortie d'avant).
  Effectifs ou seuil propres : `PrenomsInsee(effectifs, seuil: …)`, ou
  `PrenomsInsee.integre(seuil: …)` (seuil au moins 20).
- Des `detectors` fournis par l'appelant ne sont jamais complétés : sans
  `prenomsInsee` explicite, rien n'est ajouté.
- Le journal d'audit décrit désormais 19 détecteurs actifs (le détecteur des
  prénoms s'ajoute) ; la description retombe sur leur nombre, au-delà de 200
  caractères.

## 0.2.0

**Rupture d'API (P2-193, décisions du 15 novembre dans `DECISIONS.md`).**

- `RedactResult.mapping` n'est plus un `Map<String, String>` mais une
  `TableDeCorrespondance` : `toString()` ne donne que le nombre de jetons
  (jamais un jeton ni une valeur), pas de sérialisation implicite
  (`jsonEncode` refuse), pas d'`==`, `vider()` efface le contenu. Opérations :
  `length`, `isEmpty`, `isNotEmpty`, `jetons`, `[]`, `contient`, `entrees`
  (couples `(jeton, valeur)`), `vider()`.
- `Ecluse.restore` et `Ecluse.restoreAvecRapport` exigent une
  `TableDeCorrespondance`. Une table construite à la main passe par
  `TableDeCorrespondance.depuis(Map)` (recopie la carte).
- Migration : `result.mapping.keys` → `.jetons` ; `.length` inchangé ;
  `.values` et `.entries` → `.entrees` (`e.$1` jeton, `e.$2` valeur) ;
  comparer deux tables → comparer leurs `entrees`.
- La table n'est pas chiffrée : rien n'est conservé hors de la mémoire du
  processus (`LIMITES.md`).

## 0.1.0

Première version interne.
