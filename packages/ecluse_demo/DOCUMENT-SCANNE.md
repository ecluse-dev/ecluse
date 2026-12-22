# Document scanné ou photographié : ce qu'Écluse fait et ne fait pas

Page pour un référent RGPD qui n'est pas développeur (P2-859, décision 238).
Elle complète le [guide du DPO](GUIDE-DPO.md). En cas d'écart,
[`LIMITES.md`](../../LIMITES.md) fait foi, sauf là où cette page dit qu'il n'est
pas à jour.

**En une phrase : Écluse ne lit pas les images.** Ce qui est écrit dans une photo
ou un scan n'est ni détecté ni masqué. Un texte **déjà sorti d'un logiciel de
reconnaissance de caractères** (OCR) est lu comme un autre texte, avec des fuites
connues. Écluse réduit le risque, il ne l'annule pas.

Les chiffres viennent de textes et de fichiers **synthétiques**, mesurés le
22 décembre 2026 sur `main` (`380ede3`). Aucun vrai scan, aucune vraie sortie
d'OCR n'a été examiné.

## 1. Déposer une image ou un scan

| Ce qui est déposé | Ce qu'Écluse fait (chemin : lecture du fichier, `ingestFile`) |
|---|---|
| Photo ou image (`.png`, `.jpg`, `.tif`, `.heic`, `.webp`, `.bmp`) | refusée, avec un motif |
| Image renommée en `.txt` (les six types ci-dessus) | refusée |
| PDF fait seulement d'images (scan) | refusé (`sans_texte`) |
| PDF dont certaines pages sont des images | refusé en entier (`partiellement_numerise`) |
| PDF scanné avec une couche de texte **invisible** ajoutée par un OCR | refusé (`numerise_couche_ocr`) : ce texte n'est pas lu |

Source : `LIMITES.md`
[§ 4](../../LIMITES.md#4-fichiers-pris-en-charge-ecluse_ingest) et essais sur des
fichiers fabriqués.

## 2. Les cas où le fichier est accepté alors qu'il contient une image

Le refus ne couvre pas tout. **Relire le fichier d'origine dans ces cas.**

| Fichier | Ce qui est lu | La page prévient-elle ? |
|---|---|---|
| PDF avec une page de texte qui porte aussi une image (tampon, signature, document collé) | le texte, pas l'image | oui : « des images dont le texte n'est pas lu » |
| PDF scanné portant une ligne de texte **visible** d'au moins 20 lettres ou chiffres (en-tête ajouté par un photocopieur, par exemple) | cette ligne seulement | oui, la même phrase |
| PDF dont le texte visible, produit par un OCR, est placé sur ou sous l'image | le texte de l'OCR, avec les fuites de la section 4 | oui, la même phrase |
| PDF dont l'image est rangée dans un « formulaire » interne au fichier | le texte, pas l'image | **non** (`LIMITES.md` § 4) |
| PDF avec du texte et un tracé à main levée (encre numérique) | le texte, pas le tracé | **non** (non écrit dans `LIMITES.md`) |
| Word (`.docx`) ou LibreOffice (`.odt`) avec du texte et une image | le texte, pas l'image | **non** (non écrit dans `LIMITES.md`) |
| Tableur (`.xlsx`, `.ods`) avec une image | les cellules, pas l'image | oui : « des parties de ce fichier ne sont pas lues ni masquées » |
| Word ou LibreOffice fait d'une image seule | rien | oui : « aucun texte lu », sans dire qu'il y a une image |

Word, LibreOffice et les tableurs ne sont lus que si l'installateur les active ;
**la démo les active**. Dans les cas de ce tableau, l'image elle-même n'est pas
envoyée au modèle : seul le texte extrait l'est.

## 3. Une image écrite dans un fichier texte est envoyée au modèle

Certains fichiers `.html`, `.md`, `.json` ou `.txt` contiennent une image ou un
PDF **recopié sous forme de lettres et de chiffres** (« base64 », par exemple
`data:image/png;base64,…` dans une page web ou un courriel enregistré). Écluse lit
ces caractères comme du texte : **ils partent au modèle, qui peut reconstituer
l'image**, sans avertissement à la lecture du fichier.

- Chemin mesuré : lecture du fichier (`ingestFile`) puis masquage
  (`Ecluse.redact`). Sur 200 pages `.html` avec une fausse image tirée au sort
  (graine 42), la suite de caractères est restée entière dans 199. Un essai
  chacun en `.md`, `.json` et `.txt` : entière aussi.
- `LIMITES.md` n'en parle pas à ce jour.
- **Avant d'envoyer**, ouvrir le fichier : une très longue suite de lettres et de
  chiffres sans espace est à retirer à la main.

## 4. Un texte déjà passé par un OCR

Un texte collé, ou un PDF à texte visible, est masqué comme n'importe quel texte.
Écluse ne sait pas qu'il vient d'un OCR et ne corrige pas ses erreurs.

Chemin de tous les chiffres ci-dessous : `Ecluse.redact`, sans option, c'est-à-dire
ce que reçoit le modèle. Graine 42.

### Ce qui est masqué : « O » lu pour 0, « l » ou « I » lus pour 1

| Essai | En clair |
|---|---|
| NIR, RPPS, IBAN, FINESS et SIREN à clé juste, avec ou sans libellé (1 200 numéros du corpus `generate_corpus_ocr.py`) | 0 sur 1 200 |
| « Téléphone : … » et « Joindre la famille au … » (500 chacun) | 0 sur 500 |
| « Date de naissance : … » et « Patient né le … » (500 chacun) | 0 sur 500 |

Ces chiffres valent pour ces formes d'écriture, pas pour toutes. `LIMITES.md` § 2
donne encore, à certains endroits, les taux d'**avant** cette correction (numéros
sans libellé presque tous en clair) : ces passages ne sont pas à jour.

