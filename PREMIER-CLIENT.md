# Écluse : ce qu'il faut savoir avant un premier usage

Synthèse de deux pages pour un décideur, un DPO ou un référent numérique. Elle ne promet rien que
`LIMITES.md` ne dise déjà : chaque affirmation renvoie à sa section (« L. » = `LIMITES.md`) ou à une ligne de
`bench/ETAT.md` (« E. »). **Écluse réduit le risque, il ne l'annule pas** (L., première ligne).
Tous les chiffres viennent de corpus **synthétiques** : aucun ne vaut fréquence réelle (E., en-tête).

## 1. Ce que fait Écluse

Écluse s'interpose entre un texte et un modèle de langage tiers : il détecte localement ce qui identifie une
personne, remplace chaque valeur par un jeton (`[NOM_1]`, `[NIR_1]`), envoie le texte masqué, puis restaure la
réponse. La table de correspondance reste dans l'application, en mémoire (L. § 5.3) ; la présentation générale est dans `README.md`.

## 2. Où la protection est la plus solide, où elle l'est moins

| Sujet | Ce que dit la mesure ou la limite | Source |
|---|---|---|
| NIR, RPPS, IBAN français, FINESS | Validés par leur clé de contrôle : un `[NIR_1]` masqué est une quasi-certitude. Sur le corpus synthétique d'origine : précision, rappel et F1 à 100 %, 0 faux positif (moteur seul, pas le texte reçu par le LLM). | L. § 1 et « L'essentiel », point 1 ; E. « Identifiants structurels » |
| Noms et adresses | Des heuristiques, pas des preuves : un nom de famille seul, sans civilité, peut rester en clair à sa première mention. | L. « Résumé » (Ce qu'Écluse ne détecte pas) ; L. § 5.2.2 |
| Établissements écrits sans sigle, communes homonymes de mots courants | En clair ou masqués à tort, selon le cas ; mesurés. | L. « Résumé » (fusions des 9 et 10 décembre) |
| Dates d'événement (admission, rendez-vous) | En clair, par choix. Dans une petite structure, elles peuvent aider à ré-identifier. | L. « Résumé » ; L. § 5.2.12 |
| Date de naissance sans mot de naissance (« Mme X, D, 68 ans ») | Option **désactivée par défaut**, qui demande une date de référence fournie par l'application. | L. « Date de référence et règle « date + âge » » |
| Pathologies | Seules les maladies rares d'un catalogue fourni sont masquées ; les pathologies fréquentes restent en clair. | L. « L'essentiel », point 7 ; L. § 3 |
| Textes en minuscules ou en capitales | Fiabilité moindre. | L. § 5.2.4 |
| Sur-masquage | En cas de doute, Écluse masque : c'est un choix assumé. | L. § 5.1 |

Les chiffres de fuite des noms et des adresses, corpus par corpus, sont dans E. « Entités floues » et les sections
qui la suivent ; chaque section est datée, lisez la plus récente.

## 3. Ce qu'Écluse ne lit pas

- Images, scans, PDF-image, manuscrit : **refusés avec un motif**, jamais lus à moitié (L. § 4).
- En-têtes, pieds de page, notes et commentaires de `.docx` et `.odt` : non lus, signalés par `ignored_parts`
  (L. § 4).
- Un PDF abîmé peut perdre une page sans avertissement (L. « PDF abîmés », P2-28).
- Dictée vocale : absente (L. § 6).

## 4. Ce qui reste de votre côté

- **L'aperçu.** Refuser une détection dans l'aperçu envoie la valeur en clair (L. § 6).
- **La table de correspondance** est en mémoire, non chiffrée, non conservée (L. § 5.3).
- **Un secret déjà envoyé ailleurs** n'est pas rendu inoffensif : il faut le révoquer (L. § 2).
- **Le journal d'audit** est en option, n'est pas une signature, et une troncature en fin de journal n'est pas
  détectée (L. § 8).
- **Le rapport de ré-identification** est un rapport, pas une garantie : « aucun quasi-identifiant détecté » n'est
  pas « risque faible » (L. § 7).

## 5. Comment commencer prudemment

1. Passer d'abord des textes **fictifs** de votre domaine, relire le texte masqué et la liste des avertissements
   (L. § 5.1 pour ce qui est masqué en trop).
2. Garder l'aperçu et la validation humaine tant que vous n'avez pas mesuré, sur vos propres formats, ce qui reste
   en clair.
3. Ne jamais traiter comme sûr un document dont un format est refusé : le refus est le comportement voulu (L. § 4).
4. Décider, avant l'usage, des options désactivées par défaut (date de référence, catalogue de maladies rares).

Le détail fait foi : `LIMITES.md`. En cas d'écart entre cette page et lui, c'est lui qui a raison.
