import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';
import 'zip_test_utils.dart';

/// P2-865 (décision 239) : un tableur dont aucune valeur n'est lue rend un
/// texte **vide**. La mesure P2-848 (`agent/specs/P2-848.md`, § 1) a montré que
/// la page disait « rien ne sera envoyé » puis envoyait « Feuille 1 ».
/// Contenus inventés.
IngestedText _xlsx(List<int> octets) =>
    ingestFile(octets, filename: 'a.xlsx', formats: {IngestFormat.xlsx})
        as IngestedText;

IngestedText _ods(List<int> octets) => lisOds(octets) as IngestedText;

const _noms = 'noms_de_feuilles_non_transmis';

void main() {
  group('xlsx sans valeur lue : texte vide, « empty »', () {
    final cas = <String, List<int>>{
      'classeur neuf': classeur(''),
      'cellules faites de blancs':
          classeur(ligne(1, [texte('A1', '    '), texte('B1', ' \t ')])),
      'cellules mises en forme, sans valeur':
          classeur(ligne(1, ['<c r="A1" s="0"/>', '<c r="B1"/>'])),
      'plusieurs feuilles vides': buildStoredZip(
          partiesClasseur([const FeuilleTest(''), const FeuilleTest('')])),
    };
    for (final MapEntry(key: nom, value: octets) in cas.entries) {
      test(nom, () {
        final t = _xlsx(octets);
        expect(t.text, isEmpty);
        expect(t.warnings, ['empty']);
      });
    }

    test('image seule : la partie non lue reste signalée', () {
      final p = partiesClasseur([const FeuilleTest('')])
        ..['xl/media/image1.png'] = 'image fictive';
      final t = _xlsx(buildStoredZip(p));
      expect(t.text, isEmpty);
      expect(t.warnings, ['empty', 'ignored_parts']);
    });

    test('texte en feuille masquée seulement : le masqué reste compté', () {
      final t = _xlsx(buildStoredZip(partiesClasseur([
        const FeuilleTest(''),
        FeuilleTest(ligne(1, [texte('A1', 'Valeur fictive')]), etat: 'hidden'),
      ])));
      expect(t.text, isEmpty);
      expect(t.warnings, ['empty', 'contenu_masque_non_lu:1']);
    });
  });

  group('ods sans valeur lue : texte vide, « empty »', () {
    final cas = <String, List<int>>{
      'sans cellule remplie': classeurOds(''),
      'cellules faites de blancs': classeurOds(
          ligneOds([caseOds('<text:p><text:s text:c="4"/></text:p>')])),
      'cellules et paragraphes sans texte':
          classeurOds(ligneOds([caseOds('<text:p/>'), videsOds(3)])),
    };
    for (final MapEntry(key: nom, value: octets) in cas.entries) {
      test(nom, () {
        final t = _ods(octets);
        expect(t.text, isEmpty);
        expect(t.warnings, ['empty']);
      });
    }
  });

  group('une seule valeur : rendu inchangé', () {
    test('xlsx, avec une feuille vide à côté', () {
      final t = _xlsx(buildStoredZip(partiesClasseur([
        const FeuilleTest(''),
        FeuilleTest(ligne(1, [texte('A1', 'seule')])),
      ])));
      expect(t.text, 'Feuille 1\n\nFeuille 2\nseule\n');
      expect(t.warnings, ['$_noms:2']);
    });

    test('ods', () {
      final t = _ods(classeurOds(ligneOds([texteOds('seule')])));
      expect(t.text, 'Feuille 1\nseule\n');
      expect(t.warnings, ['$_noms:1']);
    });
  });
}
