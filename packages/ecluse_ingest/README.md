# ecluse_ingest

Ingestion de fichiers pour [Écluse](https://github.com/ecluse-dev/ecluse) :
lit un fichier déposé et en extrait le texte brut, avec des offsets stables,
ou le refuse explicitement. Aucune détection ni pseudonymisation ici : le
texte extrait est destiné à être transmis tel quel à `Ecluse.redact`
(paquet `ecluse_redact`).

## Installation

```bash
dart pub add ecluse_ingest
```

## Formats

Par défaut ([`formatsParDefaut`]), seuls le texte et le PDF à texte natif sont
lus :

| Format | Extensions | Activé par défaut |
|---|---|---|
| Texte brut | `.txt`, `.md` | oui |
| Texte structuré (lu comme du texte brut) | `.csv`, `.tsv`, `.json`, `.html`, `.htm`, `.xml` | oui |
| PDF à texte natif | `.pdf` | oui |
| Word / LibreOffice Writer (archives) | `.docx`, `.odt` | non (`formatsBureautiques`) |
| Tableurs (archives) | `.xlsx`, `.ods` | non (`formatsTableurs`) |

Les formats bureautiques et les tableurs ne sont jamais lus sans demande
explicite. L'ensemble `formats` de `ingestFile` **remplace** le défaut (il ne
s'y ajoute pas). Un format connu mais non activé est refusé avant toute
lecture des octets.

```dart
import 'package:ecluse_ingest/ecluse_ingest.dart';

// Activer aussi Word et LibreOffice Writer :
final resultat = ingestFile(
  octets,
  filename: 'document.docx',
  formats: {...formatsParDefaut, ...formatsBureautiques},
);
```

## Usage

```dart
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';

void main() {
  final octets = File('notes.txt').readAsBytesSync();
  final resultat = ingestFile(octets, filename: 'notes.txt');

  switch (resultat) {
    case IngestedText(:final text, :final format, :final warnings):
      // text est prêt à être passé tel quel à Ecluse.redact.
      print('Format : ${format.name}, ${text.length} caractères.');
      if (warnings.isNotEmpty) {
        print('Avertissements : ${warnings.join(', ')}');
      }
    case IngestRefused(:final reason, :final code):
      // Refus explicite : aucun texte n'est produit.
      print('Fichier refusé ($code) : $reason');
  }
}
```

`ingestFile` renvoie toujours un [`IngestResult`](lib/src/ingest_result.dart) :
soit `IngestedText` (texte extrait, prêt à être transmis sans transformation),
soit `IngestRefused` (refus explicite, avec un message `reason` et un `code`
stable). Un fichier qui n'a pas pu être lu ne produit jamais un texte vide
silencieux.

## Motifs de refus

Le champ `code` de `IngestRefused` est un motif stable (lisible par une
machine). `motifRefusIngestion` regroupe ces codes en catégories fermées pour
le journal d'audit.

| Catégorie (`motifRefusIngestion`) | Codes | Sens |
|---|---|---|
| `unsupported_format` | `format_non_traite`, `format_non_active` | Format non géré, ou connu mais non activé par l'application |
| `pdf_image` | `sans_texte`, `partiellement_numerise`, `numerise_couche_ocr` | PDF sans texte fiable (image, scan, OCR) |
| `encrypted` | `chiffre` | Fichier protégé par mot de passe / chiffré |
| `too_large` | `plafond_taille`, `plafond_pages`, `archive_trop_dense` | Plafond de taille, de pages ou archive trop dense (protection zip bomb) |
| `unreadable` | `texte_illisible`, `xml_malforme`, `valeur_formule_absente` | Contenu illisible, XML malformé, ou formule de tableur sans valeur enregistrée |
| `other` | (autres codes, ou code absent) | Refus sans catégorie dédiée (ex. PDF malformé, filtre non pris en charge, dépassement de durée, structure incohérente) |

Le message `reason` est destiné à être affiché à l'utilisateur. Les refus de
contenu incohérent (signature absente, extension et contenu en désaccord,
encodage non reconnu, caractère NUL, trop de caractères de contrôle, archive
corrompue, doublon d'entrée, etc.) renvoient un `IngestRefused` explicite.

## Limites

- Aucun OCR : un PDF image, numérisé ou mixte est refusé en entier.
- Les en-têtes, pieds de page, notes et commentaires d'un `.docx`/`.odt` ne
  sont pas lus (signalés par l'avertissement `ignored_parts`).
- Pour un tableur, les feuilles/lignes/colonnes masquées, commentaires et
  formules ne sont pas lus (signalés) ; une formule sans valeur enregistrée
  fait refuser le fichier.
- Le texte extrait est transmis tel quel : aucune réécriture, pour garder des
  offsets stables.

Voir [`LIMITES.md`](../../LIMITES.md) § 4 pour le détail.
