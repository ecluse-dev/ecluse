import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-286 : l'encart « ce que disent les mesures » de la page de démo et le
/// bouton du quatrième exemple. La page est lue telle que livrée
/// (`web/index.html`) : les chiffres viennent de `bench/COMPARATIF.md` et de
/// l'article de benchmark (23 et 24 novembre 2026), pas d'une saisie libre ;
/// chaque barre porte sa réserve et sa date.
void main() {
  final html = File('web/index.html').readAsStringSync();

  String bloc(String id) {
    final debut = html.indexOf('id="$id"');
    expect(debut, greaterThan(0), reason: id);
    final fin = html.indexOf('</figure>', debut);
    return html.substring(debut, fin);
  }

  test('trois mesures, chacune avec une réserve et une date', () {
    for (final id in [
      'mesure-identifiants',
      'mesure-couverture',
      'mesure-a-tort'
    ]) {
      final b = bloc(id);
      expect(b, contains('Réserve.'), reason: id);
      expect(b, contains('Mesuré'), reason: id);
      expect(b, contains(RegExp('(novembre|décembre) 2026')), reason: id);
    }
  });

  test('identifiants : Écluse 100 %, Presidio 16,7 %', () {
    final b = bloc('mesure-identifiants');
    expect(b, contains('200 000 documents'));
    expect(b, contains('>100 %<'));
    expect(b, contains('>16,7 %<'));
  });

  test('couverture : 383 entités, cinq outils', () {
    final b = bloc('mesure-couverture');
    expect(b, contains('383 entités'));
    for (final v in ['100 %', '68 %', '54 %', '52 %', '43 %']) {
      expect(b, contains('>$v<'), reason: v);
    }
  });

  test('masqués à tort : 480 documents, Écluse 0 %, spaCy 100 %', () {
    final b = bloc('mesure-a-tort');
    expect(b, contains('480 documents'));
    for (final v in ['0 %', '54 %', '93 %', '95 %', '100 %']) {
      expect(b, contains('>$v<'), reason: v);
    }
    // Sous-promettre : la réserve dit qu'aucun sur 480 n'est pas jamais.
    expect(b, contains('Aucun sur 480 ne veut pas dire jamais'));
  });

  test('l\'encart dit que Écluse réduit le risque sans l\'annuler', () {
    expect(html, contains('Écluse réduit le risque, il ne l\'annule pas'));
    expect(html, contains('synthétiques'));
  });

  test('à côté de « 100 % » : le corpus indépendant et les dix textes (P2-928)',
      () {
    final debut = html.indexOf('id="mesures-hors-corpus"');
    expect(debut, greaterThan(0));
    // Avant la grille des barres : le visiteur le lit avec « 100 % ».
    expect(debut, lessThan(html.indexOf('class="mesures-grille"')));
    final bloc = html.substring(debut, html.indexOf('</div>', debut));
    // Trois lignes au plus.
    expect('<p'.allMatches(bloc).length, lessThanOrEqualTo(3));
    final t = bloc
        .replaceAll(RegExp(r'<[^>]+>'), ' ')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    for (final v in [
      '100 %',
      '22,1 % des caractères de noms et d\'adresses',
      '25 décembre 2026',
      '102 mentions de personnes sur 102',
      '19 identifiants et coordonnées sur 19',
      '18 lieux ou établissements sur 29',
      'pas des taux en usage réel',
    ]) {
      expect(t, contains(v), reason: v);
    }
  });

  test('les chiffres hors corpus sont ceux des rapports (P2-928)', () {
    final p1124 = File('../../agent/specs/P2-1124.md').readAsStringSync();
    final p922 = File('../../agent/specs/P2-922.md').readAsStringSync();
    expect(p1124, contains('22,1 %'));
    expect(p922, contains('| Personnes | 102 | 0 | 0 |'));
    expect(p922, contains('| Identifiants et coordonnées | 19 | 0 | 0 |'));
    expect(p922, contains('| Lieux et établissements | 29 | 18 | 0 |'));
  });

  test('les boutons d\'exemple sont générés depuis /api/samples (P2-418)', () {
    // Plus de bouton codé en dur : la page lit la liste du serveur.
    expect(html, contains("fetch('/api/samples')"));
    expect(html, contains('id="samples-btns"'));
    expect(html, isNot(contains('id="sample-0-btn"')));
  });

  test('le gras de l\'IA est rendu sur les panneaux 3 et 4', () {
    expect(html, contains('rendreGras(highlightTokens(data.llmResponse))'));
    expect(
        html,
        contains(
            'rendreGras(highlightByValues(data.restoredText, data.entities))'));
  });

  test('l\'exemple « note de liaison » passe par le service de démo', () async {
    final service = RedactService(_Gras());
    final r = await service.process(noteDeLiaisonSample.text,
        instruction: noteDeLiaisonSample.instruction);
    expect(r.entities, hasLength(5));
    expect(r.warnings.any((w) => w.contains('clé invalide')), isTrue);
  });
}

final class _Gras implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      '**Résumé** : $maskedText';
}
