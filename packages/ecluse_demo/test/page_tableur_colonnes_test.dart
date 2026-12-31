import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-843 (défauts 2 et 3 de P2-832) : un tableur arrive sous forme de texte à
/// tabulations. Sans chasse fixe ni `tab-size`, les colonnes paraissent
/// collées ; et un même suffixe de jeton se lit « même personne » alors que
/// c'est un compteur par type. La vraie fonction `ajusteColonnes` de la page
/// est exécutée sous Node avec des éléments simulés.
void main() {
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

  /// Applique `ajusteColonnes` à un élément portant [texte].
  Map<String, Object?> ajuster(String texte, {required bool tableur}) {
    final script = '''
let texteDeTableur = $tableur;
${fonction('ajusteColonnes')}
const classes = new Set(['tableur']);
const el = {
  textContent: ${jsonEncode(texte)}, style: { tabSize: '99' },
  classList: { toggle(c, oui) { oui ? classes.add(c) : classes.delete(c); } },
};
ajusteColonnes(el);
console.log(JSON.stringify({ tableur: classes.has('tableur'), tab: el.style.tabSize }));
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, Object?>;
  }

  test('tableur : tab-size dépasse la plus longue case suivie d\'une autre',
      () {
    // Case la plus longue avant une tabulation : 15 caractères ; la dernière
    // case d'une ligne ne compte pas.
    const texte = 'Feuille 1 :\nNom\tService\tNote\n'
        'Rosalie Perrot \tAtelier\tune très longue remarque finale sans suite';
    expect(ajuster(texte, tableur: true), {'tableur': true, 'tab': '17'});
  });

  test('tableur : une case démesurée ne pousse pas tab-size au-delà de 48', () {
    expect(ajuster('${'x' * 200}\ty', tableur: true)['tab'], '48');
  });

  test('hors tableur, ou sans tabulation : rien n\'est changé', () {
    const rien = {'tableur': false, 'tab': ''};
    expect(ajuster('a\tb', tableur: false), rien);
    // Une synthèse en prose doit continuer à revenir à la ligne.
    expect(ajuster('Une réponse en prose.', tableur: true), rien);
  });

  test('style : chasse fixe, pas de repli, pas de marge sur les surlignages',
      () {
    final regle = RegExp(r'\n  \.tableur \{([^}]*)\}').firstMatch(html);
    expect(regle, isNotNull);
    expect(regle!.group(1), contains('monospace'));
    expect(regle.group(1), contains('white-space: pre;'));
    expect(regle.group(1), contains('overflow: auto'));
    expect(html, contains(RegExp(r'\.tableur mark \{\s*padding: 0;')));
  });

  test('les quatre panneaux, l\'aperçu et la zone de texte sont ajustés', () {
    expect(fonction('setPanel'), contains('ajusteColonnes(el)'));
    expect(fonction('renderApercu'), contains('ajusteColonnes('));
    expect(fonction('ingestFile'), contains("data.format === 'xlsx'"));
    expect(fonction('ingestFile'), contains("data.format === 'ods'"));
    expect(fonction('effaceIngestion'), contains('texteDeTableur = false'));
  });

  test('sous le panneau 2 : le suffixe d\'un jeton n\'est pas une personne',
      () {
    // P2-1621 : le panneau 2 est dans la section « Pour les développeurs ».
    final debut = html.indexOf('id="panel-masked"');
    final panneau = html.substring(debut, html.indexOf('</section>', debut));
    expect(panneau, contains('compteur par type'));
    expect(panneau, contains('pas un numéro de personne'));
  });
}
