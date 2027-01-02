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
      'Mme Lucie Martin, 78 ans, habite à Nantes, ancienne infirmière, suivie pour une maladie de Parkinson. Son médecin traitant est le Dr Paul Giraud.',
      ['ancienne infirmière']
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Profession : infirmière.',
      ['infirmière']
    ),
    (
      'Patiente de 78 ans, habite à Nantes.\nMétier : boulangère',
      ['boulangère']
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Elle travaille comme cuisinière à l\'hôpital.',
      ['cuisinière']
    ),
    (
      'Mme Lucie Martin, 78 ans, habite à Nantes, boulangère à la retraite.',
      ['boulangère']
    ),
    (
      'Mme Lucie Martin, 78 ans, habite à Nantes, infirmière retraitée.',
      ['infirmière']
    ),
    (
      'Ancienne INFIRMIÈRE, 78 ans, à Nantes. Ancienne infirmière.',
      ['Ancienne INFIRMIÈRE']
    ),
    ('Un pharmacien de 61 ans, à Rioz.', <String>[]),
    ('M. Paul Lemaire, 81 ans, à Vesoul, ancien pharmacien.', <String>[]),
    ('Une infirmière de 61 ans, à Rioz.', <String>[]),
    (
      'Patiente de 78 ans, habite à Nantes, infirmière, kinésithérapeute, aide-ménagère à domicile.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes, médecin.\nDr Giraud prévenu.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes, pompiers, famille et voisins prévenus.',
      <String>[]
    ),
    (
      'Mme Sophie Durand, infirmière, patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'M. Paul Giraud, médecin, pour M. Martin, 81 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Son mari, ancien maire, est décédé. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Son fils travaille comme policier. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Aidant : Mme Durand, ancienne infirmière.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Profession du fils : policier.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Vue par son ancienne infirmière.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Un ancien maire est venu.',
      <String>[]
    ),
    (
      'Patiente de 78 ans, habite à Nantes. Ancienne infirmière Sophie Durand prévenue.',
      <String>[]
    ),
    (
      'M. Paul Giraud, médecin retraité, pour Mme Martin. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Réunion à Nantes, patient de 41 ans.\nPrésents : Nadia Costa, médecin ; Paul Giraud, ancien maire',
      <String>[]
    ),
    ('Cure thermale en mai. Patiente de 78 ans, habite à Nantes.', <String>[]),
    (
      'Facteur de risque cardiovasculaire. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Médecin traitant : Dr Paul Giraud. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    (
      'Mme Lucie Martin, 78 ans, habite à Nantes, infirmière à la retraite.',
      ['infirmière']
    ),
    (
      'M. Paul Giraud, ancien maire, a vu la patiente. Patiente de 78 ans, habite à Nantes.',
      <String>[]
    ),
    // Une phrase trop longue n'est pas relue : le coût reste linéaire.
    (
      'Patiente de 78 ans, ${'habite à Nantes, ' * 12}ancienne infirmière.',
      <String>[]
    ),
  ]) {
    test('professions citées : $texte', () async {
      expect((await risque(texte))['professions'], cite);
    });
  }
}
