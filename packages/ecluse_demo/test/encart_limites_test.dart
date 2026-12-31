import 'dart:io';

import 'package:test/test.dart';

/// P2-668 : l'encart « Ce qu'Écluse ne fait pas » de la page de démo. La
/// page est lue telle que livrée (`web/index.html`), comme pour l'encart des
/// mesures (`encart_mesures_test.dart`) ; chaque lien est vérifié contre les
/// titres réels de `LIMITES.md`, pour qu'un titre renommé casse ce test et
/// non le lien, en silence.
void main() {
  final html = File('web/index.html').readAsStringSync();
  final limites = File('../../LIMITES.md').readAsStringSync();

  final debut = html.indexOf('id="limites"');
  final bloc =
      debut < 0 ? '' : html.substring(debut, html.indexOf('</section>', debut));

  test('l\'encart existe et son titre est « Ce qu\'Écluse ne fait pas »', () {
    expect(debut, greaterThan(0));
    expect(bloc, contains('Ce qu\'Écluse ne fait pas</h2>'));
  });

  test('les quatre limites de la fiche sont dites', () {
    expect(bloc, contains('Fuite résiduelle.'));
    expect(bloc, contains('Écluse réduit le risque, il ne'));
    expect(bloc, contains('Communes et lieux isolés.'));
    expect(bloc, contains('Images.'));
    expect(bloc, contains('scans, PDF-image et manuscrit'));
    expect(bloc, contains('Restauration avec une vraie IA.'));
    expect(bloc, contains('pas été\n        mesurée avec une vraie IA'));
  });

  test('chaque ligne cite une section de LIMITES.md qui existe', () {
    // Pas de lien : la page ne charge ni n'ouvre aucune adresse externe
    // (`page_test.dart`). Le renvoi est un texte, vérifié ici contre les
    // titres réels de LIMITES.md.
    final titres = {
      for (final m
          in RegExp(r'^#{1,6} (.+)$', multiLine: true).allMatches(limites))
        m.group(1)!.trim(),
    };
    final lignes = RegExp(r'<li>.*?</li>', dotAll: true).allMatches(bloc);
    expect(lignes.length, 4);
    for (final l in lignes) {
      final m = RegExp(
              r'<span class="limites-ref" data-titre="([^"]+)">Document des limites : ([^<]+)</span>')
          .firstMatch(l.group(0)!);
      expect(m, isNotNull, reason: l.group(0)!.substring(0, 40));
      final titre = m!.group(1)!.replaceAll('&#39;', "'");
      expect(titres, contains(titre), reason: titre);
    }
    expect(bloc, isNot(contains('<a ')));
  });

  // P2-1616 : la maquette retenue (`agent/specs/P2-1615.md`, § 3) remplace
  // l'encart déplié en tête par une phrase toujours visible sous l'ouverture et
  // un détail repliable, forme validée par le mainteneur.
  test('l\'encart suit l\'ouverture et précède les panneaux de résultat', () {
    expect(debut, greaterThan(html.indexOf('id="send-btn"')));
    expect(debut, lessThan(html.indexOf('id="panel-masked"')));
  });

  test('la phrase des limites est toujours visible, le détail repliable', () {
    final ouverture =
        html.substring(html.lastIndexOf('<section', debut), debut);
    expect(ouverture, isNot(contains('hidden')));
    final visible = bloc.substring(0, bloc.indexOf('<details'));
    final phrase = visible.replaceAll(RegExp(r'\s+'), ' ');
    expect(
        phrase,
        contains('Écluse réduit le risque, il ne l\'annule pas. Un nom de '
            'famille seul peut passer, les images ne sont pas lues. Relisez '
            'toujours ce qui part.'));
    expect(visible, isNot(contains('hidden')));
    expect(bloc, isNot(contains('<details open')));
    final avant = html.substring(html.indexOf('<main'), debut);
    expect('<details'.allMatches(avant).length,
        '</details>'.allMatches(avant).length,
        reason: 'la section elle-même n\'est dans aucun repli');
  });
}
