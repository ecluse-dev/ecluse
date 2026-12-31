import 'dart:io';

import 'package:test/test.dart';

/// P2-1616 puis P2-1719 : l'ouverture, un seul thème, et le bouton avant tout
/// réglage. Lu dans
/// `web/index.html`, sans navigateur : les hauteurs mesurées à 1280 × 800 et
/// 390 × 844 sont dites dans la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  int place(String marque) {
    final i = html.indexOf(marque);
    expect(i, greaterThan(0), reason: marque);
    return i;
  }

  test('un seul thème, clair', () {
    expect(html, isNot(contains('prefers-color-scheme')));
    expect(html, contains('color-scheme: light;'));
  });

  test('toute valeur surlignée se lit, même sans règle pour son type', () {
    // B4 de P2-1607 : l'encre est posée avec le fond.
    expect(
        RegExp(r'\n  mark \{[^}]*background: #[0-9A-F]{6};[^}]*'
                r'color: var\(--text\);')
            .hasMatch(html),
        isTrue);
  });

  test('aucune image ajoutée, et la seule police servie ici', () {
    expect(html, isNot(contains('@import')));
    expect(html, isNot(contains('<img')));
    expect('@font-face'.allMatches(html), hasLength(1));
  });

  test('le titre et les cartes, dans l\'ordre du document', () {
    expect(html, contains('L\'IA lit votre texte.'));
    expect(html, contains('Pas vos noms.'));
    final ordre = [
      'id="col-chez"',
      'id="free-text"',
      'id="browse-btn"',
      'id="samples-btns"',
      'id="col-sas"',
      'id="col-ia"',
      'id="demande"',
      'id="instruction"',
      'id="send-btn"',
    ].map(place).toList();
    expect(ordre, orderedEquals([...ordre]..sort()));
    for (final titre in [
      'Chez vous',
      'Votre texte',
      'Dans le sas',
      'Ce qui reste ici',
      'Vers l\'IA',
      'Ce qui part',
      'Cette liste ne quitte jamais ce poste.',
      'Rien encore : écrivez ou déposez un texte.',
    ]) {
      expect(html, contains(titre));
    }
  });

  test('la demande et le bouton de la première étape', () {
    expect(html,
        contains('<label for="instruction">Votre demande à l\'IA</label>'));
    expect(
        html,
        matches(RegExp(
            r'<button id="send-btn"[^>]*>Vérifier ce qui part</button>')));
  });

  test('les exemples sont une liste, pas une rangée de boutons', () {
    expect(html, contains('<select id="samples-btns"'));
    expect(html, contains('Essayer un exemple'));
    expect(html, isNot(contains("'Charger : '")));
  });

  test('réglages, limites et panneaux suivent l\'ouverture', () {
    for (final apres in [
      'id="limites"',
      'id="panel-masked"',
      'id="dates-toggle"',
      'id="etendu-dates"',
      'id="personnes"',
      'id="ia-lignes"',
    ]) {
      expect(place(apres), greaterThan(place('id="col-ia"')), reason: apres);
    }
  });
}
