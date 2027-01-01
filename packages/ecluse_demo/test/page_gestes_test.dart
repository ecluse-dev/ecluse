import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1761 : trois défauts d'affichage sous gestes simultanés (mesure P2-1741).
/// Les vraies fonctions de `web/index.html` sont exécutées sous Node.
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

  Map<String, Object?> joue(String scenario, {bool avertissement = false}) {
    final script = '''
const elements = {};
const document = {
  activeElement: null,
  body: {},
  getElementById: (id) => elements[id] ||= {
    textContent: '', value: '', hidden: false, disabled: false,
    replaceChildren() {}, focus() {},
  },
  querySelectorAll: () => [],
};
const setStatus = (t) => { document.getElementById('status').textContent = t; };
const FAMILLES_ETENDUES = [];
let focusAvantAttente = null, motEnAttente = null, revision = 0, lectures = 0;
const refuseTropGros = () => false, afficheRefusDepot = () => {}, nommeRefus = () => {};
const texteInchange = () => '', bytesToBase64 = () => '';
const effaceRefusDepot = () => {}, rendFocus = () => {}, fermeMenuMot = () => {};
const montreEtape = () => {};
${avertissement ? fonction('renderAvertissement') : 'const renderAvertissement = () => {};'}
let repond;
const demandeVerification = () => new Promise((ok) => { repond = ok; });
let apercu = { texte: 'x', consigne: '', ajouts: [], ajoutsConsigne: [], enAttente: false };
${fonction('setBusy')}
${fonction('fermerApercu')}
${fonction('reverifie')}
${fonction('ingestFile')}
const etat = () => document.getElementById('status').textContent;
const porteInactive = () => document.getElementById('apercu-envoyer').disabled;
(async () => {
  const r = {};
  $scenario
  console.log(JSON.stringify(r));
})();
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, Object?>;
  }

  test(
      'un dépôt qui se termine ne réactive pas la porte pendant une '
      'revérification', () {
    final r = joue('''
  reverifie();
  setBusy(true); setBusy(false);
  r.pendant = porteInactive();
  apercu.enAttente = false;
  setBusy(true); setBusy(false);
  r.apres = porteInactive();
''');
    expect([r['pendant'], r['apres']], [true, false]);
  });

  // P2-1786 : le cas inverse. Une autre opération se termine pendant la
  // lecture d'un fichier, la vraie `ingestFile` tenue en attente.
  const lecture = '''
  let finLecture;
  const fichier = { arrayBuffer: () => new Promise((ok) => { finLecture = ok; }) };
  globalThis.fetch = async () => ({ json: async () => ({ error: 'refus' }) });
''';

  test(
      'une revérification qui se termine ne rouvre pas la porte pendant la '
      'lecture d\'un fichier', () {
    final r = joue('''
  $lecture
  const verif = reverifie();
  const lu = ingestFile(fichier);
  repond({ json: async () => ({ error: 'refus' }) });
  await verif;
  r.pendant = porteInactive();
  finLecture(new ArrayBuffer(0));
  await lu;
  r.apres = porteInactive();
''', avertissement: true);
    expect([r['pendant'], r['apres']], [true, false]);
  });

  test(
      'une première vérification qui se termine ne rouvre pas la porte pendant '
      'la lecture d\'un fichier', () {
    final r = joue('''
  $lecture
  const lu = ingestFile(fichier);
  setBusy(true); setBusy(false);
  r.pendant = porteInactive();
  finLecture(new ArrayBuffer(0));
  await lu;
  r.apres = porteInactive();
''');
    expect([r['pendant'], r['apres']], [true, false]);
  });

  test('« Annuler » efface « Vérification de vos choix… », et rien d\'autre',
      () {
    final r = joue('''
  reverifie();
  r.avant = etat();
  fermerApercu();
  r.apres = etat();
  apercu = { enAttente: true };
  setStatus('Lecture du fichier…');
  fermerApercu();
  r.autre = etat();
''');
    expect(r['avant'], 'Vérification de vos choix…');
    expect(r['apres'], '');
    expect(r['autre'], 'Lecture du fichier…');
  });

  test('un ajout annulé dit que le mot n\'a pas été ajouté', () {
    final r = joue('''
  const fini = reverifie();
  repond({ json: async () => ({ error: 'Analyse annulée : rien n\\'a été envoyé à l\\'IA.' }) });
  r.retour = await fini;
  r.etat = etat();
''');
    expect(r['retour'], isFalse);
    expect(
        r['etat'],
        'Analyse annulée : rien n\'a été envoyé à l\'IA. '
        'Le mot n\'a pas été ajouté.');
  });
}
