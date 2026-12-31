import 'dart:convert';
import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart' hide buildHandler;
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

import 'hote_test_utils.dart';

/// P2-966 (`agent/specs/P2-958.md`) : un tableau de noms ambigu est refusé par
/// la démo avec un motif lisible, au lieu d'une « Erreur interne » (règle 4 :
/// refus explicite). Données synthétiques.
final class _Espion implements LlmClient {
  int appels = 0;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    appels++;
    return 'ok';
  }
}

final class _Capture implements Stdout {
  final StringBuffer tampon = StringBuffer();

  @override
  void writeln([Object? object = '']) => tampon.writeln(object);

  @override
  void write(Object? object) => tampon.write(object);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// Une forme par motif de refus : colonnes et guillemet non fermé.
const _tableaux = {
  'colonne de trop': 'Agent;Horaire\nQuorvel;matin\nMalvaux;RH;à voir',
  'guillemet seul': 'Bénéficiaire;Service\nQuorvel;UHR\nMalvaux;"nuit',
  'colonne Nom': 'Nom;Prénom\nQuorvel;Solène\nMalvaux;Tymea;UHR',
};

/// Mots des tableaux : aucun ne doit ressortir dans la réponse ni au journal.
const _mots = [
  'Quorvel',
  'Malvaux',
  'Solène',
  'Tymea',
  'matin',
  'Horaire',
  'UHR',
];

void main() {
  late Directory web;
  late SessionAudit audit;
  late RedactService service;
  late _Espion llm;
  late Handler handler;
  late _Capture console;

  setUp(() {
    web = Directory.systemTemp.createTempSync('ecluse_demo_tableau_');
    File('${web.path}/index.html').writeAsStringSync('<title>ok</title>');
    audit = SessionAudit(simulee: false);
    llm = _Espion();
    service = RedactService(llm, audit: audit);
    handler = buildHandler(redactService: service, webDirectory: web);
    console = _Capture();
  });

  tearDown(() {
    service.apercus.fermerTout();
    web.deleteSync(recursive: true);
  });

  Future<(int, Map<String, dynamic>)> poste(
      String route, Map<String, Object> corps) async {
    late Response r;
    late String recu;
    await IOOverrides.runZoned(() async {
      r = await handler(Request('POST', Uri.parse('http://localhost/$route'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode(corps)));
      recu = await r.readAsString();
    }, stdout: () => console, stderr: () => console);
    return (r.statusCode, jsonDecode(recu) as Map<String, dynamic>);
  }

  /// Refus fixe (l'égalité exclut tout extrait), rien d'envoyé, un seul refus
  /// au journal, aucun mot du tableau dans la console ni le journal.
  void verifieRefus((int, Map<String, dynamic>) reponse) {
    final (code, r) = reponse;
    expect(code, 422);
    expect(r, {'error': messageTableauAmbigu});
    expect(llm.appels, 0);
    final refus = [
      for (final l in const LineSplitter().convert(audit.journalJsonl()))
        jsonDecode(l) as Map<String, dynamic>,
    ].where((e) => e['op'] == 'ingest_refused');
    expect(refus.single['reason'], 'other');
    for (final mot in _mots) {
      expect(audit.journalJsonl(), isNot(contains(mot)));
      expect(console.tampon.toString(), isNot(contains(mot)));
    }
  }

  test('le motif dit quoi corriger', () {
    expect(messageTableauAmbigu,
        allOf(contains('tableau'), contains('rien n\'a été envoyé')));
    expect(messageTableauAmbigu,
        allOf(contains('colonnes'), contains('guillemet')));
  });

  for (final route in ['api/process', 'api/apercu']) {
    for (final forme in _tableaux.entries) {
      test('$route, ${forme.key} : refus 422 lisible', () async {
        verifieRefus(await poste(
            route, {'text': forme.value, 'instruction': 'Résume.'}));
      });
    }

    test('$route, tableau ambigu dans la consigne : même refus', () async {
      verifieRefus(await poste(route == 'api/apercu' ? 'api/process' : route, {
        'text': 'Réunion à dix heures.',
        'instruction': _tableaux.values.first,
      }));
    });
  }

  test('après un aperçu : refus, et l\'aperçu est consommé', () async {
    const sain = 'Réunion à dix heures.';
    final (_, a) =
        await poste('api/apercu', {'text': sain, 'instruction': 'Résume.'});
    final id = a['apercuId'] as String;
    verifieRefus(await poste('api/process', {
      'text': sain,
      'instruction': _tableaux.values.first,
      'apercuId': id,
    }));
    expect(service.apercus.consulte(id), isNull);
  });

  group('affichage', () {
    final html = File('web/index.html').readAsStringSync();

    String fonction(String nom) {
      final debut = html.indexOf('function $nom(');
      expect(debut, isNonNegative, reason: 'fonction $nom absente');
      var profondeur = 0;
      for (var i = html.indexOf('{', debut); i < html.length; i++) {
        if (html[i] == '{') profondeur++;
        if (html[i] == '}' && --profondeur == 0) {
          return html.substring(debut, i + 1);
        }
      }
      fail('fonction $nom non fermée');
    }

    // La page n'a pas changé pour cette tâche : ce test exécute ses deux
    // fonctions d'envoi sous Node, serveur simulé, pour montrer que le motif
    // du 422 arrive bien à l'écran.
    for (final envoi in ['sendToAi', 'ouvrirApercu']) {
      test('$envoi affiche le motif du refus', () {
        final script = '''
const zones = {};
function el(id) {
  return zones[id] ??= {
    id, hidden: true, textContent: '', value: 'x',
    classList: { toggle(n, v) { el(id).erreur = v; } },
  };
}
const document = { getElementById: el };
let apercu = null;
async function fetch() {
  return { status: 422, json: async () => ({ error: ${jsonEncode(messageTableauAmbigu)} }) };
}
function setBusy() {}
function optionDates() { return {}; }
function optionEtendu() { return {}; }
function selectedLlm() { return null; }
function afficheRefusDepot() {}
function renderResult() { throw new Error('résultat affiché'); }
function renderApercu() { throw new Error('aperçu affiché'); }
${fonction('motsCourants')}
${fonction('setStatus')}
async ${fonction(envoi)}
$envoi().then(() => console.log(JSON.stringify(
  [el('status').textContent, el('status').erreur])));
''';
        final r = Process.runSync('node', ['-e', script],
            stdoutEncoding: utf8, stderrEncoding: utf8);
        expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
        expect(jsonDecode(r.stdout as String), [messageTableauAmbigu, true]);
      });
    }
  });
}
