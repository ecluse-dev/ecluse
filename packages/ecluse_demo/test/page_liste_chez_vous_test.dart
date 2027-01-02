import 'dart:io';

import 'package:test/test.dart';

/// P2-1852 : la liste des personnes du service se donne dans la carte « Chez
/// vous », et non plus au fond de « Réglages » (`agent/specs/P2-1819.md`). Lu
/// dans `web/index.html`, sans navigateur : les hauteurs et le parcours au
/// clavier à 1280 et 390 points sont dits dans la PR.
void main() {
  final html = File('web/index.html').readAsStringSync();

  int place(String marque) {
    final i = html.indexOf(marque);
    expect(i, greaterThan(0), reason: marque);
    return i;
  }

  test('le panneau est dans « Chez vous », sous le champ du texte', () {
    final ordre = [
      'id="col-chez"',
      'id="free-text"',
      'id="browse-btn"',
      'id="personnes"',
      'id="col-sas"',
    ].map(place).toList();
    expect(ordre, orderedEquals([...ordre]..sort()));
  });

  test('un seul panneau : déplacé, pas copié', () {
    for (final id in [
      'personnes',
      'personnes-liste',
      'personnes-fichier',
      'personnes-etat',
    ]) {
      expect('id="$id"'.allMatches(html), hasLength(1), reason: id);
    }
  });

  test('replié, une ligne dit le nombre et le geste, sans nom', () {
    final resume = RegExp(
            r'<details class="personnes" id="personnes">\s*<summary>(.*?)</summary>',
            dotAll: true)
        .firstMatch(html)!
        .group(1)!
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    expect(resume, 'Personnes du service : aucune. Ajouter la liste');
  });

  test('le compte suit la saisie, le fichier et l\'effacement', () {
    // Les trois passent par `listeModifiee`.
    expect(html, contains('function listeModifiee() {\n    compteListe();'));
    final compte = RegExp(r'function compteListe\(\) \{.*?\n  \}', dotAll: true)
        .firstMatch(html)!
        .group(0)!;
    // Un nombre de lignes : aucune valeur de la liste n'est écrite.
    expect(compte, contains("' ligne'"));
    expect(compte, isNot(contains('innerHTML')));
  });

  test('la page dit qu\'elle ne garde pas la liste', () {
    expect(
        html,
        contains('La page ne l\'enregistre pas dans le navigateur : après un '
            'rechargement, redonnez-la.'));
    expect(html, isNot(contains('localStorage')));
  });
}
