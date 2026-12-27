import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

/// La page se déclare en français et en mode standard, et ses textes
/// secondaires sont lisibles dans les deux thèmes (P2-1486). Lu dans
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

  const marine = <double>[27, 42, 54];
  const blanc = <double>[242, 244, 243];
  const gris = <double>[220, 227, 226];
  const teal = <double>[30, 122, 140];

  List<double> melange(List<double> a, List<double> b, int p) =>
      [for (var i = 0; i < 3; i++) a[i] * p / 100 + b[i] * (100 - p) / 100];

  /// Les pourcentages de `--muted`, clair puis sombre, lus dans la page.
  List<int> muted(String couleur) => [
        for (final m
            in RegExp('--muted: color-mix\\(in srgb, var\\($couleur\\) (\\d+)%')
                .allMatches(html))
          int.parse(m[1]!),
      ];

  test('la page est en mode standard et déclarée en français', () {
    expect(html.toLowerCase(), startsWith('<!doctype html>\n<html lang="fr">'));
    expect(html.trimRight(), endsWith('</html>'));
  });

  test('texte secondaire à 4,5 au moins, thème clair', () {
    final m = melange(marine, blanc, muted('--c-marine').single);
    expect(contraste(m, blanc), greaterThanOrEqualTo(4.5));
    expect(contraste(m, gris), greaterThanOrEqualTo(4.5));
  });

  test('texte secondaire à 4,5 au moins, thème sombre', () {
    final m = melange(blanc, marine, muted('--c-blanc').single);
    expect(contraste(m, melange(marine, blanc, 88)), greaterThanOrEqualTo(4.5));
    expect(contraste(m, marine), greaterThanOrEqualTo(4.5));
  });

  test('« Dites oui à l\'IA. » à 4,5 au moins sur l\'en-tête', () {
    final p = RegExp(r'\.tagline \{[^}]*color: color-mix\(in srgb, '
            r'var\(--c-teal\) (\d+)%')
        .firstMatch(html);
    expect(p, isNotNull);
    expect(contraste(melange(teal, blanc, int.parse(p![1]!)), marine),
        greaterThanOrEqualTo(4.5));
  });

  test('l\'indication d\'un champ vide suit le texte secondaire', () {
    expect(
        html,
        contains('textarea::placeholder, input::placeholder '
            '{ color: var(--muted); }'));
  });
}
