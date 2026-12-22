# ecluse_audit

Journal d'audit chaîné et horodaté pour [Écluse](https://github.com/ecluse-dev/ecluse).
Le paquet fabrique et vérifie des entrées ; **il n'écrit nulle part** : le
stockage appartient à votre application, via `AuditSink`. Une entrée porte des
comptes par type, des codes de motif et une empreinte chaînée, jamais le texte
ni une valeur détectée.

Paquet pas encore publié sur pub.dev (`publish_to: none`).

## Exemple

```dart
import 'package:ecluse_audit/ecluse_audit.dart';

Future<void> main() async {
  final sink = InMemoryAuditSink(); // à remplacer par votre stockage
  final journal = JournalAudit(
    sink: sink,
    horloge: () => DateTime.utc(2026, 1, 15, 9, 30),
  );

  await journal.enregistrerMasquage(
    moteur: 'ecluse_redact 0.2.0 [2 detecteurs]',
    comptes: {'nom': 2, 'nir': 1},
  );
  await journal.enregistrerRefusIngestion(
    moteur: 'ecluse_redact 0.2.0 [2 detecteurs]',
    motif: AuditReason.pdfImage,
  );

  for (final entree in sink.entries) {
    print(entree.toCanonicalJson());
  }
  final verification = AuditVerifier.verify(sink.entries);
  print(verification is AuditIntact
      ? 'chaîne cohérente : ${verification.count} entrées'
      : 'rupture : $verification');
}
```

Sortie (les empreintes sont abrégées ici par `…`) :

```text
{"counts":{"nir":1,"nom":2},"engine":"ecluse_redact 0.2.0 [2 detecteurs]","hash":"01363bbe…","op":"redact","prev":"00000000…","reason":null,"seq":0,"ts":"2026-01-15T09:30:00Z","v":2}
{"counts":{},"engine":"ecluse_redact 0.2.0 [2 detecteurs]","hash":"6832f8e1…","op":"ingest_refused","prev":"01363bbe…","reason":"pdf_image","seq":1,"ts":"2026-01-15T09:30:00Z","v":2}
chaîne cohérente : 2 entrées
```

Avec `ecluse_redact`, `Ecluse.redact(journal: …)` écrit lui-même l'entrée de
chaque masquage.

## Limites

Une chaîne cohérente ne prouve pas que le journal est complet : la troncature
en fin de journal et la réécriture de tout le fichier ne sont pas détectées, et
un hachage chaîné n'est pas une signature. L'horodatage vient de l'horloge de
l'appareil. Voir [LIMITES.md, § 8](https://github.com/ecluse-dev/ecluse/blob/main/LIMITES.md#8-journal-daudit-ecluse_audit-v0).
