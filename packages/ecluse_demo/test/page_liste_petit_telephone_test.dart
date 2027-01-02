import 'dart:io';

import 'package:test/test.dart';

/// P2-1874 : à 360 × 640, la ligne de la liste du service passait sous la barre
/// fixe (534 à 585 points, barre à 471). Lu dans `web/index.html`, sans
/// navigateur : les hauteurs mesurées sont dites dans la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  test('le petit téléphone a sa mise en page, les autres écrans non', () {
    const media =
        '@media screen and (max-width: 380px) and (max-height: 700px) {';
    final debut = html.indexOf(media);
    expect(debut, greaterThan(0));
    final bloc = html.substring(debut, html.indexOf('\n  }', debut));
    expect(bloc, contains('#free-text { min-height: 6rem; height: 7rem; }'));
    expect(bloc, contains('max-content minmax(0, 1fr)'));
    // Après les règles qu'elle remplace.
    expect(debut,
        greaterThan(html.indexOf('.depot-boutons { grid-template-columns: m')));
  });
}
