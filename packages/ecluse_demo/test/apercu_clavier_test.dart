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
  entites: [], ajouts: [], entitesConsigne: [], ajoutsConsigne: [] };
console.log(JSON.stringify(passagesDuMot(a, 'tassvaux').map((x) => x.start)));
''');
    expect(p, [
      texte.indexOf('Tassvaux'),
      texte.indexOf('TASSVAUX'),
      consigne.indexOf('Tassvaux'),
    ]);
  });

  test('déjà masqué : rien à ajouter', () {
    final p = node('''
${fonction('passagesDuMot')}
const a = { texte: 'Quorvaux dort.', consigne: 'Résume.',
  entites: [{ id: 0, start: 0, end: 8 }], ajouts: [], entitesConsigne: [],
  ajoutsConsigne: [] };
console.log(JSON.stringify(passagesDuMot(a, 'Quorvaux').length));
''');
    expect(p, 0);
  });

  test('l\'aperçu prend le focus, et le champ est vidé à la fermeture', () {
    expect(html, contains('<h2 id="apercu-titre" tabindex="-1">'));
    expect(fonction('ouvrirApercu'),
        contains("getElementById('apercu-titre').focus()"));
    expect(fonction('fermerApercu'), contains("'mot-masquer').value = ''"));
  });
}
