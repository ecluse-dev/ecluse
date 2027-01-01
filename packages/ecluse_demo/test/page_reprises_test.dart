/// P2-1724 : cinq reprises de la page après le style Aurore. Noms inventés.
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    var debut = html.indexOf('async function $nom(');
    if (debut < 0) debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  Object? node(String script) {
    final r = Process.runSync('node', ['-e', script],
        stdoutEncoding: utf8, stderrEncoding: utf8);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  const dom = '''
const zones = {};
function el(id) {
  return zones[id] ??= { hidden: false, textContent: '', value: '',
    parentElement: { hidden: false }, focus() {}, replaceChildren() {},
    removeAttribute() {} };
}
const document = { getElementById: el };
''';

  test('1 : plus aucun texte ne cite la case supprimée', () {
    final fichiers = [
      File('web/index.html'),
      ...Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')),
      ...Directory('.')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.md')),
    ];
    final case_ = RegExp('Vérifier avant d.{0,2}envoyer');
    expect([
      for (final f in fichiers)
        if (case_.hasMatch(f.readAsStringSync())) f.path,
    ], isEmpty);
  });

  test('2 : un mot saisi pendant l\'envoi revient, et c\'est dit', () {
    final r = node('''
$dom
el('free-text').value = 'Mme Zelgof dort.';
let apercu = { id: 'a1', texte: 'Mme Zelgof dort.' }, revision = 0, motEnAttente = null;
const etats = [];
async function fetch(url) {
  if (url === '/api/process') {
    el('mot-masquer').value = 'Tassvaux';
    return { status: 200, json: async () => ({}) };
  }
  return { status: 200, json: async () => ({ apercuId: 'a2', entites: [],
    consigne: { entites: [] }, maskedText: '', entities: [] }) };
}
const setBusy = () => {}, setStatus = (m) => etats.push(m);
const renderResult = () => {}, renderApercu = () => {};
const renderApercuRisque = () => {}, afficheRefusDepot = () => {};
const optionDates = () => ({}), optionEtendu = () => ({});
const selectedLlm = () => null, fermeMenuMot = () => {};
const videColonnes = () => {}, remplitColonnes = () => {};
${fonction('montreEtape')}
${fonction('fermerApercu')}
${fonction('rendMotEnAttente')}
${fonction('demandeVerification')}
${fonction('ouvrirApercu')}
${fonction('envoyerApercu')}
(async () => {
  await envoyerApercu();
  const apres = { champ: el('mot-masquer').value, message: etats.at(-1) };
  await ouvrirApercu();
  console.log(JSON.stringify({ apres, revenu: el('mot-masquer').value }));
})();
''') as Map<String, Object?>;
    final apres = r['apres'] as Map<String, Object?>;
    // Le champ de l'aperçu fermé ne garde rien dans la page.
    expect(apres['champ'], '');
    expect(apres['message'], startsWith('Le mot resté dans « Mot à masquer »'));
    expect(apres['message'], isNot(contains('Tassvaux')));
    expect(r['revenu'], 'Tassvaux');
  });

  // Sonde de #2399 : « Annuler » ou une saisie pendant l'envoi ferme l'aperçu
  // avant la réponse ; et le mot d'un texte ne se rend pas sur un autre.
  test('2 : fermé pendant l\'envoi, le mot revient sur le même texte seulement',
      () {
    final r = node('''
$dom
let apercu = null, motEnAttente = null;
const montreEtape = () => {}, fermeMenuMot = () => {};
${fonction('fermerApercu')}
${fonction('rendMotEnAttente')}
const joue = (suite) => {
  apercu = { envoi: true, texte: 'Mme Zelgof dort.' };
  el('mot-masquer').value = 'Tassvaux';
  fermerApercu();
  rendMotEnAttente(suite);
  return el('mot-masquer').value;
};
console.log(JSON.stringify([
  joue('Mme Zelgof dort.'), joue('Compte rendu sans rapport.')]));
''');
    expect(r, ['Tassvaux', '']);
  });

  test('3 : l\'en-tête collé est opaque', () {
    final regle = RegExp(r'\n  \.entete \{[^}]*\}').firstMatch(html)![0]!;
    expect(regle, contains('position: sticky'));
    expect(regle, contains('background: #FAF1F3;'));
  });

  test('4 : « 3 • Masqué » n\'apparaît qu\'avec un résultat', () {
    expect(html,
        contains('<p class="jeton-etape" id="ia-jeton" hidden>3 • Masqué</p>'));
    final r = node('''
$dom
const direVide = () => {};
${fonction('videColonnes')}
el('ia-jeton').hidden = false;
videColonnes();
console.log(JSON.stringify(el('ia-jeton').hidden));
''');
    expect(r, isTrue);
    expect(fonction('remplitColonnes'),
        contains("getElementById('ia-jeton').hidden = false;"));
  });

  test('5 : le fil rouge ne dit plus « Rien n\'est encore masqué »', () {
    final fil = File('lib/src/fil_rouge.dart').readAsStringSync();
    expect(fil, isNot(contains('encore masqué')));
    expect(fil, contains('rien n\\\'est encore envoyé'));
  });
}
