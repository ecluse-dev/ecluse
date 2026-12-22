// Exemple minimal : lire un fichier texte déposé, et traiter un refus.
// Données synthétiques ; rien du contenu lu n'est affiché.
//
//   dart run example/main.dart
import 'dart:io';

import 'package:ecluse_ingest/ecluse_ingest.dart';

void main() {
  final dossier = Directory.systemTemp.createTempSync('ecluse_exemple_');
  try {
    // Un fichier lu, puis un format connu que l'application n'a pas activé.
    final note = File('${dossier.path}/note.txt')
      ..writeAsStringSync('Compte rendu fictif de M. Jean Dupont.');
    lire(note, 'note.txt');
    final bureautique = File('${dossier.path}/note.docx')
      ..writeAsBytesSync(const []);
    lire(bureautique, 'note.docx');
  } finally {
    dossier.deleteSync(recursive: true);
  }
}

/// Les deux cas de [IngestResult] sont traités : un refus n'est jamais un
/// texte vide, et rien n'est envoyé à un LLM quand il survient.
void lire(File fichier, String nom) {
  switch (ingestFile(fichier.readAsBytesSync(), filename: nom)) {
    case IngestedText(:final text, :final format, :final warnings):
      // `text` se passe tel quel à `Ecluse.redact` (paquet ecluse_redact).
      print('$nom : lu (${format.name}), ${text.length} caractères, '
          '${warnings.length} avertissement.');
    case IngestRefused(:final reason, :final code):
      print('$nom : refusé ($code).');
      print('motif : $reason');
  }
}
