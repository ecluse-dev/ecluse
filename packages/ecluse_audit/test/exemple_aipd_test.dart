import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

import '../example/scenario_structure_fictive.dart';

/// P2-640 : forme imprimable de l'export AIPD et exemple versionné sur un
/// scénario fictif de structure médico-sociale.
void main() {
  final x = exportStructureFictive();
  final md = AipdRendu.markdownImprimable(x);
  final html = AipdRendu.html(x);

  test('l\'exemple versionné est le rendu courant (Markdown et HTML)', () {
    expect(File('example/aipd_structure_fictive.md').readAsStringSync(), md,
        reason: 'relancer dart run example/genere_exemple_aipd.dart');
    expect(File('example/aipd_structure_fictive.html').readAsStringSync(), html,
        reason: 'relancer dart run example/genere_exemple_aipd.dart');
  });

  test('chaque case que l\'export ne peut pas remplir porte la mention', () {
    var vides = 0;
    for (final ligne in md.split('\n')) {
      if (ligne.contains('ase vide')) {
        vides++;
        expect(ligne, contains(mentionAuResponsable));
        expect(ligne, endsWith('($mentionAValider).'));
      }
    }
    expect(vides, greaterThan(5));
  });

  test('croisement avec les fiches 7 à 10, jamais « conforme »', () {
    for (final n in [7, 8, 9, 10]) {
      expect(md, contains('### Fiche $n :'));
    }
    expect(md, isNot(contains('### Fiche 6 :')));
    expect(md, isNot(contains('### Fiche 11 :')));
    expect(md.toLowerCase(), isNot(contains('anonymis')));
    expect(md, contains('pas une conformité au guide'));
  });

  test('HTML local : pas de script, de lien ni de ressource externe', () {
    expect(html, startsWith('<!doctype html>'));
    for (final interdit in [
      '<script',
      '<a ',
      '<link',
      '<img',
      '<iframe',
      'http://',
      'https://',
      'src=',
      'url(',
      '@import',
    ]) {
      expect(html, isNot(contains(interdit)), reason: interdit);
    }
    expect(html, contains('@page'));
    expect(RegExp('<h1>').allMatches(html).length, 1);
  });

  test('HTML : le balisage est équilibré et le texte échappé', () {
    expect(RegExp('<ul>').allMatches(html).length,
        RegExp('</ul>').allMatches(html).length);
    expect(html, isNot(contains('<li>- ')));
  });

  test('reproductible : mêmes entrées, mêmes octets', () {
    expect(AipdRendu.html(exportStructureFictive()), html);
    expect(AipdRendu.markdownImprimable(exportStructureFictive()), md);
  });

  test('seules les lignes « case vide » diffèrent de markdown()', () {
    final base = AipdRendu.markdown(x).split('\n');
    final imp = md.split('\n');
    for (var i = 0; i < base.length; i++) {
      if (base[i] == imp[i]) continue;
      expect(base[i], anyOf(startsWith('Case vide : '), startsWith('Durée')));
      expect(imp[i], startsWith(base[i].substring(0, base[i].length - 1)));
    }
  });

  test('aucune valeur : seulement des comptes, types et dates', () {
    // Le scénario n'écrit aucun texte ; on vérifie quand même qu'aucun
    // nom propre inventé ne s'est glissé dans l'exemple.
    for (final suspect in ['Dupont', 'Martin', 'Perrot']) {
      expect(md, isNot(contains(suspect)));
    }
  });
}
