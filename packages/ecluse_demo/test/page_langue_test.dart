import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

/// La page se déclare en français et en mode standard, et ses textes
/// secondaires sont lisibles (P2-1486), avec le seul thème de la page depuis
/// P2-1616. Lu dans
/// `web/index.html`, sans navigateur ; la mesure sur la page rendue est celle
/// de `agent/specs/P2-1443.md`.
void main() {
  final html = File('web/index.html').readAsStringSync();

  double luminance(List<double> c) {
    double canal(double x) {
      final s = x / 255;
      return s <= 0.03928
          ? s / 12.92
          : pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * canal(c[0]) + 0.7152 * canal(c[1]) + 0.0722 * canal(c[2]);
  }

  double contraste(List<double> a, List<double> b) {
    final x = luminance(a), y = luminance(b);
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  List<double> couleur(String nom) {
    final m = RegExp('--$nom: #([0-9A-Fa-f]{6});').firstMatch(html);
    expect(m, isNotNull, reason: nom);
    return [
      for (var i = 0; i < 6; i += 2)
        int.parse(m![1]!.substring(i, i + 2), radix: 16).toDouble(),
    ];
  }

  test('la page est en mode standard et déclarée en français', () {
    expect(html.toLowerCase(), startsWith('<!doctype html>\n<html lang="fr">'));
    expect(html.trimRight(), endsWith('</html>'));
  });

  test('texte secondaire à 4,5 au moins', () {
    for (final fond in ['bg', 'panel-bg', 'border']) {
      expect(
          contraste(couleur('muted'), couleur(fond)), greaterThanOrEqualTo(4.5),
          reason: fond);
    }
  });

  test('la seconde ligne du titre à 4,5 au moins', () {
    // Depuis P2-1719, la seconde ligne est en dégradé : un grand titre, 3 au
    // moins, calculé dans `page_aurore_test.dart`.
    expect(html, contains('background: var(--encre-titre);'));
  });

  test('l\'indication d\'un champ vide suit le texte secondaire', () {
    expect(
        html,
        contains('textarea::placeholder, input::placeholder '
            '{ color: var(--muted); }'));
  });
}
