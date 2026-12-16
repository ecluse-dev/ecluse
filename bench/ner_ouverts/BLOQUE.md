# P2-625 : bloqué, les modèles ne sont pas téléchargeables depuis la session cloud

Date : 16 décembre 2026 (agent A, session planifiée).

## Constat

La mesure exige de télécharger deux modèles depuis Hugging Face (GLiNER2-PII
et OpenAI Privacy Filter), révisions épinglées et empreinte SHA-256 vérifiée
(décision 136). Depuis l'environnement cloud :

- `huggingface.co` répond HTTP 403 du proxy sortant (« ce réglage réseau
  n'autorise pas cet hôte ») ;
- `pypi.org` répond 200 : les dépendances pip seraient installables, mais pas
  les poids des modèles.

Sans les poids, aucun des deux détecteurs ne peut tourner. Aucun chiffre n'est
donc publié : je ne les estime pas et je n'en reprends aucun d'une source
tierce.

## Ce qui n'a pas été fait

Aucun contournement (miroir, cache, autre hôte) : CLAUDE.md demande de
s'arrêter plutôt que de contourner, et la décision 136 n'autorise que le
téléchargement épinglé et vérifié.

## Pour débloquer (décision du mainteneur)

1. Autoriser `huggingface.co` (et son CDN de fichiers) dans les domaines
   autorisés de l'environnement cloud, ou
2. fournir les deux jeux de poids dans l'environnement avec leur SHA-256, ou
3. exécuter la mesure sur le poste du mainteneur.

La fiche reste « à faire » dans `agent/QUEUE.md` (le titre de cette PR contient
P2-625, ce qui empêche une reprise en double).
