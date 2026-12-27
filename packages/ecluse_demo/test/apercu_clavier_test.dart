import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1398 (tâche T3 de `agent/specs/P2-1373.md`) : aperçu au clavier, case
/// « Vérifier » retenue. Exécute les vraies fonctions de `web/index.html` sous
/// Node. Noms inventés.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  Object? node(String script) {
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  test('le mot tapé désigne chaque occurrence non masquée, texte et consigne',
      () {
    const texte = 'Voisin Tassvaux absent. Rappeler TASSVAUX. Tassvauxin.';
    const consigne = 'Écris au voisin Tassvaux.';
    final p = node('''
${fonction('passagesDuMot')}
const a = { texte: ${jsonEncode(texte)}, consigne: ${jsonEncode(consigne)},
  entites: [], ajouts: [], entitesConsigne: [], ajoutsConsigne: [],
  decochees: new Set() };
console.log(JSON.stringify(passagesDuMot(a, 'tassvaux').map((x) => x.start)));
''');
    expect(p, [
      texte.indexOf('Tassvaux'),
      texte.indexOf('TASSVAUX'),
      consigne.indexOf('Tassvaux'),
    ]);
  });

  test('déjà masqué : rien ; décoché : le mot tapé le remasque', () {
    final p = node('''
${fonction('passagesDuMot')}
const a = { texte: 'Quorvaux dort.', consigne: 'Résume.',
  entites: [{ id: 0, start: 0, end: 8 }], ajouts: [], entitesConsigne: [],
  ajoutsConsigne: [], decochees: new Set() };
const avant = passagesDuMot(a, 'Quorvaux').length;
a.decochees.add(0);
console.log(JSON.stringify([avant, passagesDuMot(a, 'Quorvaux').length]));
''');
    expect(p, [0, 1]);
  });

  test('la case « Vérifier » : un booléen seulement, décochée par défaut', () {
    Object? rejoue(String stockage) => node('''
const CLE_VERIFIER = 'ecluse.verifier';
const coche = { checked: false };
const document = { getElementById: () => coche };
$stockage
function majLibelleEnvoi() {}
${fonction('retientVerifier')}
${fonction('rappelleVerifier')}
rappelleVerifier();
const parDefaut = coche.checked;
coche.checked = true;
retientVerifier();
coche.checked = false;
rappelleVerifier();
console.log(JSON.stringify([parDefaut, coche.checked, typeof m === 'undefined' ? null : m]));
''');
    expect(
        rejoue('const m = {}; const localStorage = { '
            'setItem: (k, v) => { m[k] = v; }, getItem: (k) => m[k] ?? null };'),
        [
          false,
          true,
          {'ecluse.verifier': '1'}
        ]);
    // Stockage refusé : aucune erreur, la case reste telle quelle.
    expect(
        rejoue('const localStorage = { setItem() { throw new Error(); }, '
            'getItem() { throw new Error(); } };'),
        [false, false, null]);
  });

  test('l\'aperçu prend le focus, et le champ est vidé à la fermeture', () {
    expect(html, contains('<h2 id="apercu-titre" tabindex="-1">'));
    expect(fonction('ouvrirApercu'),
        contains("getElementById('apercu-titre').focus()"));
    expect(fonction('fermerApercu'), contains("'mot-masquer').value = ''"));
  });
}
