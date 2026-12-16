import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// P2-634 : le fil rouge enchaîne les six étapes sans réseau, de façon
/// reproductible, avec une mesure et une limite par étape.
void main() {
  test('six étapes, dans l\'ordre, chacune avec mesure et limite', () async {
    final res = await jouerFilRouge();
    expect(res.etapes.map((e) => e.titre), [
      'Texte',
      'Aperçu',
      'Envoi (réponse simulée)',
      'Restauration',
      'Rapport DPO',
      'Export AIPD',
    ]);
    for (final e in res.etapes) {
      expect(e.mesure, isNotEmpty, reason: e.titre);
      expect(e.limite, contains('LIMITES.md'), reason: e.titre);
      expect(e.constat, isNotEmpty, reason: e.titre);
    }
  });

  test('reproductible : deux exécutions, même sortie', () async {
    expect(rendreFilRouge(await jouerFilRouge()),
        rendreFilRouge(await jouerFilRouge()));
  });

  test('restauration complète et aucune valeur dans les exports', () async {
    final res = await jouerFilRouge();
    expect(res.restaurationComplete, isTrue);
    expect(res.valeursDansLesExports, 0);
    expect(res.rapportAutonome, isTrue);
  });

  test('la sortie ne contient aucune valeur du texte fictif', () async {
    final sortie = rendreFilRouge(await jouerFilRouge());
    for (final v in [
      'Rosalie Perrot',
      'Perrot',
      '06 12 34 56 78',
      '14 mars 1958',
    ]) {
      expect(sortie, isNot(contains(v)), reason: 'valeur dans la sortie');
    }
  });

  test('faiblesse visible, dite : sans référence, la pathologie reste en clair',
      () async {
    // Ce que le fil rouge montre honnêtement au client : une maladie rare
    // n'est masquée que si la référence est chargée (LIMITES.md, « L'essentiel en dix lignes », point 7).
    final sortie = rendreFilRouge(await jouerFilRouge());
    expect(sortie, contains('syndrome de Rett'));
  });

  test('aucun accès réseau : le module n\'importe ni http ni dart:io', () {
    final src = File('lib/src/fil_rouge.dart').readAsStringSync();
    expect(src, isNot(contains('package:http')));
    expect(src, isNot(contains('dart:io')));
    expect(src, isNot(contains('HttpClient')));
  });
}
