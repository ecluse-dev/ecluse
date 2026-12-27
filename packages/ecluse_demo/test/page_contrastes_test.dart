import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

/// Compte, refus de dépôt et boutons survolés restent lisibles dans les deux
/// thèmes (P2-1484). Calculé depuis les variables de `web/index.html`, sans
/// navigateur ; la mesure sur la page rendue est celle de
/// `agent/specs/P2-1443.md`.
void main() {
  final html = File('web/index.html').readAsStringSync();
  final sombre = html.indexOf('@media (prefers-color-scheme: dark)');
  final finSombre = html.indexOf('* { box-sizing', sombre);
  final declarations = RegExp(r'(--[a-z0-9-]+):\s*([^;]+);');

  Map<String, String> lis(String bloc) =>
      {for (final m in declarations.allMatches(bloc)) m[1]!: m[2]!.trim()};

  final clairVars = lis(html.substring(0, sombre));
  final themes = {
    'clair': clairVars,
    'sombre': {...clairVars, ...lis(html.substring(sombre, finSombre))},
  };

  List<double> couleur(Map<String, String> v, String expr) {
    final variable = RegExp(r'^var\((--[a-z0-9-]+)\)$').firstMatch(expr);
    if (variable != null) return couleur(v, v[variable[1]!]!);
    final hexa = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(expr);
    if (hexa != null) {
      return [
        for (var i = 0; i < 6; i += 2)
          int.parse(hexa[1]!.substring(i, i + 2), radix: 16).toDouble(),
      ];
    }
    final melange = RegExp(r'^color-mix\(in srgb, (var\([^)]*\)) (\d+)%, '
            r'(var\([^)]*\)) (\d+)%\)$')
        .firstMatch(expr)!;
    final a = couleur(v, melange[1]!);
    final b = couleur(v, melange[3]!);
    final p = int.parse(melange[2]!) / 100;
    return [for (var i = 0; i < 3; i++) a[i] * p + b[i] * (1 - p)];
  }

  double luminance(List<double> c) {
    double canal(double x) {
      final s = x / 255;
      return s <= 0.03928
          ? s / 12.92
          : pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * canal(c[0]) + 0.7152 * canal(c[1]) + 0.0722 * canal(c[2]);
  }

  double contraste(Map<String, String> v, String texte, String fond) {
    final a = luminance(couleur(v, 'var($texte)'));
    final b = luminance(couleur(v, 'var($fond)'));
    return (max(a, b) + 0.05) / (min(a, b) + 0.05);
  }

  for (final theme in themes.entries) {
    for (final (nom, texte, fond) in [
      ('le compte', '--counter-fg', '--teal-light'),
      ('le refus de dépôt', '--teal-dark', '--panel-bg'),
      ('le refus de dépôt sur le fond', '--teal-dark', '--bg'),
      ('un bouton survolé', '--teal-dark', '--panel-bg'),
    ]) {
      test('4,5 au moins, thème ${theme.key} : $nom', () {
        expect(contraste(theme.value, texte, fond), greaterThanOrEqualTo(4.5));
      });
    }
  }

  test('le bouton actif de la molette garde sa couleur au survol', () {
    expect(
        html,
        contains('.dial-stop.active:hover:not(:disabled) '
            '{ color: var(--accent-contrast); }'));
  });
}
