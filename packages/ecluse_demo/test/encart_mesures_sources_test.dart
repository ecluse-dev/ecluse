import 'dart:io';

import 'package:test/test.dart';

/// P2-710 : chaque chiffre de la section « Ce que disent les mesures » doit
/// se retrouver dans sa source versionnée. La mesure P2-709 a montré que la
/// page citait encore 397 entités, « 16 documents sur 480 » et un « 3,98 % »
/// sans source alors que `bench/COMPARATIF.md` publie 383 entités et 11/480.
/// Le test lit la page telle que livrée et la source telle que versionnée :
/// il échoue dès que l'un des deux change sans l'autre.
///
/// Sources : `bench/COMPARATIF.md` pour la couverture et les masquages à
/// tort ; `agent/specs/P2-317.md` (l'article de benchmark, partie 1) pour le
/// corpus de 200 000 documents d'identifiants, que `COMPARATIF.md` ne porte
/// pas.
void main() {
  final html = File('web/index.html').readAsStringSync();
  final comparatif = File('../../bench/COMPARATIF.md').readAsStringSync();
  final article = File('../../agent/specs/P2-317.md').readAsStringSync();

  String bloc(String id) {
    final debut = html.indexOf('id="$id"');
    expect(debut, greaterThan(0), reason: id);
    return html.substring(debut, html.indexOf('</figure>', debut));
  }

  String texte(String b) => b
      .replaceAll(RegExp(r'<[^>]+>'), ' ')
      .replaceAll('\u00a0', ' ')
      .replaceAll(RegExp(r'\s+'), ' ');

  // Les nombres de la source s'écrivent aussi avec une espace insécable.
  String normalise(String s) =>
      s.replaceAll('\u00a0', ' ').replaceAll('\u202f', ' ');

  final pourcent = RegExp(r'\d+(?:,\d+)? ?%');
  final compte = RegExp(r'\d+(?: \d{3})* (?:documents|entités|identifiants)');

  /// Tout pourcentage et tout compte cité dans [id] se retrouve dans [source].
  void chiffresDansLaSource(String id, String source) {
    final t = texte(bloc(id));
    final src = normalise(source);
    for (final m in pourcent.allMatches(t)) {
      final nombre = m.group(0)!.replaceAll(' ', '');
      final chiffre = nombre.substring(0, nombre.length - 1);
      expect(src, anyOf(contains('$chiffre %'), contains('$chiffre%')),
          reason: '$id : « ${m.group(0)} » absent de la source');
    }
    for (final m in compte.allMatches(t)) {
      final nombre = m.group(0)!.split(' ').first == ''
          ? m.group(0)!
          : m
              .group(0)!
              .replaceFirst(RegExp(r' (documents|entités|identifiants)$'), '');
      expect(src, contains(nombre),
          reason: '$id : « ${m.group(0)} » absent de la source');
    }
  }

  test('couverture : chiffres et comptes de COMPARATIF.md', () {
    chiffresDansLaSource('mesure-couverture', comparatif);
  });

  test('masqués à tort : chiffres et comptes de COMPARATIF.md', () {
    chiffresDansLaSource('mesure-a-tort', comparatif);
  });

  test('identifiants : chiffres et comptes de l\'article (P2-317)', () {
    chiffresDansLaSource('mesure-identifiants', article);
  });

  test('couverture : chaque barre est la cellule de son outil', () {
    final ligne = comparatif
        .split('\n')
        .firstWhere((l) => l.startsWith('| **Toutes entités**'));
    final cellules =
        ligne.split('|').map((c) => c.replaceAll('*', '').trim()).toList();
    // Cellule 0 vide (avant le premier « | ») : 1 libellé, 2 Écluse,
    // 4 Presidio défaut, 5 Presidio fr, 6 spaCy, 7 EDS.
    final attendu = {
      'Écluse': cellules[2],
      'Presidio, par défaut': cellules[4],
      'Presidio, en français': cellules[5],
      'spaCy, français seul': cellules[6],
      'EDS-Pseudo (règles)': cellules[7],
    };
    _verifieBarres(bloc('mesure-couverture'), attendu);
  });

  test('masqués à tort : chaque barre est la cellule de son outil', () {
    final ligne = comparatif
        .split('\n')
        .firstWhere((l) => l.startsWith('| Documents masqués à tort'));
    final cellules = ligne.split('|').map((c) => c.trim()).toList();
    final attendu = {
      'Écluse': cellules[2],
      'Presidio, par défaut': cellules[4],
      'Presidio, en français': cellules[5],
      'spaCy, français seul': cellules[6],
      'EDS-Pseudo (règles)': cellules[7],
    };
    _verifieBarres(bloc('mesure-a-tort'), attendu);
  });

  test('aucun chiffre sans source : le « 3,98 % » est retiré', () {
    expect(html, isNot(contains('3,98')));
  });
}

/// Pour chaque outil, la valeur de la barre est le pourcentage de la cellule
/// de COMPARATIF.md (« 206/383 (54 %) » → 54 %).
void _verifieBarres(String bloc, Map<String, String> cellulesParOutil) {
  for (final e in cellulesParOutil.entries) {
    final p = RegExp(r'\((\d+) %\)').firstMatch(e.value)!.group(1);
    final re = RegExp(
        '<span>${RegExp.escape(e.key)}</span>.*?class="valeur">(\\d+) %<');
    final m = re.firstMatch(bloc);
    expect(m, isNotNull, reason: e.key);
    expect(m!.group(1), p, reason: '${e.key} : ${e.value}');
  }
}
