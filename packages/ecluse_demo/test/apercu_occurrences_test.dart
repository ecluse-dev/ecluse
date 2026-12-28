import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// P2-1397, repris par P2-1619 : un mot masqué à la main l'est partout, texte
/// et consigne. La page ne propose plus rien qui repasse un passage en clair.
/// Exécute les vraies fonctions de `web/index.html` sous Node. Noms inventés.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String fonction(String nom) {
    final debut = html.indexOf('function $nom(');
    expect(debut, isNonNegative, reason: 'fonction $nom absente');
    return html.substring(debut, html.indexOf('\n  }', debut) + 4);
  }

  /// Débuts des passages que le mot [mot] masquerait dans [etat].
  Object? debuts(String mot, Map<String, Object?> etat) {
    final script = '''
${fonction('passagesDuMot')}
const a = ${jsonEncode(etat)};
console.log(JSON.stringify(passagesDuMot(a, ${jsonEncode(mot)}).map((x) => x.start)));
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
  }) =>
      {
        'texte': texte,
        'consigne': consigne,
        'entites': entites,
        'ajouts': ajouts,
        'entitesConsigne': entitesConsigne,
        'ajoutsConsigne': ajoutsConsigne,
      };

  const texte = 'Voisin Tassvaux absent. Rappeler Tassvaux lundi. Tassvauxin.';

  test('chaque occurrence du mot entier, sans tenir compte de la casse', () {
    const consigne = 'Écris au voisin TASSVAUX.';
    expect(debuts('Tassvaux', etat(texte, consigne: consigne)), [
      texte.indexOf('Tassvaux'),
      texte.indexOf('Tassvaux', 10),
      consigne.indexOf('TASSVAUX'),
    ]);
  });

  test('un passage déjà masqué est laissé tel quel', () {
    final second = texte.indexOf('Tassvaux', 10);
    expect(
        debuts(
            'Tassvaux',
            etat(texte,
                entites: [entite(0, texte, 'Tassvaux', second)],
                ajouts: [ajout(texte, 'Tassvaux')])),
        isEmpty);
  });

  const deux = 'Mme Quorvaux est là.';

  test('une sélection plus large qu\'une détection la recouvre', () {
    expect(
        debuts(
            'Mme Quorvaux', etat(deux, entites: [entite(0, deux, 'Quorvaux')])),
        [0]);
  });

  test('une sélection à cheval sur une détection ne la défait pas', () {
    expect(
        debuts('Quorvaux est',
            etat(deux, entites: [entite(0, deux, 'Mme Quorvaux')])),
        isEmpty);
  });
}
