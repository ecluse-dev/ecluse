import 'dart:io';

import 'package:test/test.dart';

/// P2-1621 (`agent/specs/P2-1615.md`, § 6) : hors de la section repliée « Pour
/// les développeurs », la page ne parle pas en mots de développeur. Lu dans
/// `web/index.html`, sans navigateur ; le texte réellement affiché est rejoué
/// dans la PR avec Chromium.
void main() {
  final html = File('web/index.html').readAsStringSync();

  final interdits = RegExp(
      r'\bLLM\b|\bprompt\b|\bjetons?\b|\bNIR\b|NIR_|\bRPPS\b|\bAIPD\b|'
      r'\b[\w-]+\.(md|dart|py|jsonl)\b|Ecluse\.redact|\bcommit\b|\bgraine\b',
      caseSensitive: false);

  final corps = html
      .substring(html.indexOf('</style>'), html.indexOf('<script'))
      .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final debutDev = corps.indexOf('<details class="developpeurs repli"');
  final finDev = corps.indexOf('</main>');
  final horsDev = corps.substring(0, debutDev) + corps.substring(finDev);
  final visible = horsDev.replaceAll(RegExp(r'<[^>]*>'), ' ');

  test('le texte de la page, hors « Pour les développeurs »', () {
    expect(debutDev, greaterThan(0));
    expect(interdits.allMatches(visible).map((m) => m[0]).toList(), isEmpty);
  });

  test('les bulles, libellés d\'accessibilité et textes d\'attente', () {
    final attributs = RegExp(r'(title|aria-label|placeholder)="([^"]*)"')
        .allMatches(horsDev)
        .map((m) => m[2]!)
        .join(' | ');
    expect(interdits.hasMatch(attributs), isFalse, reason: attributs);
  });

  test('les comptes et les avertissements écrits par la page', () {
    for (final nom in [
      'TYPE_LABELS =',
      'TYPE_LABELS_UN =',
      'AVERTISSEMENTS_MOTEUR ='
    ]) {
      final debut = html.indexOf('const $nom');
      expect(debut, greaterThan(0), reason: nom);
      final valeurs = RegExp(r"'((?:[^'\\]|\\.)*)'")
          .allMatches(html.substring(debut, html.indexOf('};', debut)))
          .map((m) => m[1]!)
          .join(' | ');
      expect(interdits.hasMatch(valeurs), isFalse, reason: '$nom $valeurs');
    }
    expect(html, isNot(contains('jeton non restauré')));
    expect(html, isNot(contains('écriture(s) de nom')));
  });

  test('les motifs du serveur sont dits en mots courants avant affichage', () {
    expect(html, contains('el.textContent = motsCourants(message);'));
    expect(html, contains('message = motsCourants(message);'));
    expect(html, contains('error.textContent = motsCourants(data.error);'));
  });

  test('exports, journal, réglages et mesures sont repliés', () {
    for (final classe in [
      'reglages repli',
      'export-session repli',
      'developpeurs repli',
    ]) {
      expect(html, contains('<details class="$classe"'), reason: classe);
    }
    expect(html, isNot(contains('<details open')));
    final dev = corps.substring(debutDev, finDev);
    for (final id in ['panel-original', 'panel-masked', 'legend', 'mesures']) {
      expect(dev, contains('id="$id"'), reason: id);
    }
    // Le compte et le risque restent à l'écran, hors de tout repli.
    for (final id in ['counter', 'risque']) {
      expect(dev, isNot(contains('id="$id"')), reason: id);
    }
  });

  test('la phrase de dépôt cite la liste du sélecteur', () {
    final debut = html.indexOf('function afficheFormatsDepot');
    final f = html.substring(debut, html.indexOf('zone.hidden = false', debut));
    expect(f, isNot(contains('FORMATS_CITES')));
    expect(f, contains("'Formats lus (' + lus.map"));
  });
}
