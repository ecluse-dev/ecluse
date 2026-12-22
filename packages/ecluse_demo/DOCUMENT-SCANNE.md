# Document scanné ou photographié : ce qu'Écluse fait et ne fait pas

Page pour un référent RGPD (P2-859). Elle complète le [guide du DPO](GUIDE-DPO.md).
En cas d'écart, [`LIMITES.md`](../../LIMITES.md) fait foi, sauf là où cette page dit
qu'il n'est pas encore à jour. Exemples et chiffres sont **synthétiques** : aucun
n'a été mesuré sur de vrais documents ni sur la sortie d'un vrai logiciel d'OCR.

**En une phrase : Écluse ne lit pas les images. Elle lit un texte qu'un autre outil
en a tiré, et les erreurs de cet outil peuvent laisser des données en clair.**

## 1. L'image elle-même

| Ce que vous déposez | Ce qu'Écluse fait | Motif |
|---|---|---|
| Photo ou scan en image (`.jpg`, `.png`, `.heic`, `.tiff`) | **refusé** | `format_non_traite` (au journal : `unsupported_format`) |
| PDF fait d'images, sans texte | **refusé** en entier | `sans_texte` (au journal : `pdf_image`) |
| PDF avec des pages de texte et des pages image | **refusé** en entier | `partiellement_numerise` |
| PDF « cherchable » d'un scanner : image, et texte d'OCR invisible | **refusé** | `numerise_couche_ocr` |
| PDF avec du texte **et une image sur la même page** (tampon, signature) | **accepté** : le texte est lu, l'image ne l'est pas | avertissement `images_non_traitees` |
| Image insérée dans un Word (`.docx`) ou un LibreOffice (`.odt`), si ces formats sont activés (**la démo les active**) | **accepté** : le texte est lu, l'image ne l'est pas | avertissement `images_non_traitees` (depuis P2-866) |

Sources : [`LIMITES.md` § 4](../../LIMITES.md#4-fichiers-pris-en-charge-ecluse_ingest) ;
chemin : `ingestFile` (ingestion seule). Rejoué au commit `380ede33` pour les images et pour
les fichiers `scan_pur`, `mixte` et `texte_et_image` de `bench/pdf/` ; le « PDF
cherchable » est couvert par `pdf_guard_test.dart`, les images d'un `.docx` et d'un `.odt`
par `image_signalee_test.dart`.

Trois réserves :

- **Word et LibreOffice : un scan collé dans le document est signalé, pas lu.** Le
  document passe avec l'avertissement `images_non_traitees` ; un nom écrit dans
  l'image n'est ni lu ni masqué. Une image seulement **liée** (absente du fichier) placée
  dans un en-tête ou un pied de page n'est pas signalée. Aucun fichier enregistré par
  Word ou LibreOffice n'a été essayé sur ce point ;
- PDF avec une image sur une page de texte : **le document passe**, et un
  nom écrit dans l'image (tampon, en-tête scanné, capture collée) n'est ni lu ni
  masqué. L'image elle-même n'est pas envoyée au modèle : seul le texte extrait et
  masqué part. Une image placée dans un « XObject de formulaire » n'est même pas
  signalée (`LIMITES.md` § 4) ;
- les montages de scanner autres que le texte invisible n'ont pas été essayés.

## 2. Un texte déjà passé par un OCR

Si vous collez le texte produit par un OCR, ou le déposez en `.txt`, Écluse le lit
comme n'importe quel texte. **Elle ne sait pas qu'il vient d'un OCR.** Elle avertit
quand elle masque un numéro relu avec des lettres d'OCR, pas quand elle en laisse un.

Ce qu'un OCR abîme souvent : « O » pour 0, « l » ou « I » pour 1. Écluse en tient
compte dans une partie des cas seulement.

**Exemples** (chemin : `Ecluse.redact`, ce que reçoit le modèle ; commit `380ede33`) :

| Texte lu par l'OCR | Ce que reçoit le modèle |
|---|---|
| `Téléphone : O6 39 98 12 34` | `Téléphone : [TELEPHONE_1]` |
| `Port. O6 39 98 12 34` | **en clair** |
| `Personne de confiance : O6 39 98 12 34` | **en clair** |
| `SIRET 732 829 32O 00074` | `SIRET [FINESS_1] 00074` : **en partie en clair** |
| `12 rue des Lilas, 7OOOO Vesoul` | `[ADRESSE_1], 7OOOO Vesoul` : **code postal et commune en clair**, sans avertissement |
| `NIR : 1 8S 05 78 006 084 91` (« S » pour 5) | **en clair**, sans avertissement |
| `Mme Z0rglub est arrivée.` | `[NOM_1] est arrivée.` |
| `Mrne Zorglub est arrivée.` (« rn » pour « m ») | **en clair** |

Ce sont des exemples choisis pour montrer les deux cas, **pas des fréquences**.

**Mesures disponibles**

| Sujet | Résultat | Chemin et source |
|---|---|---|
| NIR, IBAN, RPPS, FINESS, SIREN avec « O », « l » ou « I », avec et sans libellé | 120 / 120 couverts pour chaque type et chaque présentation | `Ecluse.redact`, témoin synthétique rejoué par `bench/etat.sh` le 22 décembre 2026. `LIMITES.md` § 2 (P2-268) donne encore les chiffres d'avant pour les numéros sans libellé |
| Coût : suites de chiffres et de lettres sans aucun identifiant | 21 documents sur 450 avec au moins un masquage à tort | même rejeu ; `LIMITES.md` § 2 dit encore 3 sur 450 |
| Coût : séries de glycémies ou numéros de chambre avec une lettre d'OCR | en partie masqués comme numéro FINESS (18 à 41 % des textes construits pour cela) | `Ecluse.redact` ; [`LIMITES.md` § 5.4](../../LIMITES.md#coûts-acceptés-des-numéros-relus-comme-après-un-ocr-p2-826-p2-837), non rejoué ici |

Les noms, les adresses et les dates mal lus n'ont **pas de taux** dans cette page.
La liste des formes qui restent en clair n'est pas complète :
[`LIMITES.md`, « Ce qu'Écluse ne détecte pas »](../../LIMITES.md#ce-quécluse-ne-détecte-pas-limites-de-détection).

## 3. Ce que nous vous conseillons

1. **Relisez le texte issu de l'OCR avant de l'envoyer**, en particulier les noms, les
   téléphones, les codes postaux et les numéros.
2. Utilisez l'aperçu pour voir ce qui serait masqué, et cherchez ce qui manque.
3. Si l'avertissement `images_non_traitees` apparaît, ouvrez le document et regardez
   ce que contiennent les images. Pour un Word ou un LibreOffice, l'absence
   d'avertissement ne prouve pas qu'il n'y a pas d'image (image liée, ci-dessus).
4. Traitez ce que produit Écluse comme une donnée personnelle : c'est de la
   pseudonymisation, pas de l'anonymisation. **Écluse réduit le risque, il ne
   l'annule pas.**

Le choix de l'outil d'OCR, et l'endroit où il traite vos images, sont hors d'Écluse :
un OCR en ligne reçoit l'image **entière**, avant tout masquage.
