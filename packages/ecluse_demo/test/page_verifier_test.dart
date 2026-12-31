import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1619 (§ 5 de `agent/specs/P2-1615.md`) : vérifier avant d'envoyer, sans
/// jamais retirer un masquage. Exécute les vraies fonctions de
/// `web/index.html` sous Node. Noms inventés.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    var debut = html.indexOf('async function $nom(');
    if (debut < 0) debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  Object? node(String script) {
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  final section = html.substring(html.indexOf('<section class="apercu"'),
      html.indexOf('<section class="reponse"'));

  test('la demande d\'envoi ne porte que des ajouts', () {
    final p = node('''
const apercu = { ajouts: [], ajoutsConsigne: [], decochees: new Set([0]) };
${fonction('decisionApercu')}
console.log(JSON.stringify(Object.keys(decisionApercu())));
''');
    expect(p, ['ajouts', 'ajoutsConsigne']);
    expect(html, isNot(contains('refusees')));
    // Sans retrait, l'avertissement de refus du serveur n'a plus d'objet.
    expect(html, isNot(matches(RegExp(r'data\.avertissement\b'))));
  });

  test('aucune commande ne retire un masquage', () {
    expect(html, isNot(contains("cb.type = 'checkbox'")));
    expect(section, isNot(contains('type="checkbox"')));
    for (final retrait in [
      'Décocher',
      'en clair aussi',
      "textContent = 'Retirer'",
      'Envoyer quand même',
    ]) {
      expect(html, isNot(contains(retrait)), reason: retrait);
    }
  });

  test('la phrase du mainteneur et les trois choix sont affichés', () {
    expect(section, contains('Touchez un mot pour le masquer.'));
    expect(section, contains('Un nom masqué reste masqué.'));
    for (final choix in [
      'Masquer comme une personne',
      'Masquer comme un lieu',
      'Laisser tel quel',
    ]) {
      expect(section, contains(choix));
    }
  });

  test('le bouton d\'envoi suit le texte', () {
    int place(String id) => section.indexOf('id="$id"');
    expect(place('apercu-envoyer'), greaterThan(place('apercu-texte')));
    expect(place('apercu-envoyer'), lessThan(place('apercu-consigne')));
    expect(place('apercu-envoyer'), lessThan(place('apercu-liste')));
  });

  test('le mot touché ou la sélection sont élargis aux mots entiers', () {
    const texte = 'Vu à l\'Orvasquet : Jean-Tassvaux, chambre 4.';
    final i = texte.indexOf('Tassvaux');
    final o = texte.indexOf('Orvasquet');
    final p = node('''
${fonction('motsEntiers')}
const t = ${jsonEncode(texte)};
console.log(JSON.stringify([
  motsEntiers(t, ${i + 3}, ${i + 3}),
  motsEntiers(t, ${o + 2}, ${o + 2}),
  motsEntiers(t, ${o + 4}, ${i + 2}),
  motsEntiers(t, ${texte.indexOf(':')}, ${texte.indexOf(':')}),
]));
''');
    expect(p, ['Jean-Tassvaux', 'Orvasquet', 'Orvasquet : Jean-Tassvaux', '']);
  });

  test('masqué partout, texte et consigne ; refus du serveur : tout revient',
      () {
    const texte = 'Orvasquet fermé. Retour à ORVASQUET lundi.';
    const consigne = 'Parle d\'Orvasquet.';
    Object? rejoue(bool accepte) => node('''
let apercu = { texte: ${jsonEncode(texte)}, consigne: ${jsonEncode(consigne)},
  entites: [], ajouts: [], entitesConsigne: [], ajoutsConsigne: [] };
function renderApercu() {}
function setStatus() {}
async function recalculerRisque() { return $accepte; }
${fonction('passagesDuMot')}
${fonction('masquerMot')}
masquerMot('Orvasquet', 'adresse').then(() => console.log(JSON.stringify(
  [apercu.ajouts.map((a) => [a.start, a.type]), apercu.ajoutsConsigne.length])));
''');
    expect(rejoue(true), [
      [
        [0, 'adresse'],
        [texte.indexOf('ORVASQUET'), 'adresse']
      ],
      1
    ]);
    expect(rejoue(false), [<Object>[], 0]);
  });

  // Sonde de P2-1619 : sur « M. Tassvaux absent » masqué comme un lieu, le
  // patronyme repartait en clair dans la consigne.
  test('aucun ajout ne recouvre une détection', () {
    const texte = 'M. Tassvaux absent. Tassvaux rappellera.';
    final p = node('''
${fonction('passagesDuMot')}
const a = { texte: ${jsonEncode(texte)}, consigne: 'Résume.',
  entites: [{ start: 0, end: 11 }, { start: 20, end: 28 }], ajouts: [],
  entitesConsigne: [], ajoutsConsigne: [] };
console.log(JSON.stringify(
  passagesDuMot(a, 'M. Tassvaux absent').map((x) => [x.start, x.end])));
''');
    expect(p, [
      [12, 18]
    ]);
  });

  test('« personne » masque comme un nom, « lieu » comme une adresse', () {
    expect(
        html,
        contains("getElementById('menu-personne')"
            ".addEventListener('click', () => masqueMotChoisi('nom'))"));
    expect(
        html,
        contains("getElementById('menu-lieu')"
            ".addEventListener('click', () => masqueMotChoisi('adresse'))"));
  });

  test('le menu est vidé à la fermeture de l\'aperçu', () {
    expect(fonction('fermerApercu'), contains('fermeMenuMot()'));
    expect(fonction('fermeMenuMot'), contains("textContent = ''"));
  });
}
