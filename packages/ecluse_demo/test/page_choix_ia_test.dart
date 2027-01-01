import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1620 (§ 5 de `agent/specs/P2-1615.md`) : « Quelle IA répond ? » en trois
/// lignes au plus, à la place de la molette, et les exemples de « Masquer en
/// plus ». Exécute les vraies fonctions de `web/index.html` sous Node.
void main() {
  final html = File('web/index.html').readAsStringSync();

  /// Le bloc du choix de l'IA, tel qu'écrit dans la page.
  String bloc() => html.substring(html.indexOf('  let iaChoix = [];'),
      html.indexOf('// ===== Écran Paramètres'));

  Map<String, dynamic> page(List<Map<String, Object>> ia,
      {String? defaut, bool parametrable = true}) {
    final script = '''
const el = (tag) => ({ tag, children: [], hidden: false,
  set textContent(v) { this._t = v; this.children = []; },
  get textContent() {
    return [this._t, ...this.children.map((c) => c.textContent)]
      .filter(Boolean).join('|'); },
  append(...c) { this.children.push(...c); },
  appendChild(c) { this.children.push(c); },
  replaceChildren() { this.children = []; },
  addEventListener(type, f) { this['on' + type] = f; } });
const ids = { 'ia-lignes': el('div'), 'settings-btn': el('button') };
const document = { getElementById: (i) => ids[i], createElement: el };
const setStatus = () => {};
const reponses = {
  '/api/ia': ${jsonEncode({'ia': ia})},
  '/api/llms': ${jsonEncode({'default': defaut, 'parametrable': parametrable})},
};
const fetch = async (r) => ({ json: async () => reponses[r] });
${bloc()}
(async () => {
  await loadLlms(false);
  const lignes = ids['ia-lignes'].children;
  const avant = selectedLlm();
  const dernier = lignes[lignes.length - 1];
  if (dernier && dernier.tag === 'label') dernier.children[0].onchange();
  console.log(JSON.stringify({
    lignes: lignes.map((l) => l.textContent),
    coche: lignes.filter((l) => l.tag === 'label')
      .map((l) => l.children[0].checked),
    avant, apres: selectedLlm(),
    parametres: !ids['settings-btn'].hidden,
  }));
})();
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, dynamic>;
  }

  Map<String, Object> entree(String genre, String libelle, String llm) =>
      {'genre': genre, 'libelle': libelle, 'disponible': true, 'llm': llm};

  test('la molette a disparu', () {
    expect(html, isNot(contains('dial-')));
    expect(html, isNot(contains('id="dial"')));
    expect(html, isNot(contains('molette')));
    expect(html, isNot(contains('LLM cible')));
    expect(html, contains('Quelle IA répond ?'));
    expect(html,
        contains('Quel que soit votre choix, les noms restent sur ce poste.'));
  });

  test('une ligne par IA annoncée, avec sa précision ; la présélection cochée',
      () {
    final p = page([
      entree('poste', 'Une IA sur ce poste', 'a'),
      entree('en-ligne', 'Une IA en ligne : Claude', 'b'),
    ], defaut: 'b');
    expect(p['lignes'], [
      'Une IA sur ce poste|Rien ne sort de cette machine.',
      'Une IA en ligne : Claude|Seul le texte masqué lui est envoyé.',
    ]);
    expect(p['coche'], [false, true]);
    expect(p['avant'], {'id': 'b'});
    expect(p['parametres'], isTrue);
  });

  test('répétition : la seule réponse simulée, sans écran Paramètres', () {
    final p = page([entree('simulee', 'Réponse simulée', 'repetition')],
        parametrable: false);
    expect(p['lignes'],
        ['Réponse simulée|Pour essayer. Rien ne part sur Internet.']);
    expect(p['parametres'], isFalse);
  });

  test('le choix d\'une ligne change l\'IA envoyée au serveur', () {
    final p = page([
      entree('poste', 'Une IA sur ce poste', 'a'),
      entree('en-ligne', 'Une IA en ligne : Claude', 'b'),
    ], defaut: 'a');
    expect(p['avant'], {'id': 'a'});
    expect(p['apres'], {'id': 'b'});
  });

  test('rien d\'annoncé : aucune ligne, les paramètres restent atteignables',
      () {
    final p = page([]);
    expect((p['lignes'] as List).single, contains('Aucune IA utilisable'));
    expect(p['avant'], isNull);
    expect(p['parametres'], isTrue);
  });

  test('« Masquer en plus » : les deux exemples sont vrais', () async {
    expect(html, contains('Exemple : « 12 mars » devient « Date 1 ».'));
    expect(html, contains('Exemple : « à Besançon » devient « à Commune 1 ».'));
    expect(
        html,
        contains('Plus vous masquez, moins l\'IA a de contexte pour '
            'répondre.'));
    const texte = 'La visite a lieu le 12 mars. Il habite à Besançon.';
    final r = await Ecluse.redact(texte,
        etendu: {FamilleEtendue.dates, FamilleEtendue.communes});
    expect(r.maskedText, isNot(contains('12 mars')));
    expect(r.maskedText, isNot(contains('Besançon')));
    // La réserve écrite sous la case : un jour en lettres reste lisible.
    final lettres = await Ecluse.redact('La visite a lieu le douze mars.',
        etendu: {FamilleEtendue.dates});
    expect(lettres.maskedText, contains('douze mars'));
  });
}
