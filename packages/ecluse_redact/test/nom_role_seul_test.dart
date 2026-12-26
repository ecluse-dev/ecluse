import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/libelle_champ_detector.dart';
import 'package:test/test.dart';

/// P2-1252 : « Patient : X », « Résident : X » avec un seul mot, inconnu des
/// listes, partait en clair (mesure P2-1245 : 100 noms inventés sur 100). Tous
/// les noms sont inventés.
void main() {
  group('un seul nom derrière le rôle', () {
    const masques = [
      'Patient : Quorvaux',
      'Patient: Quorvaux',
      'Patiente : Quorvaux',
      'Patient(e) : Quorvaux',
      'Résident : Quorvaux',
      'Résidente : QUORVAUX',
      'PATIENT : Quorvaux',
      'RÉSIDENTE : Quorvaux',
      '**Patient** : Quorvaux',
      'Patient : Quorvaux.',
      'Patient : Quorvaux, 82 ans',
      'Patient : Quorvaux (chambre 4)',
      'Patient : Quorvaux - chambre 4',
      'Résident : Le Quorvaux',
      'Résident : de Quorvaux',
      "Patient : d'Aubrelac-Quorvaux",
      'Dossier\nPatient : Quorvaux\nÂge : 82',
      'Patient\tQuorvaux',
    ];
    for (final texte in masques) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText.toLowerCase(), isNot(contains('quorvaux')),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('position : le nom seul, jamais le libellé', () {
      final e = const LibelleChampDetector()
          .detect('Résident : Quorvaux, 82 ans')
          .single;
      expect((e.start, e.end), (11, 19));
    });
  });

  group('une valeur ordinaire reste lisible', () {
    const intacts = [
      'Patient : Oui',
      'Patient : Sorti',
      'Patient : Diabétique',
      'Patient : Hospitalisé',
      'Résident : Autonome',
      'Patient : DMLA',
      'Patient : Chambre 12',
      'Patient : Asthénique',
      'Patient : Démence',
      'Patient : Diabétique de type 2',
    ];
    for (final texte in intacts) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });

  group('le dossier reprend le nom dans la pièce suivante', () {
    for (final libelle in ['Patient', 'Résidente']) {
      for (final suite in ['Vu Quorvaux ce matin.', 'Quorvaux DORT.']) {
        test('$libelle puis « $suite »', () async {
          final dossier = Dossier();
          await Ecluse.redact('$libelle : Quorvaux', dossier: dossier);
          final r = await Ecluse.redact(suite, dossier: dossier);
          expect(r.maskedText, isNot(contains('Quorvaux')),
              reason: r.maskedText);
          expect(Ecluse.restore(r.maskedText, r.mapping), suite);
        });
      }
    }
  });

  test('aucun mot de champ n’est un patronyme courant de l’Insee', () {
    String norme(String m) => m
        .toLowerCase()
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[àâä]'), 'a')
        .replaceAll(RegExp('[îï]'), 'i')
        .replaceAll(RegExp('[ôö]'), 'o')
        .replaceAll(RegExp('[ùûü]'), 'u')
        .replaceAll('ç', 'c');
    final patronymes = <String>{
      for (final l in utf8
          .decode(gzip.decode(
              File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
                  .readAsBytesSync()))
          .split('\n'))
        if (l.isNotEmpty &&
            !l.startsWith('#') &&
            int.parse(l.split('\t')[1]) >= 100)
          norme(l.split('\t').first),
    };
    // Les sigles (« SEP », « DID ») ne sont pas jugés : en capitales dans un
    // champ de soin, ils désignent l'affection ou le service.
    const sigles = {
      'ras', 'ok', 'nc', 'nr', 'gir', 'hta', 'avc', 'bpco', 'dnid', 'did', //
      'sep', 'sla', 'dmla', 'mrsa', 'bmr', 'covid', 'ehpad', 'ssr', 'usld', //
      'hdj', 'pasa', 'uhr', 'uvp',
    };
    final fautifs = LibelleChampDetector.motsDeChampPourTest
        .difference(sigles)
        .intersection(patronymes);
    expect(fautifs.length, 0);
  });
}
