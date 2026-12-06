import 'llm_client.dart';

/// Faux LLM du **mode répétition** (P2-418, `agent/specs/P2-417.md` § 3) :
/// répond sans réseau, pour répéter la démo hors ligne ou sans clé d'API.
///
/// Garantie « hors ligne » : ce fichier n'importe **aucun** client HTTP ni
/// accès aux sockets, il ne peut donc ouvrir aucune connexion. Un test lit ses
/// imports pour que cela reste vrai.
///
/// La réponse est un gabarit déterministe qui recopie les jetons du texte
/// masqué, dans l'ordre de leur première apparition, dans des phrases
/// neutres. Elle ne prétend rien sur le contenu du document : ce n'est pas
/// une analyse, et l'interface le dit en permanence (bandeau, en-tête de
/// panneau, champ `simule`, export).
final class ClientSimule implements LlmClient {
  /// Avec [jetonAltere], le premier jeton est rendu **sans crochets** : la
  /// restauration ne peut pas le retrouver, ce qui fait apparaître la ligne
  /// « 1 jeton non restauré ». Scénario hors défaut, choisi explicitement
  /// (`ECLUSE_DEMO_REPETITION=jeton-altere`).
  const ClientSimule({this.jetonAltere = false});

  final bool jetonAltere;

  /// Forme des jetons d'Écluse : `[NOM_1]`, `[DATE_NAISSANCE_2]`, `[NOM_1.2]`.
  static final RegExp _jeton = RegExp(r'\[[A-Z][A-Z_]*_\d+(?:\.\d+)?\]');

  @override
  Future<String> complete(
    String maskedText, {
    required String instruction,
  }) async {
    final jetons = <String>[];
    for (final m in _jeton.allMatches(maskedText)) {
      final j = m.group(0)!;
      if (!jetons.contains(j)) jetons.add(j);
    }
    final b = StringBuffer()
      ..writeln('Réponse simulée localement : aucune IA n\'a lu ce texte.')
      ..writeln();
    if (jetons.isEmpty) {
      b.writeln('Le texte reçu ne contient aucun jeton.');
    } else {
      b.writeln('Éléments repérés dans le texte reçu :');
      for (var i = 0; i < jetons.length; i++) {
        var j = jetons[i];
        if (jetonAltere && i == 0) {
          j = j.substring(1, j.length - 1);
        }
        b.writeln('- Le document mentionne $j.');
      }
    }
    b
      ..writeln()
      ..write('Conclusion simulée : ce gabarit est identique pour tous les '
          'documents.');
    return b.toString();
  }
}
