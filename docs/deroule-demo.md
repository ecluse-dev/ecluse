# Déroulé de démonstration de dix minutes (P2-1444)

Cinq moments et un refus, sur un seul courrier inventé, collé dans la page.

Ce document est le parcours court « texte collé ». Les fichiers déposés (tableur,
Word, PDF) et les questions probables sont dans
[SCENARIO-10-MIN.md](../packages/ecluse_demo/SCENARIO-10-MIN.md) ; la liste de
vérification est dans [DEROULE.md](../packages/ecluse_demo/DEROULE.md).

**Joué le 27 décembre 2026** sur `main` `0b5390f5`, mode répétition, Chromium
piloté par script, 1280 points de large. **Non fait** : chronométrage à voix
haute (les durées sont des estimations), vrai modèle, autre navigateur,
téléphone.

## Avant (5 minutes avant)

Depuis `packages/ecluse_demo` :

```bash
ECLUSE_DEMO_REPETITION=1 dart run bin/serve.dart
```

Ouvrir `http://127.0.0.1:8080` (l'adresse s'affiche au lancement) dans une
fenêtre de navigation privée. La page doit montrer :

- « Référence chargée : prénoms INSEE, maladies rares, risque. » ; sinon, **ne
  pas montrer** ;
- le bandeau « MODE RÉPÉTITION — réponse simulée localement, ce n'est pas une
  IA » ;
- la case « Vérifier avant d'envoyer » décochée, ainsi que les trois autres.

Préparer sur le bureau le courrier ci-dessous et une image inventée
`photo.png`.

## Moment 1 — coller un courrier (1 minute)

**Dire** : « Voici un courrier de suivi, entièrement inventé. Écluse réduit le
risque, il ne l'annule pas : c'est écrit en haut de la page. »

**Faire** : coller dans « Texte à traiter » :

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

Remplacer la « Consigne pour l'IA » par :

```
Résume ce courrier pour Madame Quorvaux et prépare la réponse.
```

Cocher « Vérifier avant d'envoyer » : le bouton devient « Vérifier, puis
envoyer ».

## Moment 2 — voir l'aperçu (2 minutes)

**Faire** : « Vérifier, puis envoyer ». Rien n'est encore envoyé.

**Ce qui s'affiche** :

- « 8 éléments protégés : 4 noms, 1 adresse, 1 NIR, 1 téléphone, 1 email » ;
- « Risque de ré-identification : aucun indice repéré (ce n'est pas une
  garantie). » ;
- le courrier et la consigne, passages surlignés ;
- une case par passage ; celle du NIR est grisée, « clé de contrôle valide :
  toujours masqué » ;
- « consigne : nom « Madame Quorvaux » (toujours masqué) ».

**Dire** : « Ce qui est surligné ne partira pas tel quel. Un numéro de sécurité
sociale à clé juste ne se décoche pas. Lisons ce qui n'est **pas** surligné. »

## Moment 3 — corriger (1 minute 30)

**Montrer** la ligne « Votre voisine Tassvaux garde un double des clés. » :
« Tassvaux » n'est pas surligné.

**Dire** : « Voilà un raté. Un nom sans civilité ni prénom a échappé à Écluse.
C'est pour cela qu'on relit. »

**Faire** : dans « Mot à masquer (au clavier) », taper `Tassvaux`, puis
« Masquer ce mot ».

**Ce qui s'affiche** : « ajout manuel : nom « Tassvaux » » avec un bouton
« Retirer » ; le compte passe à « 9 éléments protégés : 5 noms… ».

**Ne pas faire** : décocher une case. Cela envoie le passage en clair ; si on
le demande, le dire ainsi.

## Moment 4 — envoyer (1 minute)

**Faire** : « Envoyer à l'IA avec ces choix ».

**Ce qui s'affiche** dans « Ce qui part vers l'IA » (les numéros changent à
chaque essai) :

```
[NOM_n]
[ADRESSE_n]
…
Suite à votre appel, le Dr [NOM_n] passera chez vous mardi.
Votre numéro de sécurité sociale [NIR_n] figure au dossier.
Vous pouvez joindre le service au [TELEPHONE_n] ou à [EMAIL_n].
Votre voisine [NOM_n] garde un double des clés.
```

Au-dessus : « 8 éléments protégés : 4 noms… ». **Ce n'est pas une perte** :
l'aperçu comptait aussi le nom de la consigne (9), ce compteur-ci ne compte que
le courrier (8).

**Dire** : « L'IA reçoit ce texte-là. Ce qu'Écluse n'a pas reconnu, et que
personne n'a ajouté, partirait tel quel. Le titre « Dr » reste lisible. »

## Moment 5 — lire la réponse restaurée (1 minute 30)

**Ce qui s'affiche** :

- « Réponse simulée (ce n'est pas une IA) » : des lignes « Le document
  mentionne [NOM_n]. » ;
- « Résultat final restauré » : les mêmes lignes avec les valeurs, dont « Le
  document mentionne Tassvaux. ».

**Dire** : « Les vraies valeurs reviennent ici, sur cette machine. La réponse
est simulée : je ne la commente pas, et la restauration n'a pas été mesurée
avec un vrai modèle. »

## Le refus, et ce qu'il dit (1 minute)

**Faire** : « Parcourir… », choisir `photo.png`.

**Ce qui s'affiche**, sous la zone de dépôt et près du bouton :

> Format « .png » non traité (formats gérés : .txt, .md, .csv, .tsv, .json,
> .html, .htm, .xml, .docx, .odt, .pdf à texte natif, .xlsx, .ods, .pptx,
> .odp). Écluse ne traite ni l'image, ni le scan, ni le manuscrit pour le
> moment.

Près du bouton, la page ajoute : « Le texte affiché est celui d'avant : il ne
vient pas de ce fichier. »

**Dire** : « Une photo de document est refusée, pas lue à moitié. Je ne vous
promets pas l'image. »

**Si on veut un refus sur un texte** : décocher « Vérifier avant d'envoyer »,
remplacer le texte par ces trois lignes, puis « Envoyer à l'IA » :

```
Nom;Prénom
Quorvaux;Ouandrine;x;y;z
"Tassvaux
```

La page répond « Envoi refusé : un tableau de noms n'a pas pu être lu sans
ambiguïté, rien n'a été envoyé. », puis explique quoi corriger.

## Conclure (1 minute)

**Dire** : « Vous avez vu un raté et sa correction. À vous de me dire sur quels
documents, inventés ou non identifiants, vous voulez qu'on mesure. »

## Ce qu'il ne faut pas montrer ni dire

- **Aucun vrai document**, même proposé par la personne en face, même « juste
  pour voir » ; aucune photo réelle pour le refus.
- **Aucun nom de prospect**, d'établissement ou de personne rencontrée.
- Ni « anonyme » ni « conforme RGPD » : Écluse **pseudonymise** et réduit le
  risque ([LIMITES.md](../LIMITES.md), « Résumé »).
- Ne pas dire « tout est masqué » : un nom est une estimation ; des noms, des
  communes, des professions et des pathologies fréquentes restent en clair
  ([LIMITES.md](../LIMITES.md), « L'essentiel en dix lignes » et § 3).
- Ne pas promettre que « Tassvaux » sera toujours manqué, ni toujours trouvé :
  le résultat vaut pour ce texte.
- Ne citer aucun taux du bas de page comme une performance sur des documents
  réels : les textes mesurés sont synthétiques.
- Ne pas commenter la réponse simulée comme une réponse d'IA.
- Ne pas ouvrir d'onglet ni de terminal qui montre une clé ou un fichier
  `.env`.
