import 'dart:io';

import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Référence publique du dépôt (même chargement que `bin/serve.dart`).
Future<EcluseReference> _reference() async {
  final r =
      EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
  await r.preload();
  await r.rareDiseases.load();
  await r.firstNameFrequencies.load();
  return r;
}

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

  test('sans référence, la tête de sortie dit ce qui n\'est pas chargé',
      () async {
    final sortie = rendreFilRouge(await jouerFilRouge());
    final tete = sortie.substring(0, sortie.indexOf('1. Texte'));
    expect(tete, contains('RÉFÉRENCE NON CHARGÉE'));
    expect(tete, contains('maladies rares'));
    expect(tete, contains('score de ré-identification'));
    expect(sortie, contains('Score de ré-identification : non évalué'));
  });

  test('avec la référence : pathologie masquée, score affiché à l\'aperçu',
      () async {
    final res = await jouerFilRouge(reference: await _reference());
    final sortie = rendreFilRouge(res);
    // 1. La pathologie n'est plus dans le texte envoyé au LLM.
    expect(sortie, isNot(contains('syndrome de Rett')));
    expect(sortie, isNot(contains('Rett')));
    // 2. Le score de ré-identification est affiché à l'étape aperçu.
    final apercu = res.etapes[1].constat.join('\n');
    expect(apercu, contains('Score de ré-identification'));
    expect(apercu, isNot(contains('non évalué : référence absente')));
    // 3. Plus d'avertissement « non chargé » en tête.
    expect(sortie.substring(0, sortie.indexOf('1. Texte')),
        isNot(contains('NON CHARGÉE')));
    // Les contrôles restent verts.
    expect(res.restaurationComplete, isTrue);
    expect(res.valeursDansLesExports, 0);
    expect(res.rapportAutonome, isTrue);
  });

  test('avec la référence : toujours aucune valeur du texte fictif en sortie',
      () async {
    final sortie =
        rendreFilRouge(await jouerFilRouge(reference: await _reference()));
    for (final v in [
      'Rosalie Perrot',
      'Perrot',
      'Rosalie',
      '06 12 34 56 78',
      '14 mars 1958',
      'Garnier',
    ]) {
      expect(sortie, isNot(contains(v)), reason: 'valeur dans la sortie');
    }
  });

  test('étape 3 : le témoin 11/480 est cité avec sa source et son chemin',
      () async {
    final res = await jouerFilRouge();
    final mesure = res.etapes[2].mesure;
    expect(mesure, contains('11/480'));
    expect(mesure, contains('bench/COMPARATIF.md'));
    expect(mesure, contains('Ecluse.redact'));
  });

  group('P2-653 : l\'autocontrôle regarde toutes les surfaces', () {
    test('valeursRetrouvees : valeur courte, fragment, casse, bornes de mot',
        () {
      // Valeur courte (moins de 3 caractères) : comptée.
      expect(valeursRetrouvees(['Li'], ['dossier de Li, suite']), 1);
      // Fragment : le patronyme seul suffit.
      expect(valeursRetrouvees(['Rosalie Perrot'], ['fiche Perrot']), 1);
      expect(valeursRetrouvees(['Rosalie Perrot'], ['ROSALIE']), 1);
      // Bornes de mot : pas de faux positif au milieu d'un autre mot.
      expect(valeursRetrouvees(['Li'], ['Lire la suite']), 0);
      expect(valeursRetrouvees(['Rosalie Perrot'], ['perrotin']), 0);
      // Une valeur absente ne compte pas ; deux valeurs, deux comptes.
      expect(valeursRetrouvees(['Garnier'], ['rien']), 0);
      expect(
          valeursRetrouvees(['Garnier', 'Perrot'], ['Garnier', 'Perrot']), 2);
    });

    test('une valeur glissée dans texte() fait échouer le contrôle', () async {
      final res = await jouerFilRouge(fuiteDansTexte: 'suivi de Perrot');
      expect(res.valeursDansLesExports, greaterThan(0));
    });

    test('une valeur glissée dans la sortie du fil rouge fait échouer',
        () async {
      final res = await jouerFilRouge(fuiteDansSortie: 'Garnier');
      expect(res.valeursDansLesExports, greaterThan(0));
      expect(rendreFilRouge(res), contains('ÉCHEC'));
    });

    test('un fragment de nom glissé dans texte() est vu', () async {
      final res = await jouerFilRouge(fuiteDansTexte: 'Rosalie');
      expect(res.valeursDansLesExports, greaterThan(0));
    });

    test('sans fuite simulée : 0, avec et sans référence', () async {
      expect((await jouerFilRouge()).valeursDansLesExports, 0);
      expect(
          (await jouerFilRouge(reference: await _reference()))
              .valeursDansLesExports,
          0);
    });
  });

  test('aucun accès réseau : le module n\'importe ni http ni dart:io', () {
    final src = File('lib/src/fil_rouge.dart').readAsStringSync();
    expect(src, isNot(contains('package:http')));
    expect(src, isNot(contains('dart:io')));
    expect(src, isNot(contains('HttpClient')));
  });
}
