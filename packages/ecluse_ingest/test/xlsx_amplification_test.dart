import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/xlsx_extractor.dart';
import 'package:ecluse_ingest/src/xlsx_xml.dart';
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';

/// P2-810, spec P2-809 § 6 : un petit fichier ne fait pas produire un texte
/// démesuré. Le travail est compté en caractères écrits, sans horloge.
void main() {
  const espace = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

  /// Écrit la feuille et rend le nombre de caractères écrits à l'arrêt.
  int ecritsAvantRefus(String lignes, List<String> chaines) {
    final feuille = Feuille.lis(
        lisXml(FeuilleTest(lignes).xml, racine: 'worksheet', espace: espace),
        ContexteTableur(chaines: chaines, formats: const [], date1904: false));
    final sortie = TexteBorne();
    expect(() => feuille.ecris(sortie), throwsA(isA<ExtractedTextTooLong>()));
    return sortie.longueur;
  }

  void tropDense(IngestResult r) =>
      expect((r as IngestRefused).code, refusArchiveTropDense);

  test('une longue chaîne partagée citée par des milliers de cellules', () {
    final longue = 'a' * 100000;
    final lignes = [
      for (var i = 1; i <= 5000; i++)
        ligne(i, ['<c r="A$i" t="s"><v>0</v></c>']),
    ].join();
    // 500 millions de caractères demandés : jamais plus que le plafond.
    expect(ecritsAvantRefus(lignes, [longue]),
        lessThanOrEqualTo(maxSafeExtractedChars));
    tropDense(ingestXlsx(classeur(lignes, chaines: [longue])));
  });

  test(
      'deux valeurs aux coins opposés : deux lignes, pas 17 milliards de cases',
      () {
    final r = ingestXlsx(classeur(ligne(1, [texte('A1', 'a')]) +
        ligne(1048576, [texte('XFD1048576', 'b')]))) as IngestedText;
    expect(r.text.length, lessThan(2 * 16384 + 20));
  });

  test('des lignes de 16 384 champs', () {
    final lignes = [
      for (var i = 1; i <= 1000; i++)
        ligne(i, [texte('A$i', 'a'), texte('XFD$i', 'b')]),
    ].join();
    expect(ecritsAvantRefus(lignes, const []),
        lessThanOrEqualTo(maxSafeExtractedChars));
    tropDense(ingestXlsx(classeur(lignes)));
  });

  test('des milliers de plages de colonnes : refusées à la première reprise',
      () {
    final r = ingestXlsx(classeur(ligne(1, [texte('A1', 'a')]),
        avant: '<cols>${'<col min="1" max="16384" hidden="1"/>' * 2}</cols>'));
    expect((r as IngestRefused).code, refusXmlMalforme);
  });
}
