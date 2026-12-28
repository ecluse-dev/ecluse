import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1506 : le bouton « Annuler l'analyse ». Les vraies fonctions de
/// `web/index.html` sont exécutées sous Node, avec une horloge, un DOM et un
/// serveur simulés.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    var debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    if (html.substring(debut - 6, debut) == 'async ') debut -= 6;
    var profondeur = 0;
    for (var i = html.indexOf('{', debut); i < html.length; i++) {
      if (html[i] == '{') profondeur++;
      if (html[i] == '}' && --profondeur == 0) {
        return html.substring(debut, i + 1);
      }
    }
    fail('fonction $nom non fermée');
  }

  Map<String, Object?> joue(String scenario) {
    final script = '''
let maintenant = 0, tic = null;
Date.now = () => maintenant;
globalThis.setInterval = (f) => { tic = f; return 1; };
globalThis.clearInterval = () => {};
const attends = () => new Promise((ok) => setImmediate(ok));
const avance = async (s) => { maintenant = s * 1000; tic(); await attends(); };
const elements = {};
const document = { getElementById: (id) => elements[id] ||= { textContent: '', hidden: false } };
const etats = [], appels = [];
const setStatus = (t) => etats.push(t);
let annulable = true, annulee = true;
const fetch = async (route, o) => {
  appels.push([route, JSON.parse(o.body).id]);
  return { json: async () => route === '/api/annuler' ? { annulee } : { annulable } };
};
const DELAI_ANNULATION = 3;
let analyseSuivie = null, minuterieDuree = null;
${fonction('demandeAnnulation')}
${fonction('debutAnnulation')}
${fonction('annulerAnalyse')}
${fonction('avecDuree')}
const vu = () => !elements['annulation'].hidden;
(async () => {
  let fin, idEnvoye;
  const fini = avecDuree(() => { idEnvoye = globalThis.idAnnulation; return new Promise((ok) => fin = ok); });
  const r = {};
  $scenario
  fin(); await fini;
  r.apres = vu();
  r.idApres = globalThis.idAnnulation === undefined;
  r.idEnvoye = idEnvoye;
  r.appels = appels;
  r.etats = etats;
  console.log(JSON.stringify(r));
})();
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, Object?>;
  }

  test('le bouton apparaît à 3 s et disparaît quand l\'envoi commence', () {
    final r = joue('''
  await avance(2); r.a2 = vu();
  await avance(3); r.a3 = vu();
  annulable = false;
  await avance(4); r.envoi = vu();
''');
    expect([r['a2'], r['a3'], r['envoi'], r['apres']],
        [false, true, false, false]);
    expect(r['idEnvoye'], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(r['idApres'], isTrue);
  });

  test('un clic demande l\'annulation de cette analyse', () {
    final r = joue('await avance(3); await annulerAnalyse();');
    expect((r['appels']! as List).last, ['/api/annuler', r['idEnvoye']]);
    expect(r['etats'], isEmpty);
  });

  test('un clic trop tard le dit', () {
    final r = joue('''
  await avance(3); annulee = false;
  await annulerAnalyse(); r.bouton = vu();
''');
    expect(r['bouton'], isFalse);
    expect(r['etats'], ['Trop tard pour annuler cette analyse.']);
  });

  test('les trois demandes longues joignent l\'identifiant', () {
    for (final nom in ['ouvrirApercu', 'envoyerApercu', 'sendToAi']) {
      expect(fonction(nom), contains('annulationId: globalThis.idAnnulation'),
          reason: nom);
    }
    expect(
        html,
        contains("getElementById('annuler-analyse')"
            ".addEventListener('click', annulerAnalyse)"));
    expect(html, contains('<div id="annulation" hidden>'));
  });
}