### Ce qui reste en clair

Phrases où au moins un groupe de chiffres du numéro ou de la date reste lisible,
sur 500. Les mêmes numéros écrits sans erreur derrière « Port. », « Personne de
confiance » ou à la ligne sous « Téléphone » : 0 sur 500.

| Cas | En clair |
|---|---|
| Téléphone avec « O » ou « l », sans mot qui l'annonce | 477 sur 500 |
| Le même derrière « Port. » ou « Personne de confiance », ou à la ligne sous « Téléphone » | 477 sur 500 |
| SIRET avec « O » ou « l », même derrière « SIRET : » | 497 sur 500 |
| Autre confusion (« S » pour 5, « B » pour 8) : téléphone derrière « Téléphone : » | 498 sur 500 |
| La même : FINESS derrière « FINESS : » | 500 sur 500 |
| La même : date derrière « Patient né le » | 329 sur 500 |
| **Libellé** mal lu (« Date de nais5ance »), date pourtant bien lue | 500 sur 500 |

Voir aussi `LIMITES.md`, [résumé](../../LIMITES.md#résumé--ce-quécluse-ne-fait-pas)
et [§ 2](../../LIMITES.md#2-identifiants-non-couverts).

### Masqué en trop

Des références ou des nombres ordinaires qui contiennent « O », « l » ou « I »
peuvent être masqués : 21 documents sur 450 du témoin difficile de
`generate_corpus_ocr.py` (suites construites pour provoquer l'erreur, ce n'est pas
une fréquence attendue). Voir `LIMITES.md`
[§ 5.4](../../LIMITES.md#54-portée-du-rattrapage-des-mentions-partielles).

### Non mesuré

Noms et adresses abîmés par un OCR, mots coupés ou collés, chiffre oublié,
colonnes d'un tableau mélangées, écriture manuscrite reconnue par un logiciel. **Ne
pas supposer que ces cas sont couverts.**

## 5. Que faire avec un document scanné

1. Ne pas compter sur Écluse pour l'image elle-même.
2. Si le texte est extrait par un OCR **sur le poste**, le relire avant de le
   coller : noms, numéros, dates.
3. Relire ensuite le texte masqué avant l'envoi, avec le document d'origine sous
   les yeux.
4. Un OCR en ligne envoie le document entier à un tiers, avant qu'Écluse
   intervienne.
