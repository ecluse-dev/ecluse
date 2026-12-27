import 'dart:io';

import 'package:test/test.dart';

/// Au téléphone, les contrôles doivent se toucher du doigt (P2-1438). Lu dans
/// `web/index.html`, sans navigateur : la mesure en points est celle du script
/// de `agent/specs/P2-1430.md`.
void main() {
  final html = File('web/index.html').readAsStringSync();
  final debut = html.indexOf('@media (max-width: 900px)');
  final fin = html.indexOf('</style>');

  String regle(String selecteur) {
    final bloc = html.substring(debut, fin);
    final m =
        RegExp('(?:^|\\n)\\s*${RegExp.escape(selecteur)}[^{}]*\\{([^}]*)\\}')
            .firstMatch(bloc);
    expect(m, isNotNull, reason: selecteur);
    return m!.group(1)!;
  }

  test('le bloc tactile existe, à la fin de la feuille de style', () {
    expect(debut, greaterThan(0));
    expect(fin, greaterThan(debut));
  });

  for (final selecteur in [
    'button, select',
    '.verif, .etendu-choix .verif',
    '.apercu li label',
    '.export-session a',
  ]) {
    test('44 points au moins : $selecteur', () {
      expect(regle(selecteur), contains('min-height: 44px'));
    });
  }

  test('au-dessus de 900 points, rien ne passe à 44 points', () {
    expect(html.substring(0, debut), isNot(contains('min-height: 44px')));
  });
}
