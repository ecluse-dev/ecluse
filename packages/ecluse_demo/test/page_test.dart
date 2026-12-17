import 'dart:io';

import 'package:test/test.dart';

/// Garanties de la page (P2-418) lues dans `web/index.html` : ce qui doit
/// rester vrai sans navigateur.
void main() {
  final html = File('web/index.html').readAsStringSync();

  test('l\'interrupteur d\'aperçu est désactivé au chargement', () {
    final m = RegExp(r'<input[^>]*id="verif-toggle"[^>]*>').firstMatch(html)!;
    expect(m.group(0), isNot(contains('checked')));
    expect(m.group(0), contains('autocomplete="off"'));
  });

  test(
      'le bandeau de répétition est masqué par défaut, sans bouton de fermeture',
      () {
    final m = RegExp(r'<div[^>]*id="bandeau-repetition"[^>]*>[\s\S]*?</div>')
        .firstMatch(html)!;
    expect(m.group(0), contains('hidden'));
    expect(m.group(0), contains("ce n'est pas une IA"));
    expect(m.group(0), isNot(contains('<button')));
  });

  test('rappel : décocher, c\'est envoyer en clair', () {
    expect(html, contains('Décocher, c\'est envoyer ce passage en clair'));
  });

  test('dossier de preuve : un lien de téléchargement, plus de « bientôt »',
      () {
    // P2-667 : le rapport DPO n'est plus annoncé, il est livré dans le zip.
    expect(html, isNot(contains('Rapport DPO : bientôt')));
    final lien = RegExp(r'<a [^>]*id="dossier-preuve"[^>]*>').firstMatch(html);
    expect(lien, isNotNull);
    expect(lien!.group(0), contains('href="/api/dossier-preuve"'));
    expect(lien.group(0), contains('download'));
    expect(html, isNot(contains('api/rapport')));
  });

  test('export : liens vers l\'export de session, seuil dit', () {
    expect(html, contains('/api/export?format=md'));
    expect(html, contains('/api/export?format=txt'));
    expect(html, contains('seuil d\'agrégation abaissé à 1'));
  });

  test('l\'ajout manuel n\'offre pas le type secret', () {
    final select = RegExp(r'<select id="ajout-type">[\s\S]*?</select>')
        .firstMatch(html)!
        .group(0)!;
    expect(select, isNot(contains('secret')));
  });

  test('l\'avertissement de refus s\'affiche avant l\'envoi (P2-639)', () {
    final m = RegExp(r'<div[^>]*id="apercu-avertissement"[^>]*>')
        .firstMatch(html)!
        .group(0)!;
    expect(m, contains('role="alert"'));
    expect(m, contains('hidden'));
    // L'avertissement précède le bouton d'envoi dans la page.
    expect(html.indexOf('id="apercu-avertissement"'),
        lessThan(html.indexOf('id="apercu-envoyer"')));
    // Il vient du serveur (types et nombres), pas d'un texte écrit côté page.
    expect(html, contains('data.avertissement'));
  });

  test('aucune ressource externe (police, script, image distants)', () {
    expect(html, isNot(matches(RegExp(r'(src|href)="https?://'))));
  });
}
