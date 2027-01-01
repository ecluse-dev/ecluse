import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-1822 : « ancienne infirmière » restait lisible sans être citée dans les
/// « Indices restés visibles ». Le score de ré-identification la voyait déjà
/// (métier non compté) ; la réponse du serveur la dit maintenant.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      Future.value(maskedText);
}

void main() {
  late Handler handler;

  setUpAll(() async {
    final reference =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await reference.preload();
    await reference.rareDiseases.load();
    handler = buildHandler(
        redactService: RedactService(_Echo(), reference: reference),
        webDirectory: Directory('web'));
  });

  Future<Map<String, dynamic>> risque(String texte) async {
    final r = await handler(Request('POST', Uri.parse('http://l/api/process'),
        headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
        body: jsonEncode({'text': texte, 'instruction': 'Résume.'})));
    final corps = jsonDecode(await r.readAsString()) as Map<String, dynamic>;
    return corps['risque'] as Map<String, dynamic>;
  }

  for (final (texte, cite) in [
    (
      'Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière.',
      ['ancienne infirmière']
    ),
    ('M. Paul Giraud, 81 ans, à Vesoul, ancien maire.', ['ancien maire']),
    (
      'Un homme de 70 ans, à Vesoul, retraité menuisier.',
      ['retraité menuisier']
    ),
    ('Une infirmière de 61 ans, à Rioz, témoigne.', ['infirmière']),
    // Déjà compté par le score : cité parmi les indices, pas une seconde fois.
    ('Un pharmacien de 61 ans, à Rioz.', <String>[]),
    // Le métier d'un autre, un intervenant, un objet.
    ('Il a 78 ans, habite à Nantes et voit son médecin.', <String>[]),
    ('Il a 78 ans, habite à Nantes. L\'infirmière passe le matin.', <String>[]),
    ('Il a 78 ans, à Nantes, et cuisine sur une cuisinière à gaz.', <String>[]),
    // Une liste de participants (l'exemple de réunion) : non citée.
    (
      'Réunion à Nantes, patient de 41 ans.\n'
          '- Dr Nadia Costa, médecin coordonnateur\n'
          '- Mme Elise Rambert, infirmière coordinatrice',
      <String>[]
    ),
    // La même profession deux fois : une seule citation.
    (
      'Mme Inès Chevalier, infirmière, habite à Rodez. Poste : infirmière.',
      ['infirmière']
    ),
  ]) {
    test('professions citées : $texte', () async {
      expect((await risque(texte))['professions'], cite);
    });
  }
}
