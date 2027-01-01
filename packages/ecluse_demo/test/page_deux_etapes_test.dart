import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1718 : « Vérifier ce qui part », puis « Ouvrir la porte vers l'IA ».
/// Exécute sous Node les vraies fonctions de `web/index.html`. Noms inventés.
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

  /// DOM minimal : un objet par identifiant.
  const dom = '''
const zones = {};
function el(id) {
  return zones[id] ??= { hidden: false, textContent: '', value: '',
    parentElement: { hidden: false }, focus() {} };
}
const document = { getElementById: el };
''';

  /// Joue la première étape ; [pendant] s'exécute avant la réponse.
  Map<String, Object?> verifie([String pendant = '']) => node('''
$dom
el('free-text').value = 'Mme Zelgof dort.';
el('instruction').value = 'Résume.';
el('etape-envoi').hidden = true;
const appels = [], remplies = [];
let apercu = null, revision = 0;
async function fetch(url) {
  appels.push(url);
  $pendant
  return { status: 200, json: async () => ({ apercuId: 'a1', entites: [],
    consigne: { entites: [] }, maskedText: '[NOM_1] dort.', entities: [] }) };
}
const setBusy = () => {}, setStatus = () => {}, renderApercu = () => {};
const renderApercuRisque = () => {}, afficheRefusDepot = () => {};
const optionDates = () => ({}), optionEtendu = () => ({});
const fermeMenuMot = () => {};
const videColonnes = () => { remplies.length = 0; };
const remplitColonnes = (d) => remplies.push(d.maskedText);
function fermerApercu() { apercu = null; }
${fonction('montreEtape')}
${fonction('revientAuDebut')}
${fonction('demandeVerification')}
${fonction('ouvrirApercu')}
ouvrirApercu().then(() => console.log(JSON.stringify({
  appels, remplies, envoi: !el('etape-envoi').hidden,
  verification: !el('send-btn').parentElement.hidden })));
''') as Map<String, Object?>;

  test('au chargement, seul « Vérifier ce qui part » se voit', () {
    expect(html, contains('>Vérifier ce qui part</button>'));
    expect(html, contains('<span class="au-bouton" id="etape-envoi" hidden>'));
    expect(html, contains('>Ouvrir la porte vers l\'IA</button>'));
    expect(html, contains('.au-bouton[hidden] { display: none; }'));
  });

  test('vérifier remplit les cartes et n\'appelle jamais /api/process', () {
    expect(verifie(), {
      'appels': ['/api/apercu'],
      'remplies': ['[NOM_1] dort.'],
      'envoi': true,
      'verification': false,
    });
  });

  test('changé pendant l\'analyse : ni cartes ni seconde étape', () {
    expect(verifie("revientAuDebut('x');"), {
      'appels': ['/api/apercu'],
      'remplies': <Object>[],
      'envoi': false,
      'verification': true,
    });
  });

  test('texte, demande, liste et options ramènent à la première étape', () {
    for (final motif in [
      r"'free-text'\)\.addEventListener\('input'",
      r"'instruction'\)\.addEventListener\('input'",
      r"'dates-toggle'\)\.addEventListener\('change'",
      r"'etendu-' \+ f\)\.addEventListener\('change'",
    ]) {
      final debut = RegExp(motif).firstMatch(html)!.start;
      expect(html.substring(debut, html.indexOf('\n  }', debut)),
          contains('revientAuDebut('),
          reason: motif);
    }
    expect(fonction('listeModifiee'), contains('revientAuDebut('));
    expect(
        fonction('invalideApercuTexteRemplace'), contains('revientAuDebut('));
    expect(fonction('revientAuDebut'), contains('videColonnes()'));
  });

  test('les cartes restent à l\'envoi', () {
    expect(
        html,
        contains("getElementById('send-btn').addEventListener('click', "
            'videColonnes)'));
    expect(
        html,
        isNot(contains("getElementById('apercu-envoyer')"
            ".addEventListener('click', videColonnes)")));
  });

  test('la case « Vérifier avant d\'envoyer » a disparu', () {
    for (final reste in ['verif-toggle', 'ecluse.verifier']) {
      expect(html, isNot(contains(reste)), reason: reste);
    }
  });

  test('avec un texte, la carte ne dit plus « écrivez ou déposez »', () {
    final p = node('''
$dom
${fonction('direVide')}
el('free-text').value = 'Mme Zelgof dort.';
direVide();
const avec = el('sas-vide').textContent;
el('free-text').value = '';
direVide();
console.log(JSON.stringify([avec, el('sas-vide').textContent]));
''');
    expect(p, [
      'Appuyez sur « Vérifier ce qui part ».',
      'Rien encore : écrivez ou déposez un texte.',
    ]);
  });
}
