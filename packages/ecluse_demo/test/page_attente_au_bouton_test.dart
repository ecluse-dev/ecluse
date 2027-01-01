import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1090 (décision 293) : après « Envoyer à l'IA avec ces choix », le message
/// d'attente et le compteur, placés sous la première rangée de boutons, sont
/// hors de la fenêtre. Ils sont recopiés à la place du bouton pressé. Ce test
/// exécute sous Node les vraies fonctions de `web/index.html` avec un DOM
/// simulé.
void main() {
  final html = File('web/index.html').readAsStringSync();

  /// Fonction nommée du script de la page, `async` comprise.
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

  /// Ligne du script qui branche le bouton « Envoyer » de l'aperçu.
  final ecouteur = RegExp(r"document\.getElementById\('apercu-envoyer'\)"
          r"\.addEventListener\('click',.*;")
      .stringMatch(html);

  /// Ligne qui branche « Vérifier ce qui part ».
  final verification = RegExp(r"document\.getElementById\('send-btn'\)"
          r"\.addEventListener\('click', \(\) => avecDuree.*;")
      .stringMatch(html);

  Object? joue(String corps) {
    final script = '''
let maintenant = 0, suivant = 1;
const minuteries = new Map();
Date.now = () => maintenant;
globalThis.setInterval = (f) => { minuteries.set(suivant, f); return suivant++; };
globalThis.clearInterval = (id) => { minuteries.delete(id); };
const avance = (s) => { maintenant = s * 1000; minuteries.forEach((f) => f()); };
const elements = {};
const document = { getElementById: (id) => elements[id] ||= {
  value: '', textContent: '', addEventListener(_, f) { this.clic = f; } } };
const texteDe = (id) => document.getElementById(id).textContent;
let minuterieDuree = null;
${fonction('avecDuree')}
$corps
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  for (final (appel, zone, message) in [
    ('ouvrirApercu', 'attente-envoi', 'Analyse en cours…'),
    ('envoyerApercu', 'attente-apercu', 'Traitement en cours…'),
  ]) {
    test('$appel : message et compteur au bouton pressé, puis effacés', () {
      expect(ecouteur, isNotNull);
      expect(verification, isNotNull);
      final vu = joue('''
document.getElementById('free-text').value = 'Mme Zébulonne Quorvaux';
let repond;
const fetch = () => new Promise((ok) => { repond = ok; });
let apercu = { id: 'a1' };
const setStatus = (m) => { document.getElementById('status').textContent = m; };
const setBusy = () => {}, renderResult = () => {};
const renderApercu = () => {}, renderApercuRisque = () => {};
const fermerApercu = () => {}, afficheRefusDepot = () => {};
const optionDates = () => ({}), optionEtendu = () => ({});
const selectedLlm = () => null, remplitColonnes = () => {};
const montreEtape = () => {}, videColonnes = () => {};
let revision = 0;
${fonction('demandeVerification')}
${fonction('ouvrirApercu')}
${fonction('envoyerApercu')}
$verification
$ecouteur
(async () => {
  const fini = '$appel' === 'envoyerApercu'
      ? document.getElementById('apercu-envoyer').clic()
      : document.getElementById('send-btn').clic();
  const pendant = [texteDe('$zone')];
  avance(75); pendant.push(texteDe('$zone'));
  repond({ status: 200, json: async () =>
      ({ apercuId: 'a2', entites: [], consigne: { entites: [] } }) });
  await fini;
  console.log(JSON.stringify([...pendant, texteDe('$zone')]));
})();
''');
      expect(vu, [
        '$message\nTemps écoulé : 0 s',
        '$message\nTemps écoulé : 75 s',
        '',
      ]);
    });
  }

  test('un second traitement efface la recopie du premier', () {
    final vu = joue('''
const fins = [];
document.getElementById('status').textContent = 'Traitement en cours…';
const lance = (zone) => avecDuree(() => new Promise((ok) => fins.push(ok)), zone);
(async () => {
  const a = lance('attente-apercu'), b = lance('attente-envoi');
  const debut = [texteDe('attente-apercu'), texteDe('attente-envoi') !== ''];
  fins[0](); await a;
  const apresA = texteDe('attente-envoi') !== '';
  fins[1](); await b;
  console.log(JSON.stringify([debut, apresA, texteDe('attente-envoi')]));
})();
''');
    expect(vu, [
      ['', true],
      true,
      '',
    ]);
  });

  test('chaque recopie partage la case de son bouton, hors lecteur d\'écran',
      () {
    for (final (bouton, zone) in [
      ('send-btn', 'attente-envoi'),
      ('apercu-envoyer', 'attente-apercu'),
    ]) {
      expect(
          html,
          matches(RegExp('<span class="au-bouton"[^>]*>\\s*'
              '<button id="$bouton"[^>]*>[^<]*</button>\\s*'
              '<span id="$zone" class="attente" aria-hidden="true"></span>')));
    }
  });
}
