// Exemple minimal : masquer un texte avant de l'envoyer à un LLM, puis
// restaurer la réponse. Données synthétiques.
//
//   dart run example/main.dart
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main() async {
  const texte = 'M. Jean Dupont, né le 1 janvier 1980.';

  final resultat = await Ecluse.redact(texte);
  print('envoyé au LLM : ${resultat.maskedText}');

  // La réponse du LLM est simulée : aucun appel réseau ici.
  final reponse = 'Fiche de ${resultat.maskedText}';
  final (restaure, nonRestaures) =
      Ecluse.restoreAvecRapport(reponse, resultat.mapping);
  print('restauré : $restaure');
  print('jetons non restaurés : ${nonRestaures.length}');
}
