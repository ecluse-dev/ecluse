# ecluse_core

Détection d'entités personnelles françaises et européennes (PII) — le cœur
d'[Écluse](https://github.com/ecluse-dev/ecluse), le sas RGPD entre vos
prompts et les LLM.

**Garanties :** zéro dépendance réseau, zéro effet de bord, 100 % on-device.
Vos textes ne quittent jamais le processus.

## Installation

```sh
dart pub add ecluse_core
```

## Usage

Détection directe avec un détecteur :

```dart
import 'package:ecluse_core/ecluse_core.dart';

void main() {
  const detector = NirDetector();
  final entities = detector.detect('Patient 1 85 05 78 006 084 91 admis.');
  for (final e in entities) {
    print('${e.type.name} trouvé en [${e.start}, ${e.end})');
  }
  // Affiche : nir trouvé en [8, 29)
}
```

### Pseudonymiser puis restaurer (`redact` / `restore`)

Le flux complet (masquer avant envoi à un LLM, puis restaurer la réponse) est
fourni par le paquet `ecluse_redact`, qui s'appuie sur `ecluse_core` :

```dart
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main() async {
  final result = await Ecluse.redact('M. Jean Dupont, NIR 1 85 05 78 006 084 91.');
  print(result.maskedText);

  // ... envoi de result.maskedText à un LLM ...

  final finalText = Ecluse.restore('Réponse avec [NOM_1].', result.mapping);
  print(finalText);
}
```

### Limite : un identifiant coupé par une fin de ligne

Un détecteur appelé seul, comme ci-dessus, et le moteur seul (`EcluseEngine`)
**ne franchissent jamais un saut de ligne**. Un identifiant dont les groupes
sont répartis sur deux lignes (texte extrait d'un PDF, courriel replié à
72 colonnes, formulaire) n'est donc pas détecté :

```dart
// Le même NIR synthétique (clé calculée), coupé entre deux groupes :
const NirDetector().detect('Patient 1 85 05 78 006\n084 91 admis.'); // []
```

Mesuré sur le corpus synthétique du dépôt remis en page (826 identifiants
depuis le 22 novembre 2026, dont 48 IBAN à clé fausse annotés ; `bench/ETAT.md`,
section « Mise en page ») :

| Chemin | 60 colonnes | 90 colonnes |
|---|---:|---:|
| détecteur appelé seul | 682 / 826 | 751 / 826 |
| `EcluseEngine` (options du banc, IBAN à clé fausse activé) | 730 / 826 | 799 / 826 |
| `Ecluse.redact` (paquet `ecluse_redact`) | 826 / 826 | 826 / 826 |

Avant cette annotation (778 identifiants) : 682 et 751 pour les deux premiers
chemins, 778 pour `Ecluse.redact`.

Pour un texte dont vous ne maîtrisez pas la mise en page, passez par
`Ecluse.redact` : il neutralise ces fins de ligne dans sa vue de détection,
sans réécrire le texte. Les détecteurs seuls conviennent à une valeur déjà
isolée (un champ de formulaire, une cellule). Voir `LIMITES.md` § 5.2.

## Détecteurs disponibles

Tous les détecteurs exportés par `package:ecluse_core/ecluse_core.dart` :

- **Directs** (`detect(String)`) : `NirDetector`, `NirCleInvalideDetector`,
  `RppsDetector`, `IbanFrDetector`, `IbanCleInvalideDetector`, `IbanDetector`,
  `InsDetector`.
- **Branchés sur le moteur** (`detect(NormalizedText)`, asynchrones) :
  `FinessDetector`, `AdeliDetector`, `SecretDetector` (à utiliser via
  `EcluseEngine`).

| Entité | Détecteur | Validation | Confiance |
|---|---|---|---|
| NIR (n° de sécurité sociale) | `NirDetector` | Structure + clé mod 97 (2A/2B inclus) | 1.0 |
| NIR à clé fausse (P2-258) | `NirCleInvalideDetector` | Même forme (« O » admis pour 0), clé fausse : masqué en entier | 0.3 |
| RPPS (professionnels de santé) | `RppsDetector` | Longueur + clé de Luhn | 0.9 |
| IBAN français | `IbanFrDetector` | Structure + clé ISO 7064 mod 97 | 1.0 |
| IBAN français à clé fausse (P2-252) | `IbanCleInvalideDetector` | Même forme, clé fausse : masqué en entier | 0.3 |
| IBAN de 38 pays SEPA (P2-62) | `IbanDetector` | Longueur du pays + clé mod 97 ; option `cleInvalideFr` : ajoute les IBAN FR à clé fausse (0.3) | 1.0 |
| INS (identité nationale de santé) | `InsDetector` | OID ANS `1.2.250.1.213.1.4.*` ou marqueur textuel (« INS-NIR »…) | OID connu 0.95 ; marqueur 0.9 ; préfixe ANS inconnu 0.6 |
| FINESS | `FinessDetector` | 9 chiffres + clé de Luhn | 0.9 avec le mot « FINESS » proche ; 0.5 sans |
| SIREN, SIRET et TVA intracommunautaire (type `siren`) | `FinessDetector` | Nommés (« SIREN », « SIRET », « TVA ») ; clé de Luhn ou de TVA | clé juste 0.9 ; clé fausse 0.3 |
| ADELI | `AdeliDetector` | Mot « ADELI » accolé obligatoire ; Luhn | clé juste 0.95 ; clé fausse ou numéro corse 0.6 |
| Secrets techniques (clés d'API, jetons, PEM, mots de passe d'URL) | `SecretDetector` | Préfixe et longueur du fournisseur ; aucune clé de contrôle | préfixe 0.95 ; PEM complet 1.0, tronqué 0.8 ; URL de connexion 0.7 |

