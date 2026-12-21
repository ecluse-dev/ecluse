import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/ods_xml.dart';
import 'package:ecluse_ingest/src/xlsx_xml.dart'
    show ContexteTableur, TexteBorne;
import 'package:ecluse_ingest/src/zip_guard.dart';
import 'package:test/test.dart';

import 'support/classeur_ods.dart';

/// P2-816, spec P2-809 § 6 : un petit fichier ne fait pas produire un texte
/// démesuré. Dans un `.ods`, les répétitions suffisent : quelques octets
/// demandent 17 milliards de cases. Le travail est compté en caractères écrits,
/// sans horloge.
void main() {
  /// Refus attendu ; l'écriture s'est arrêtée au plafond.
  void tropDense(String contenu) {
    expect((lisOds(classeurOds(contenu)) as IngestRefused).code,
        refusArchiveTropDense);
    final sortie = TexteBorne();
    expect(
        () => ecrisClasseurOds(
            lisXmlOds(partiesOds(feuilleOds(contenu))['content.xml']!,
                racine: 'office:document-content'),
            null,
            ContexteTableur(
                chaines: const [], formats: const [], date1904: false),
            sortie),
        throwsA(isA<ExtractedTextTooLong>()));
    expect(sortie.longueur, lessThanOrEqualTo(maxSafeExtractedChars));
  }

  const toutesColonnes = ' table:number-columns-repeated="16384"';
  const toutesLignes = ' table:number-rows-repeated="1048576"';

  test('une longue valeur répétée sur des milliers de cases', () {
    tropDense(ligneOds([texteOds('a' * 100000, toutesColonnes)]));
  });

  test('une valeur répétée sur toute la feuille', () {
    tropDense(ligneOds([texteOds('a', toutesColonnes)], toutesLignes));
  });

  test('une ligne de 16 384 champs répétée', () {
    tropDense(ligneOds(
        [texteOds('a'), videsOds(16382), texteOds('b')], toutesLignes));
  });

  test('des milliards d\'espaces, en une case ou feuille après feuille', () {
    tropDense(ligneOds([
      caseOds('<text:p>a<text:s text:c="999999999999"/>b</text:p>'),
    ]));
    // Chaque feuille tient sous le plafond, et aucune n'écrit ces espaces.
    final feuille = feuilleOds(
        ligneOds([caseOds('<text:p><text:s text:c="1500000"/></text:p>')]));
    expect(
        () => ecrisClasseurOds(
            lisXmlOds(partiesOds(feuille * 2)['content.xml']!,
                racine: 'office:document-content'),
            null,
            ContexteTableur(
                chaines: const [], formats: const [], date1904: false),
            TexteBorne()),
        throwsA(isA<ExtractedTextTooLong>()));
  });

  test('date au texte affiché démesuré : rendu signalé, pas fouillé', () {
    final r = lisOds(
            classeurOds(ligneOds([valeurOds('date', '1950-03-12', '1' * 256)])))
        as IngestedText;
    expect(r.text, 'Feuille 1\n${'1' * 256}\n');
    expect(r.warnings,
        ['formats_non_appliques', 'noms_de_feuilles_non_transmis:1']);
  });

  test('deux valeurs aux coins opposés : deux lignes, pas 17 milliards', () {
    final r = lisOds(classeurOds([
      ligneOds([texteOds('a')]),
      ligneOds([videsOds(16384)], ' table:number-rows-repeated="1048574"'),
      ligneOds([videsOds(16383), texteOds('b')]),
    ].join())) as IngestedText;
    expect(r.text.length, lessThan(2 * 16384 + 20));
  });

  test('valeur masquée répétée : comptée sans être déroulée', () {
    final r = lisOds(classeurOds(ligneOds([texteOds('a')]) +
        ligneOds([texteOds('x', toutesColonnes)],
            '$_masquee table:number-rows-repeated="1048575"'))) as IngestedText;
    expect(r.text, 'Feuille 1\na\n');
    expect(r.warnings, [
      'contenu_masque_non_lu:${16384 * 1048575}',
      'noms_de_feuilles_non_transmis:1'
    ]);
  });
}

const _masquee = ' table:visibility="collapse"';
