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
    expect(bloc, contains('Restauration avec un vrai LLM.'));
    expect(bloc, contains('pas été\n        mesurée avec un vrai LLM'));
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
              r'<span class="limites-ref" data-titre="([^"]+)">LIMITES\.md, ([^<]+)</span>')
          .firstMatch(l.group(0)!);
      expect(m, isNotNull, reason: l.group(0)!.substring(0, 40));
      final titre = m!.group(1)!.replaceAll('&#39;', "'");
      expect(titres, contains(titre), reason: titre);
    }
    expect(bloc, isNot(contains('<a ')));
  });

  test('l\'encart précède le texte à traiter et le bouton d\'envoi', () {
    expect(debut, lessThan(html.indexOf('id="free-text"')));
    expect(debut, lessThan(html.indexOf('id="send-btn"')));
    expect(debut, lessThan(html.indexOf('id="browse-btn"')));
  });

  test('l\'encart est toujours visible : ni replié, ni masqué', () {
    // Ni <details>, ni attribut hidden sur la section ou en amont d'elle.
    final ouverture =
        html.substring(html.lastIndexOf('<section', debut), debut);
    expect(ouverture, isNot(contains('hidden')));
    expect(bloc, isNot(contains('<details')));
    final avant = html.substring(html.indexOf('<main'), debut);
    expect(avant, isNot(contains('<details')));
    expect(avant, isNot(contains('hidden')));
  });
}
