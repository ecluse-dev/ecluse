# Changelog — ecluse_core

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- IBAN français à clé fausse détecté en entier, à confiance basse
  (`IbanCleInvalideDetector`, option `IbanDetector(cleInvalideFr: true)`) (#490).
- NIR à clé fausse détecté en entier, à confiance basse
  (`NirCleInvalideDetector`) (#502).
- `FinessDetector` lit aussi le SIRET nommé et le numéro de TVA
  intracommunautaire, typés `siren` (#503, #504).
- Clé d'API « sk-ant-… » : 20 caractères après le préfixe suffisent (80
  auparavant) (#764).
- `EntityType` gagne `pieceIdentite`, `vehicule` et `reseau` : un `switch`
  exhaustif de l'appelant doit les traiter (#192).

**Ajouts.**

- IBAN de l'espace SEPA avec clé mod 97 (`IbanDetector`) ;
  `IbanFrDetector` reste exporté (#195).
- Détecteur de secrets techniques (`SecretDetector`, `EntityType.secret`) (#53).
- Détecteur ADELI contextuel (`AdeliDetector`, `EntityType.adeli`) (#52).
