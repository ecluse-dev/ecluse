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
    // Le cas d'un risque du déroulé de dix minutes, entier.
    (
      'Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie '
          'pour une maladie de Parkinson et un diabète. Son médecin traitant '
          'est le Dr Paul Giraud.',
      ['ancienne infirmière']
    ),
    // P2-1822, renvoi : les témoins de la sonde, aucun n'est le métier.
    (
      'Cure de désintoxication prévue. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    ('Cure thermale en mai. Patiente de 78 ans, habite à Nantes.', <String>[]),
    ('Deux cures de fer. Patiente de 78 ans, habite à Nantes.', <String>[]),
    (
      'Facteur de risque cardiovasculaire. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Les facteurs de risque sont connus. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Facteur V Leiden recherché. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Une cuisinière électrique neuve. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Transmissions infirmières du matin. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Le médecin a prescrit du repos. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'L\'infirmier a refait le pansement. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Médecin traitant : Dr Paul Giraud. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Infirmière référente : Lucie Durand. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    ('Caserne des pompiers. Patiente de 78 ans, habite à Nantes.', <String>[]),
    (
      'Son mari, ancien maire, est décédé. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    ('Son fils est policier. Patiente de 78 ans, habite à Nantes.', <String>[]),
    (
      'Mme Martin, 78 ans, à Nantes, son ancienne infirmière Sophie Durand.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, suivie par Mme Sophie Durand, infirmière.',
      <String>[]
    ),
    (
      'Patient de 81 ans, à Vesoul, et sa femme, 78 ans, ancienne infirmière.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes, médecin traitant à revoir.',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n– Nadia Costa, médecin',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n— Nadia Costa, médecin',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n1. Nadia Costa, médecin',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n- Nadia Costa : médecin',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n- Nadia Costa (médecin)',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\n- Nadia Costa, le médecin',
      <String>[]
    ),
    ('Réunion à Nantes, patient de 41 ans.\nNadia Costa, médecin', <String>[]),
    (
      'Réunion à Nantes, patient de 41 ans.\nPrésents : Nadia Costa, médecin ; Paul Giraud, maire',
      <String>[]
    ),
    // Déjà compté : pas cité une seconde fois comme « non comptée ».
    ('M. Paul Lemaire, 81 ans, à Vesoul, ancien pharmacien.', <String>[]),
    // Une phrase trop longue n'est pas relue : le coût reste linéaire.
    ('Patiente de 78 ans, ${'habite à Nantes, ' * 12}infirmière.', <String>[]),
    // La casse ne fait pas deux professions.
    (
      'Une INFIRMIÈRE de 61 ans, à Rioz. Une infirmière de 61 ans, à Rioz.',
      ['INFIRMIÈRE']
    ),
  ]) {
    test('professions citées : $texte', () async {
      expect((await risque(texte))['professions'], cite);
    });
  }
}
