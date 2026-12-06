import 'package:ecluse_redact/src/tokenizer.dart';

/// Référence indépendante de la restauration en une passe (P2-400, reprise 2) :
/// un seul balayage du texte masqué par l'alternance des motifs de tous les
/// jetons, le plus à gauche d'abord ; la valeur insérée n'est jamais relue.
/// Écrite sans le parcours par segments de `Ecluse.restore`, pour que le test
/// différentiel compare deux constructions.
String restaurationUnePasse(String text, Map<String, String> mapping) {
  if (mapping.isEmpty) return text;
  final motifs = [
    for (final e in mapping.entries) (tolerantTokenPattern(e.key), e.value)
  ];
  final alternance = RegExp(
    motifs.map((m) => '(?:${m.$1.pattern})').join('|'),
    caseSensitive: false,
  );
  return text.replaceAllMapped(alternance, (m) {
    final trouve = m[0]!;
    for (final (motif, valeur) in motifs) {
      final x = motif.matchAsPrefix(trouve);
      if (x != null && x.end == trouve.length) return valeur;
    }
    return trouve;
  });
}
