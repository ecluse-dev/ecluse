import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1804 (mesure P2-1789) : intitulés de colonnes qui désignent une personne
/// et dont les valeurs partaient en clair. Valeurs inventées, graine 1804.
void main() {
  const intitules = [
    'ID patient', 'Identifiant patient', 'IPP patient', 'Code patient', //
    'ID résident', 'Identifiant résident', 'Code résident', 'N° résident',
    'Code usager', 'N° usager', 'Code agent', 'Code salarié', 'Code client',
    'N° client', 'NIP', 'NDA', 'N° NDA', 'N° séj.', 'Mat.', 'INS', 'N° INS',
    'N° Sécu', 'Numéro de sécu', 'N° mutuelle', 'N° CAF', 'N° MDPH', 'Badge',
  ];

  for (final entete in intitules) {
    test('$entete : 0 en clair sur 50', () async {
      final alea = Random(1804);
      var enClair = 0;
      for (var i = 0; i < 50; i++) {
        String chiffres(int n) =>
            [for (var k = 0; k < n; k++) alea.nextInt(10)].join();
        final v = [
          '1${chiffres(6)}',
          'A${chiffres(6)}',
          '2${chiffres(12)}',
          '2027-0${chiffres(4)}',
        ][i % 4];
        final sep = [';', '\t'][i % 2];
        final texte = 'Nom$sep$entete\nZorvor$sep$v';
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(v)) enClair++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
      expect(enClair, 0);
    });
  }

  test('matériel, planning et colonnes laissées à part : inchangés', () async {
    for (final texte in [
      'Article;Référence;Quantité\nDéambulateur;1482133;4',
      'Article;Id;Dossier\nLit;4821337;2027-00412',
      'Article;Code article;N° de lot\nGant;4821337;5512',
      'Jour;Mat;Soir\nLundi;7h-14h;14h-21h',
      'Porte;Badge\nEst;2',
      'Objet;Séjour;Contrat\nStage;4821337;4821337',
    ]) {
      // « Mat » seul est aussi un prénom, lu comme tel avant cette tâche : on
      // ne juge que les identifiants.
      final r = await Ecluse.redact(texte);
      expect(r.entities.where((e) => e.type == EntityType.identifiant), isEmpty,
          reason: texte);
    }
  });
}
