import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-671 (constat K de P2-666) : l'aperçu remplit `#apercu-texte` (le texte
/// d'origine, avec les valeurs détectées) et `#apercu-liste`. Masquer la
/// section (`hidden`) ne vide pas son DOM : une valeur y resterait lisible
/// par une extension de navigateur ou un « enregistrer la page ». Ce test
/// exécute la vraie fonction `fermerApercu` de `web/index.html` sous Node,
/// avec un DOM simulé minimal (aucune dépendance), et vérifie que les deux
/// zones sont vides après chaque chemin de fermeture.
void main() {
  final html = File('web/index.html').readAsStringSync();

  /// Corps complet d'une fonction nommée du script de la page.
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

  /// Exécute [appel] après avoir rempli les deux zones d'une valeur témoin ;
  /// renvoie l'état des zones après coup.
  Map<String, Object?> executer(String appel) {
    final script = '''
const zones = {};
function el(id) {
  return zones[id] ??= {
    id, hidden: false, textContent: '', innerHTML: '',
    children: [],
    replaceChildren(...n) { this.children = n; this.innerHTML = ''; this.textContent = ''; },
  };
}
const document = { getElementById: el };
let apercu = { texte: 'VALEUR_TEMOIN' };
let motChoisi = 'VALEUR_TEMOIN';
${fonction('fermeMenuMot')}
${fonction('fermerApercu')}
function setStatus() {}
function montreEtape() {}
const texte = el('apercu-texte');
const liste = el('apercu-liste');
el('menu-mot-titre').textContent = 'VALEUR_TEMOIN';
texte.innerHTML = '<mark>VALEUR_TEMOIN</mark>';
texte.textContent = 'VALEUR_TEMOIN';
texte.children = [{ textContent: 'VALEUR_TEMOIN' }];
liste.innerHTML = '<li>VALEUR_TEMOIN</li>';
liste.textContent = 'VALEUR_TEMOIN';
liste.children = [{ textContent: 'VALEUR_TEMOIN' }];
$appel;
console.log(JSON.stringify({
  texte: [texte.innerHTML, texte.textContent, texte.children.length],
  liste: [liste.innerHTML, liste.textContent, liste.children.length],
  masque: el('apercu').hidden, apercuNul: apercu === null,
  menu: [el('menu-mot-titre').textContent, el('menu-mot').hidden, motChoisi],
}));
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: 'node a échoué : ${r.stderr}');
    return jsonDecode(r.stdout as String) as Map<String, Object?>;
  }

  void zonesVides(Map<String, Object?> e) {
    expect(e['texte'], ['', '', 0]);
    expect(e['liste'], ['', '', 0]);
    expect(e['masque'], isTrue);
    expect(e['apercuNul'], isTrue);
    expect(e['menu'], ['', true, '']);
  }

  test('fermerApercu vide les deux zones et masque la section', () {
    zonesVides(executer('fermerApercu()'));
  });

  test('annulation : le bouton appelle fermerApercu', () {
    expect(
        html,
        contains(
            "getElementById('apercu-annuler').addEventListener('click', fermerApercu)"));
  });

  test('envoi : l\'aperçu est fermé avant d\'afficher le résultat', () {
    final envoi = fonction('envoyerApercu');
    final f = envoi.indexOf('fermerApercu()');
    expect(f, isNonNegative);
    expect(f, lessThan(envoi.indexOf('renderResult(')));
  });
}
