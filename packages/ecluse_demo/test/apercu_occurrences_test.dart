import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1397 (tâche T2 de `agent/specs/P2-1373.md`) : un ajout ne valait que
/// pour l'occurrence sélectionnée, un refus laissait les autres cochées sans
/// le dire. Exécute les vraies fonctions de `web/index.html` sous Node. Noms
/// inventés.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  Object? evalue(String appel, Map<String, Object?> etat) {
    final script = '''
${fonction('positionsDuMot')}
${fonction('propositionsAjout')}
${fonction('propositionsRefus')}
const a = ${jsonEncode(etat)};
a.decochees = new Set(a.decochees);
console.log(JSON.stringify($appel));
''';
    final r = Process.runSync('node', ['-e', script]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return jsonDecode(r.stdout as String);
  }

  Map<String, Object?> ajout(String dans, String mot, [int depuis = 0]) {
    final i = dans.indexOf(mot, depuis);
    return {'start': i, 'end': i + mot.length, 'type': 'nom'};
  }

  Map<String, Object?> entite(int id, String dans, String mot, [int n = 0]) => {
        ...ajout(dans, mot, n),
        'id': id,
        'value': mot,
        'refusable': true,
      };

  Map<String, Object?> etat(
    String texte, {
    String consigne = 'Résume.',
    List<Object> entites = const [],
    List<Object> ajouts = const [],
    List<Object> entitesConsigne = const [],
    List<Object> ajoutsConsigne = const [],
    List<int> decochees = const [],
  }) =>
      {
        'texte': texte,
        'consigne': consigne,
        'entites': entites,
        'ajouts': ajouts,
        'entitesConsigne': entitesConsigne,
        'ajoutsConsigne': ajoutsConsigne,
        'decochees': decochees,
      };

  List<int> debuts(Object? p) => [
        for (final x in ((p as List).single as Map)['passages'] as List)
          (x as Map)['start'] as int
      ];

  const texte = 'Voisin Tassvaux absent. Rappeler Tassvaux lundi. Tassvauxin.';

  test('essai C : après un ajout, l\'autre occurrence du mot entier', () {
    final p = evalue('propositionsAjout(a)',
        etat(texte, ajouts: [ajout(texte, 'Tassvaux')]));
    expect(debuts(p), [texte.indexOf('Tassvaux', 10)]);
  });

  test('un ajout d\'un côté propose l\'occurrence de l\'autre', () {
    const consigne = 'Écris au voisin TASSVAUX.';
    const t = 'Voisin Tassvaux absent.';
    expect(
        debuts(evalue('propositionsAjout(a)',
            etat(t, consigne: consigne, ajouts: [ajout(t, 'Tassvaux')]))),
        [consigne.indexOf('TASSVAUX')]);
    expect(
        debuts(evalue(
            'propositionsAjout(a)',
            etat(t,
                consigne: consigne,
                ajoutsConsigne: [ajout(consigne, 'TASSVAUX')]))),
        [t.indexOf('Tassvaux')]);
  });

  test('rien à proposer : déjà masqué, ou refusé par l\'utilisateur', () {
    final second = texte.indexOf('Tassvaux', 10);
    for (final decochees in [
      <int>[],
      [0]
    ]) {
      expect(
          evalue(
              'propositionsAjout(a)',
              etat(texte,
                  entites: [entite(0, texte, 'Tassvaux', second)],
                  ajouts: [ajout(texte, 'Tassvaux')],
                  decochees: decochees)),
          isEmpty);
    }
  });

  const deux = 'Mme Quorvaux est là. Quorvaux dort.';

  test('essai D : après un refus, les occurrences restées masquées', () {
    final p = evalue(
        'propositionsRefus(a)',
        etat(deux, entites: [
          entite(0, deux, 'Mme Quorvaux'),
          entite(1, deux, 'Quorvaux', 10),
        ], decochees: [
          0
        ]));
    expect(p, [
      {
        'mot': 'Mme Quorvaux',
        'ids': [1],
        'consigne': 0
      }
    ]);
  });

  test('deux refus du même nom font une seule ligne', () {
    const consigne = 'Parle de Mme Quorvaux.';
    final p = evalue(
        'propositionsRefus(a)',
        etat(deux, consigne: consigne, entites: [
          entite(0, deux, 'Mme Quorvaux'),
          entite(1, deux, 'Quorvaux', 10),
        ], entitesConsigne: [
          entite(0, consigne, 'Mme Quorvaux')
        ], decochees: [
          0,
          1
        ]));
    expect(p, [
      {'mot': 'Mme Quorvaux', 'ids': <int>[], 'consigne': 1}
    ]);
  });

  test('sans refus, ou pour un autre nom : aucune proposition', () {
    final entites = [
      entite(0, deux, 'Mme Quorvaux'),
      entite(1, deux, 'dort'),
    ];
    expect(
        evalue('propositionsRefus(a)', etat(deux, entites: entites)), isEmpty);
    expect(
        evalue('propositionsRefus(a)',
            etat(deux, entites: entites, decochees: [1])),
        isEmpty);
  });

  test('la zone des propositions est vidée à la fermeture', () {
    expect(fonction('fermerApercu'),
        contains("'apercu-occurrences').replaceChildren()"));
  });
}
