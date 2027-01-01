import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-1561 : la liste des personnes connues, fournie avec la demande. Noms
/// inventés.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late Handler handler;

  setUp(() {
    handler = buildHandler(
      redactService: RedactService(_Echo()),
      webDirectory: Directory('web'),
    );
  });

  Future<(int, Map<String, dynamic>, String)> poste(
      String route, Map<String, Object?> corps) async {
    final r = await handler(Request('POST', Uri.parse('http://l/$route'),
        headers: {'content-type': 'application/json'},
        body: jsonEncode(corps)));
    final brut = await r.readAsString();
    return (r.statusCode, jsonDecode(brut) as Map<String, dynamic>, brut);
  }

  const texte = 'Relève : Zorbanec fébrile. Voir aussi Quivoudic.';
  const consigne = 'Résume le cas de Kermarzo.';

  test('sans liste, les noms restent lisibles et la réponse ne change pas',
      () async {
    final (_, corps, _) =
        await poste('api/process', {'text': texte, 'instruction': consigne});
    expect(corps['maskedText'], contains('Zorbanec'));
    expect(corps.containsKey('personnes'), isFalse);
  });

  test('chaque mot d\'une entrée « Prénom Nom » ou CSV est masqué seul',
      () async {
    final (_, corps, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'personnes': 'Nom;Prénom\nZorbanec;Julie\nKarim Quivoudic\n'
          'Mme Ilda Kermarzo;12\n',
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['maskedText'], isNot(contains('Quivoudic')));
    expect(corps['maskedInstruction'], isNot(contains('Kermarzo')));
    // « 12 » est un numéro, pas un mot écarté (P2-1614) ; titres de colonne et
    // civilité ne comptent pas.
    expect((corps['personnes'] as Map)['ecartes'], 0);
    expect((corps['personnes'] as Map)['numeros'], 1);
  });

  test('une entrée refusée est écartée seule et comptée', () async {
    final (_, corps, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'personnes': 'K\nEVA\nZorbanec',
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['personnes'], {'retenus': 1, 'ecartes': 2, 'numeros': 0});
  });

  test('la page dit les numéros à part, sans les appeler des mots (P2-1614)',
      () {
    final html = File('web/index.html').readAsStringSync();
    final debut = html.indexOf('function annoncePersonnes(');
    final fonction = html.substring(debut, html.indexOf('\n  }', debut) + 4);
    final r = Process.runSync('node', [
      '-e',
      '''
let dit;
function direPersonnes(m) { dit = m; }
$fonction
annoncePersonnes({ retenus: 3, ecartes: 0, numeros: 5 });
console.log(dit);
'''
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect(r.stdout, contains('Les numéros et les dates ne sont pas pris'));
    // Un nom collé à un chiffre est compté là : la page doit le dire.
    expect(
        r.stdout, contains('Un nom collé à un chiffre ne l\'est pas non plus'));
    expect(r.stdout, isNot(contains('sigle')));
  });

  test('numéros et dates sont comptés à part des mots écartés (P2-1614)', () {
    final p = PersonnesConnues.lit('Chambre\tNom\tNaissance\tRéférent\n'
        '101\tZorbanec\t03/12/1941\tIDE Jour\n'
        'K\t102\tEVA\tzorb@exemple.test\n');
    // « IDE », « K », « EVA » et le courriel ; puis « 101 », les trois morceaux
    // de la date et « 102 ».
    expect(p.ecartes, 4);
    expect(p.numeros, 5);
    expect(p.toJson().values, everyElement(isA<int>()));
  });

  test('particule : « de » seul n\'est pas retenu, le nom l\'est', () {
    final p = PersonnesConnues.lit('Anne de Zorbanec');
    final mots = p.connus!.length;
    // « Anne de Zorbanec », « Anne », « Zorbanec ».
    expect(mots, 3);
    expect(p.ecartes, 0);
  });

  test('apostrophe droite dans la liste, courbe dans le texte', () async {
    final (_, corps, _) = await poste('api/process', {
      'text': 'Relève : O’Zorbanec fébrile.',
      'instruction': 'Résume.',
      'personnes': "O'Zorbanec",
    });
    expect(corps['maskedText'], isNot(contains('Zorbanec')));
    expect(corps['maskedText'], isNot(contains('O’')));
  });

  test('l\'aperçu prend la liste, et l\'envoi ne la redemande pas', () async {
    final (_, apercu, _) = await poste('api/apercu',
        {'text': texte, 'instruction': consigne, 'personnes': 'Zorbanec'});
    expect([for (final e in apercu['entites'] as List) (e as Map)['value']],
        contains('Zorbanec'));
    final id = apercu['apercuId'];
    final (statut, refus, _) = await poste('api/process', {
      'text': texte,
      'instruction': consigne,
      'apercuId': id,
      'personnes': 'Quivoudic',
    });
    expect(statut, 400);
    expect(refus['error'], contains('aperçu'));
    final (_, envoi, _) = await poste('api/process',
        {'text': texte, 'instruction': consigne, 'apercuId': id});
    expect(envoi['maskedText'], isNot(contains('Zorbanec')));
  });

  test('la liste ne passe pas d\'une requête à la suivante', () async {
    await poste('api/process',
        {'text': texte, 'instruction': consigne, 'personnes': 'Zorbanec'});
    final (_, corps, _) =
        await poste('api/process', {'text': texte, 'instruction': consigne});
    expect(corps['maskedText'], contains('Zorbanec'));
  });

  test('liste illisible ou trop longue : refus fixe, sans un mot de la liste',
      () async {
    for (final (liste, statut) in [
      (['Zorbanec'], 400),
      ('Zorbanec\n' * 12000, 413),
    ]) {
      final (s, _, brut) = await poste('api/process',
          {'text': texte, 'instruction': consigne, 'personnes': liste});
      expect(s, statut);
      expect(brut, isNot(contains('Zorbanec')));
    }
  });

  test('la page envoie la liste, dit sa limite et ne la stocke pas', () {
    final html = File('web/index.html').readAsStringSync();
    // La demande de vérification, la seule qui analyse, passe par les options.
    expect(
        html, contains('{ etendu: choisies } : {}), ...optionPersonnes() }'));
    expect('...optionEtendu()'.allMatches(html), hasLength(1));
    expect(
        html, contains('La liste ne protège ni une personne qui n\'y est pas'));
    expect(RegExp(r'Storage\.setItem\([^)]*personnes').hasMatch(html), isFalse);
  });
}
