# Scénario de démonstration de 10 minutes (P2-1690)

Ce déroulé attend encore un changement de la page : les mots de tous les jours et les sections repliées (P2-1621).

Pour un rendez-vous avec une référente RGPD ou un décideur, devant un écran. Déroulé repris de la spec P2-1656 et
rejoué le 29 décembre 2026 sur `main` (`34f4b80f`), dans Chromium piloté par script à 1280 × 800, en réponse simulée,
avec des textes inventés. **Non rejoué** : à voix haute (les durées sont des estimations), avec une vraie IA, sur
téléphone, dans un autre navigateur, ni le contenu du dossier de preuve.

## Avant le rendez-vous

- Lancer la démo en réponse simulée (commande ci-dessous). Ouvrir une fenêtre neuve : rien d'un essai précédent ne
  doit rester.
- Vérifier la pastille « Réponse simulée » en haut de la page.
- Avoir sur le bureau : le tableur d'exemple `classeur_exemple.xlsx` fourni avec la démo, et une image inventée,
  `photo.png`.
- Avoir le courrier, la demande et le cas d'un risque prêts à coller.

<details>
<summary>Pour les développeurs : lancer la démo</summary>

Depuis `packages/ecluse_demo` : `ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart`, puis ouvrir
`http://127.0.0.1:8080`. Le tableur d'exemple est dans `exemples/`.

</details>

**Courrier** (inventé) :

```
Madame Ouandrine Quorvaux
12 rue Pasteur
39100 Dole

Objet : suivi à domicile

Madame,

Suite à votre appel, le Dr Bastien Zelgof passera chez vous mardi.
Votre numéro de sécurité sociale 2 38 03 39 198 123 88 figure au dossier.
Vous pouvez joindre le service au 06 39 98 41 27 ou à secretariat@example.org.
Votre voisine Tassvaux garde un double des clés.

Aurélie Brunet, infirmière coordinatrice
```

**Demande** :

```
Résume ce courrier pour Madame Quorvaux et prépare la réponse.
```

**Cas d'un risque** (inventé) :

```
Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une maladie de Parkinson et un diabète. Son médecin traitant est le Dr Paul Giraud.
```

## Le déroulé (10 minutes)

En cas de retard, sauter dans cet ordre : le choix de l'IA (étape 7), le dossier de preuve (9), le tableur (6).

### 1. L'ouverture — 1 min

- **À l'écran** : « L'IA lit votre texte. Pas vos noms. », les trois colonnes « Chez vous », « Dans le sas »,
  « Vers l'IA », le champ « Votre demande à l'IA », le bouton « Ouvrir la porte », et la phrase des limites juste en
  dessous.
- **On montre** : les trois colonnes de gauche à droite, puis la phrase des limites.
- **On dit** : « À gauche, ce que vous écrivez. Au milieu, ce qui reste sur ce poste. À droite, ce que l'IA reçoit.
  Écluse réduit le risque, il ne l'annule pas. »

### 2. Coller et demander à vérifier — 1 min

- **Geste** : descendre jusqu'à « Réglages », cocher « Vérifier avant d'envoyer », remonter. Le bouton devient
  « Vérifier, puis envoyer ». Coller le courrier et la demande.
- **On dit** : « Un courrier de suivi, entièrement inventé. »

### 3. Ce qui va partir — 1 min 30

- **Geste** : « Vérifier, puis envoyer ».
- **À l'écran** : « Vérifier avant d'envoyer » s'ouvre, avec « Touchez un mot pour le masquer. Un nom masqué reste
  masqué. ». La page compte 7 éléments protégés dans le courrier (3 noms, 1 adresse, 1 numéro de sécurité sociale,
  1 téléphone, 1 adresse électronique), et à part 1 nom dans la demande. Les colonnes « Dans le sas » et « Vers
  l'IA » restent vides à ce stade.
- **On montre** : les passages surlignés, puis « Tassvaux », qui ne l'est pas.
- **On dit** : « Rien n'est encore parti. Lisons ensemble ce qui n'est pas surligné. »

### 4. Corriger un raté — 1 min 30

