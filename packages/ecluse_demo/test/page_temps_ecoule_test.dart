import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1076 (décision 290) : un long traitement ne montrait qu'un message
/// immobile. La page affiche le temps écoulé à l'envoi et à l'aperçu. Ce test
/// exécute sous Node les vraies fonctions d'aperçu et d'envoi de `web/index.html`, depuis leurs boutons, avec une horloge et un DOM simulés.
void main() {
  final html = File('web/index.html').readAsStringSync();
  const texte = 'Mme Zébulonne Quorvaux, chambre 4';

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

  /// Clique sur le bouton qui mène à [appel], avec un serveur qui répond après
  /// 75 s simulées selon [issue] (`resultat`, `refus` ou `panne`). Rend le
  /// contenu du compteur à 0 s, 1 s et 75 s, puis après la réponse, et les
  /// minuteries restantes.
  Map<String, Object?> joue(String appel, String issue) {
    expect(ecouteur, isNotNull);
    expect(verification, isNotNull);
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
document.getElementById('free-text').value = ${jsonEncode(texte)};
let repond;
const fetch = () => new Promise((ok, ko) => { repond = { ok, ko }; });
let apercu = { id: 'a1' };
const setBusy = () => {}, setStatus = () => {}, renderResult = () => {};
const renderApercu = () => {}, renderApercuRisque = () => {};
const fermerApercu = () => {}, afficheRefusDepot = () => {};
const optionDates = () => ({}), optionEtendu = () => ({});
const selectedLlm = () => null, remplitColonnes = () => {};
const montreEtape = () => {}, videColonnes = () => {};
let revision = 0;
let minuterieDuree = null;
${fonction('avecDuree')}
${fonction('demandeVerification')}
${fonction('ouvrirApercu')}
${fonction('envoyerApercu')}
$verification
$ecouteur
(async () => {
  const fini = '$appel' === 'envoyerApercu'
      ? document.getElementById('apercu-envoyer').clic()
      : document.getElementById('send-btn').clic();
  const vu = () => document.getElementById('duree').textContent;
  const pendant = [vu()];
  avance(1); pendant.push(vu());
  avance(75); pendant.push(vu());
  if ('$issue' === 'panne') repond.ko(new Error('x'));
  else repond.ok({ status: 200, json: async () =>
    '$issue' === 'refus' ? { error: 'refus' } : { apercuId: 'a2', entites: [], consigne: { entites: [] } } });
  await fini;
  console.log(JSON.stringify({ pendant, apres: vu(), minuteries: minuteries.size }));
})();
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, Object?>;
  }

  for (final appel in ['ouvrirApercu', 'envoyerApercu']) {
    for (final issue in ['resultat', 'refus', 'panne']) {
      test('$appel : les secondes montent puis s\'arrêtent ($issue)', () {
        final vu = joue(appel, issue);
        expect(vu['pendant'], [
          'Temps écoulé : 0 s',
          'Temps écoulé : 1 s',
          'Temps écoulé : 75 s',
        ]);
        expect(vu['apres'], '');
        expect(vu['minuteries'], 0);
      });
    }
  }

  test('le compteur est un « timer », hors de toute zone annoncée', () {
    // `role="timer"` vaut `aria-live="off"` : lisible à la demande, jamais
    // annoncé à chaque seconde.
    expect(html, contains('<div id="duree" role="timer"></div>'));
    // L'état, lui, est annoncé (P2-1485) : le compteur reste son voisin.
    expect(
        RegExp(r'<div id="status"[^>]*></div>\s*<div id="duree"')
            .hasMatch(html),
        isTrue);
  });

  // Un lecteur d'écran apprend le refus, l'attente et le résultat (P2-1485).
  // La mesure sur la page rendue est celle de `agent/specs/P2-1443.md`.
  for (final id in ['status', 'apercu-resume', 'counter']) {
    test('#$id est une région annoncée dès le chargement', () {
      expect(RegExp('<div[^>]* id="$id" role="status"[^>]*>').hasMatch(html),
          isTrue);
    });
  }

  test('après l\'envoi, le focus va au titre du résultat', () {
    expect(html, contains('<h2 id="titre-resultat" tabindex="-1">'));
    expect(fonction('renderResult'),
        contains("getElementById('titre-resultat').focus({ preventScroll:"));
  });

  test('deux traitements à la fois : le premier fini n\'arrête pas l\'autre',
      () {
    final script = '''
const minuteries = new Set(); let suivant = 1;
globalThis.setInterval = () => { minuteries.add(suivant); return suivant++; };
globalThis.clearInterval = (id) => { minuteries.delete(id); };
const zone = { textContent: '' };
const document = { getElementById: () => zone };
let minuterieDuree = null;
${fonction('avecDuree')}
const fins = [];
const lance = () => avecDuree(() => new Promise((ok) => fins.push(ok)));
(async () => {
  const a = lance(), b = lance();
  fins[0](); await a;
  const apresA = [minuteries.size, zone.textContent !== ''];
  fins[1](); await b;
  console.log(JSON.stringify([apresA, [minuteries.size, zone.textContent]]));
})();
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    expect(jsonDecode(r.stdout as String), [
      [1, true],
      [0, ''],
    ]);
  });
}
