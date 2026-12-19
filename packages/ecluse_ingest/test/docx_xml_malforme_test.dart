import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-670 (constat annexe de P2-663, règle 4) : un `word/document.xml`
/// tronqué ou mal formé, dans un ZIP sain, était lu sans signal. Le texte
/// coupé n'était ni extrait ni signalé : l'utilisateur croyait le document
/// entier traité. Chaque variante doit être refusée avec le motif fixe
/// existant, sans aucune valeur du document.
///
/// Données synthétiques : nom inventé, NIR à clé calculée (clé 91).
const String _p1 = '<w:p><w:r><w:t>Mme Ginette Valcourbe est suivie.</w:t>'
    '</w:r></w:p>';
const String _p2 = '<w:p><w:r><w:t xml:space="preserve">NIR 1 85 05 78 '
    '006 084 91, dossier ouvert.</w:t></w:r></w:p>';
const String _entete = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<w:document xmlns:w="http://schemas.openxmlformats.org/'
    'wordprocessingml/2006/main"><w:body>';
const String _fin = '</w:body></w:document>';
const String _sain = '$_entete$_p1$_p2$_fin';

const String _motif = 'Fichier .docx refusé : contenu XML de '
    '« word/document.xml » malformé (entité ou balise illisible).';

const List<String> _canaris = [
  'ginette',
  'valcourbe',
  '1 85 05',
  '006 084',
  'dossier',
  'suivie',
];

IngestResult _ingere(String documentXml) =>
    ingestFile(buildStoredZip({'word/document.xml': documentXml}),
        filename: 'f.docx', formats: tousLesFormats);

void main() {
  test('témoin : le document sain est lu en entier', () {
    final r = _ingere(_sain);
    expect(r, isA<IngestedText>());
    expect(
        (r as IngestedText).text,
        'Mme Ginette Valcourbe est suivie.\nNIR 1 85 05 78 006 084 91, '
        'dossier ouvert.\n');
    expect(r.warnings, isEmpty);
  });

  final coupeW2 = _sain.indexOf('006 084');
  final coupeW1 = _sain.indexOf('Valcourbe');
  final variantes = <String, String>{
    'coupé juste après le 1er paragraphe': '$_entete$_p1',
    'coupé au milieu d\'un w:t du 2e paragraphe': _sain.substring(0, coupeW2),
    'coupé au milieu du 1er w:t': _sain.substring(0, coupeW1),
    'racine non fermée, balise fermante fausse': '$_entete$_p1$_p2</w:bodx>',
    'balise fermante qui ne correspond pas': '$_entete$_p1'
        '<w:p><w:r><w:t>Valcourbe</w:r></w:t></w:p>$_fin',
    'fermante sans ouvrante': '$_entete$_p1</w:p>$_p2$_fin',
    'balise ouverte jamais fermée par « > »': '$_entete$_p1<w:p$_fin',
    'commentaire non fermé': '$_entete$_p1<!-- Valcourbe $_p2$_fin',
    'instruction de traitement non fermée': '<?xml version="1.0" $_p1',
  };

  for (final MapEntry(key: nom, value: xml) in variantes.entries) {
    test('refus : $nom', () {
      final r = _ingere(xml);
      expect(r, isA<IngestRefused>(), reason: nom);
      final motif = (r as IngestRefused).reason;
      expect(motif, _motif);
      for (final c in _canaris) {
        expect(motif.toLowerCase(), isNot(contains(c)));
      }
    });
  }

  group('restent lus (pas de faux refus)', () {
    final lus = <String, String>{
      'fragments sans racine unique (tests existants)': '$_p1$_p2',
      'commentaire et instruction bien fermés':
          '$_entete<!-- note --><?pi x?>$_p1$_p2$_fin',
      'balises vides et attributs avec « > » entre guillemets':
          '$_entete<w:p><w:pPr><w:jc w:val="a>b"/></w:pPr>'
              '<w:r><w:t>Texte.</w:t></w:r></w:p>$_fin',
      'DOCTYPE avec sous-ensemble interne': '<?xml version="1.0"?>'
          '<!DOCTYPE w:document [<!ELEMENT e ANY>]>'
          '${_entete.substring(_entete.indexOf('<w:document'))}$_p1$_fin',
    };
    for (final MapEntry(key: nom, value: xml) in lus.entries) {
      test(nom, () => expect(_ingere(xml), isA<IngestedText>(), reason: nom));
    }
  });
}