- **Geste** : toucher « Tassvaux » dans le texte, puis « Masquer comme une personne ».
- **À l'écran** : le compte du courrier passe à 8 éléments, avec 4 noms.
- **On dit** : « Un nom sans « Madame » ni prénom peut passer. C'est pour cela qu'on relit. »

### 5. Envoyer, puis lire — 2 min

- **Geste** : « Envoyer à l'IA avec ces choix ».
- **À l'écran** : la page descend sur « Votre réponse, avec les vrais noms ». En remontant : « Dans le sas » liste
  chaque valeur et son étiquette (« Personne 1 »…), « Vers l'IA » montre le texte avec les étiquettes à la place.
- **On montre** : la réponse, puis les deux colonnes, puis « Voir ce que l'IA a écrit ».
- **On dit** : « L'IA n'a reçu que les étiquettes. Les noms reviennent ici, sur ce poste. La réponse est simulée : je
  ne la commente pas. »

### 6. Un tableur, puis une image — 1 min 30

- **Geste** : décocher « Vérifier avant d'envoyer », remettre une demande générale (« Fais une synthèse claire de ce
  texte. »), « Déposer un fichier » (le tableur), « Ouvrir la porte ». Puis déposer l'image.
- **À l'écran** : trois avertissements sous le dépôt et 10 éléments protégés. Pour l'image : « Ce fichier n'est pas
  parti. Rien n'a été envoyé à l'IA. », avec « Pourquoi » et « Ce que vous pouvez faire ».
- **On montre** : l'avertissement sur les feuilles masquées, puis le refus.
- **On dit** : « La page dit ce qu'elle n'a pas lu. Une photo de document est refusée, pas lue à moitié. »
- **On évite** : lire les trois avertissements en entier ; commenter les colonnes restées du tableur après le refus
  (elles datent du fichier d'avant). Fermer le refus avec « Fermer ».

### 7. Qui répond ? — 30 s

- **Geste** : descendre jusqu'à « Quelle IA répond ? », sous « Réglages ».
- **À l'écran** : « Quel que soit votre choix, les noms restent sur ce poste. », puis les IA que ce poste propose. En
  réponse simulée, une seule ligne : « Réponse simulée », « Pour essayer. Rien ne part sur Internet. ».
- **On dit** : « Vous choisissez l'IA, ou aucune pour essayer. »
- **On évite** : promettre que les noms restent toujours sur ce poste : un nom que la page n'a pas repéré part avec
  le texte, comme montré à l'étape 3.

### 8. Même sans nom — 45 s

- **Geste** : coller le cas d'un risque, « Ouvrir la porte », puis descendre jusqu'au risque.
- **À l'écran** : risque moyen, âge et lieu restés visibles, maladies signalées et non masquées.
- **On dit** : « Sans les noms, on peut parfois encore reconnaître quelqu'un. Écluse le signale ; il ne le corrige
  pas tout seul. »
- **On évite** : présenter le nombre de personnes comme une mesure exacte : c'est une estimation. Les trois
  avertissements du tableur restent affichés : le dire si on le remarque.

### 9. La trace, et la suite — 15 s

- **À l'écran** : « Dossier de preuve », en bas de page : une archive avec des comptes par type, sans les valeurs.
- **On dit** : « Une matière première pour votre analyse, pas une attestation. Sur quels documents, inventés,
  voulez-vous qu'on mesure ? »

## À éviter

- Un vrai document, une photo réelle, un nom de personne ou de structure connue.
- Un onglet ou un terminal qui montre une clé ou un fichier de réglages.
- **Un planning en PDF** : souvent refusé, et des matricules peuvent rester en clair.
- **Un planning Word ou Excel avec « Nom Prénom » dans une seule colonne** : le code du premier jour peut être masqué
  avec le nom.
- **Une liste de personnes connues prise d'un export à colonnes** : la correction qui ne garde que les colonnes de
  noms n'est pas dans la page (P2-1613), et le compte affiché sous la liste est obscur.
- La légende des couleurs et les sections de mesures : elles emploient encore des sigles (P2-1621).
- Dire « conforme », « anonyme » ou « tout est masqué ».

## Quand P2-1621 sera dans la page

Rejouer les étapes 2, 7 et 9, et chronométrer à voix haute.
