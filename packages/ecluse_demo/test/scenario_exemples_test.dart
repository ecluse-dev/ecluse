import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

/// P2-1801 : les exemples à coller de `SCENARIO-10-MIN.md` sont relus dans le
/// document et rejoués par les routes de la page. Un compte annoncé au
/// rendez-vous qui ne tient plus doit casser ici, pas devant la personne.
final class _Echo implements LlmClient {
  String recu = '';

  @override
  Future<String> complete(String maskedText, {required String instruction}) {
    recu = maskedText;
    return Future.value(maskedText);
  }
}

/// Pour chaque titre du document : les comptes par type, ce qui ne doit pas
/// partir, et ce que le document annonce comme encore lisible.
const _exemples = <String,
    ({Map<String, int> comptes, List<String> caches, List<String> lisibles})>{
  'Feuille de présence': (
    comptes: {'nom': 11},
    caches: [
      'AZOULAI', 'Myriam', 'BRETONNEAU', 'Loïc', 'DIALLO', 'Fatoumata', //
      'SZYMCZAK', 'Piotr', 'HEYDE', 'Joris', 'Aubertot',
    ],
    lisibles: ['Formation gestes et postures', '9 janvier'],
  ),
  'Courriel d’arrivée': (
    comptes: {'nom': 6, 'etablissement': 1},
    caches: [
      'Crouzillat', 'Aulnes', 'Jourdren', 'Santangelo', 'Lucien', //
      'Vasseur',
    ],
    lisibles: ['allergie aux fruits à coque', 'Son frère', 'Coordinatrice'],
  ),
  'Tableau de contentieux': (
    comptes: {'nom': 6},
    caches: [
      'Koskas', 'Delorme', 'Wieczorek', 'Abitbol', 'Orval', 'Sechet', //
    ],
    lisibles: ['12/03', '15 500', 'sans avocat', 'prud\'homaux'],
  ),
  'Visite de tutelle': (
    comptes: {'nom': 5, 'etablissement': 1},
    caches: [
      'Gaspard', 'Lemoigne', 'Tilleuls', 'Rakotomalala', 'Aline', //
      'Vanterpool',
    ],
    lisibles: ['Tutelle', '3 septembre', 'infirmière', 'nièce', '600 euros'],
  ),
  'Matinée d’un relais petite enfance': (
    comptes: {'nom': 6},
    caches: [
      'Passelègue', 'Yamina', 'Belkacem', 'Trouvé', 'Pinheiro', 'Charvaz', //
    ],
    lisibles: ['Assistantes maternelles', 'jeudi', 'semoule'],
  ),
};

void main() {
  final scenario = File('SCENARIO-10-MIN.md').readAsStringSync();
  late _Echo ia;
  late Handler handler;

  setUpAll(() async {
    final reference =
        EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await reference.preload();
    await reference.rareDiseases.load();
    await reference.firstNameFrequencies.load();
    ia = _Echo();
    handler = buildHandler(
        redactService: RedactService(ia, reference: reference),
        webDirectory: Directory('web'));
  });

  Future<Map<String, dynamic>> poste(
      String route, Map<String, Object> corps) async {
    final r = await handler(Request('POST', Uri.parse('http://l/$route'),
        headers: {'host': '127.0.0.1', 'content-type': 'application/json'},
        body: jsonEncode(corps)));
    expect(r.statusCode, 200, reason: route);
    return jsonDecode(await r.readAsString()) as Map<String, dynamic>;
  }

  /// La section d'un exemple : de son titre au titre suivant.
  String section(String titre) {
    final debut = scenario.indexOf('### $titre');
    expect(debut, isNot(-1), reason: 'titre absent du scénario : $titre');
    final fin = scenario.indexOf('\n##', debut + 4);
    return scenario.substring(debut, fin == -1 ? scenario.length : fin);
  }

  for (final MapEntry(key: titre, value: attendu) in _exemples.entries) {
    test('$titre : comptes, masquage et lisible par les routes de la page',
        () async {
      final s = section(titre);
      final texte = RegExp(r'```\n(.*?)\n```', dotAll: true).firstMatch(s)![1]!;
      final corps = <String, Object>{
        'text': texte,
        'instruction': 'Fais une synthèse claire de ce texte.',
      };
      final apercu = await poste('api/apercu', corps);
      final reponse = await poste('api/process', {
        ...corps,
        'apercuId': apercu['apercuId'] as String,
        'ajouts': <Object>[],
      });

      final entites =
          (reponse['entities'] as List).cast<Map<String, dynamic>>();
      final comptes = <String, int>{};
      for (final e in entites) {
        final type = e['type'] as String;
        comptes[type] = (comptes[type] ?? 0) + 1;
      }
      expect(comptes, attendu.comptes);
      // La carte « Dans le sas » compte les valeurs différentes.
      final valeurs = {for (final e in entites) e['value']};
      expect(s, contains('« ${valeurs.length} protégés »'));
      expect(reponse['maskedText'], ia.recu);
      for (final v in attendu.caches) {
        expect(texte, contains(v), reason: v);
        expect(ia.recu, isNot(contains(v)), reason: v);
      }
      for (final v in attendu.lisibles) {
        expect(ia.recu, contains(v), reason: v);
      }
      expect(reponse['restoredText'], texte);
    });
  }
}