| Entité | Détecteur | Validation | Confiance |
|---|---|---|---|
| NIR (n° de sécurité sociale) | `NirDetector` | Structure + clé mod 97 (2A/2B inclus) | 1.0 |
| NIR à clé fausse (P2-258) | `NirCleInvalideDetector` | Même forme (« O » admis pour 0), clé fausse : masqué en entier | 0.3 |
| RPPS (professionnels de santé) | `RppsDetector` | Longueur + clé de Luhn | 0.9 |
| IBAN français | `IbanFrDetector` | Structure + clé ISO 7064 mod 97 | 1.0 |
| IBAN français à clé fausse (P2-252) | `IbanCleInvalideDetector` | Même forme, clé fausse : masqué en entier | 0.3 |
| IBAN de 38 pays SEPA (P2-62) | `IbanDetector` | Longueur du pays + clé mod 97 ; option `cleInvalideFr` : ajoute les IBAN FR à clé fausse (0.3) | 1.0 |
| INS (identité nationale de santé) | `InsDetector` | OID ANS `1.2.250.1.213.1.4.*` ou marqueur textuel (« INS-NIR »…) | OID connu 0.95 ; marqueur 0.9 ; préfixe ANS inconnu 0.6 |
| FINESS | `FinessDetector` | 9 chiffres + clé de Luhn | 0.9 avec le mot « FINESS » proche ; 0.5 sans |
| SIREN, SIRET et TVA intracommunautaire (type `siren`) | `FinessDetector` | Nommés (« SIREN », « SIRET », « TVA ») ; clé de Luhn ou de TVA | clé juste 0.9 ; clé fausse 0.3 |
| ADELI | `AdeliDetector` | Mot « ADELI » accolé obligatoire ; Luhn | clé juste 0.95 ; clé fausse ou numéro corse 0.6 |
| Secrets techniques (clés d'API, jetons, PEM, mots de passe d'URL) | `SecretDetector` | Préfixe et longueur du fournisseur ; aucune clé de contrôle | préfixe 0.95 ; PEM complet 1.0, tronqué 0.8 ; URL de connexion 0.7 |

Exemple avec le moteur (texte synthétique ; `DetectedEntity.toString`
n'affiche jamais la valeur trouvée) :

```dart
final moteur = EcluseEngine([
  const LegacyDetectorAdapter(NirDetector(), DetectorTier.structural),
  const FinessDetector(),
]);
final r = await moteur.run('Patient 1 85 05 78 006 084 91 ; FINESS 750000093');
r.entities.forEach(print);
// DetectedEntity(nir, [8, 29), confidence: 1.0, tier: structural, provenance: null)
// DetectedEntity(finess, [39, 48), confidence: 0.9, tier: structural, provenance: null)
```

Téléphones, courriels, adresses, noms, dates de naissance, plaques et les
autres entités heuristiques ne sont pas dans ce paquet : elles vivent dans
`ecluse_redact`.

## Limites

Ce paquet détecte des identifiants à structure validable (clé de contrôle).
Il ne lit pas les images, scans ni PDF-image, ne devine pas un identifiant
sans sa clé valide, et ne porte pas les détecteurs heuristiques (noms,
adresses, téléphones, courriels, dates). Pour le détail des formats refusés,
des faux négatifs connus et du périmètre exact, voir
[`LIMITES.md`](../../LIMITES.md) à la racine du dépôt.

## Philosophie de détection

Un détecteur Écluse ne se contente pas d'un motif : il **valide la
structure** (clé de contrôle, plages légales). Un faux positif anonymisé,
c'est un prompt dégradé pour rien ; un faux négatif, c'est une fuite. La
validation structurelle minimise les deux.

La **confiance est graduée** selon la force de la validation : une clé
mod 97 sur une structure datée et géolocalisée (NIR) est plus
discriminante qu'une clé de Luhn seule sur 11 chiffres (RPPS). Cette
information est exposée pour permettre, à terme, des politiques de
routage fines (seuils par niveau de sensibilité).
