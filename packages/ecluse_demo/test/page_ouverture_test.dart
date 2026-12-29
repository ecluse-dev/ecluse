import 'dart:io';
import 'dart:math';

import 'package:test/test.dart';

/// P2-1616 (`agent/specs/P2-1615.md`, § 2, 4 et 7) : l'ouverture en trois
/// colonnes, un seul thème, et le bouton avant tout réglage. Lu dans
/// `web/index.html`, sans navigateur : les hauteurs mesurées à 1280 × 800 et
/// 390 × 844 sont dites dans la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String couleur(String nom) {
    final m = RegExp('--$nom: (#[0-9A-Fa-f]{6});').firstMatch(html);
    expect(m, isNotNull, reason: nom);
    return m![1]!;
  }

  double luminance(String hexa) {
    double canal(int i) {
      final s = int.parse(hexa.substring(i, i + 2), radix: 16) / 255;
      return s <= 0.03928
          ? s / 12.92
          : pow((s + 0.055) / 1.055, 2.4).toDouble();
    }

    return 0.2126 * canal(1) + 0.7152 * canal(3) + 0.0722 * canal(5);
  }

  double contraste(String a, String b) {
    final x = luminance(couleur(a)), y = luminance(couleur(b));
    return (max(x, y) + 0.05) / (min(x, y) + 0.05);
  }

  int place(String marque) {
    final i = html.indexOf(marque);
    expect(i, greaterThan(0), reason: marque);
    return i;
  }

  test('un seul thème, aux couleurs de la maquette', () {
    expect(html, isNot(contains('prefers-color-scheme')));
    expect(html, contains('color-scheme: dark;'));
    for (final (nom, attendu) in [
      ('bg', '#06140F'),
      ('panel-bg', '#0B1E16'),
      ('border', '#24402F'),
      ('vif', '#D2F77A'),
      ('sur-vif', '#0B1E16'),
      ('sas-ligne', '#E6FBB0'),
      ('text', '#F1F6EC'),
      ('secondaire', '#DCE6D6'),
      ('muted', '#A9BDA8'),
      ('alerte', '#FFC864'),
      ('alerte-bg', '#3A2E12'),
    ]) {
      expect(couleur(nom).toUpperCase(), attendu, reason: nom);
    }
  });

  test('tout texte tient 4,5, les bordures des champs et boutons 3', () {
    for (final fond in ['bg', 'panel-bg']) {
      for (final texte in ['text', 'secondaire', 'muted', 'vif']) {
        expect(contraste(texte, fond), greaterThanOrEqualTo(4.5),
            reason: '$texte sur $fond');
      }
      expect(contraste('bord-champ', fond), greaterThanOrEqualTo(3),
          reason: 'bordure sur $fond');
    }
    expect(contraste('sur-vif', 'vif'), greaterThanOrEqualTo(4.5));
    expect(contraste('sur-vif', 'sas-ligne'), greaterThanOrEqualTo(4.5));
    expect(contraste('alerte', 'alerte-bg'), greaterThanOrEqualTo(4.5));
  });

  test('toute valeur surlignée se lit, même sans règle pour son type', () {
    // B4 de P2-1607 : sans règle, le navigateur applique son jaune sous un
    // texte clair.
    expect(
        RegExp(r'\n  mark \{[^}]*background: #[0-9A-F]{6};[^}]*'
                r'color: var\(--sur-vif\);')
            .hasMatch(html),
        isTrue);
  });

  test('aucune police ni image ajoutée', () {
    expect(html, isNot(contains('@font-face')));
    expect(html, isNot(contains('@import')));
    expect(html, isNot(contains('url(')));
    expect(html, isNot(contains('<img')));
  });

  test('le titre et les trois colonnes, dans l\'ordre du téléphone', () {
    expect(html, contains('L\'IA lit votre texte.'));
    expect(html, contains('Pas vos noms.'));
    final ordre = [
      'id="col-chez"',
      'id="free-text"',
      'id="browse-btn"',
      'id="samples-btns"',
      'id="demande"',
      'id="instruction"',
      'id="send-btn"',
      'id="col-sas"',
      'id="col-ia"',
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
    expect(
        html,
        contains(
            'grid-template-areas: "chez sas ia" "demande demande demande";'));
    expect(html, contains('grid-template-areas: "chez" "demande" "sas" "ia";'));
  });

  test('la demande et « Ouvrir la porte »', () {
    expect(html,
        contains('<label for="instruction">Votre demande à l\'IA</label>'));
    expect(
        html,
        matches(
            RegExp(r'<button id="send-btn"[^>]*>Ouvrir la porte</button>')));
    expect(html, contains(": 'Ouvrir la porte';"));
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
      'id="verif-toggle"',
      'id="dates-toggle"',
      'id="etendu-dates"',
      'id="personnes"',
      'id="ia-lignes"',
    ]) {
      expect(place(apres), greaterThan(place('id="col-ia"')), reason: apres);
    }
  });
}
