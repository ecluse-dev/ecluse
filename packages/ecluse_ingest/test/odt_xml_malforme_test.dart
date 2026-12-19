import 'dart:math';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:test/test.dart';

import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-787 (défaut mesuré par P2-785, règle 4) : un `content.xml` coupé ou mal
/// emboîté, dans un ZIP sain, était lu en perdant du texte, le plus souvent
/// sans avertissement. Même contrôle que pour le `.docx` (P2-670) : refus avec
/// un motif fixe, sans aucune valeur du document.
///
/// Données synthétiques : nom inventé, NIR à clé calculée (clé 91).
const String _p1 = '<text:p>Mme Ginette Valcourbe est suivie.</text:p>';
const String _p2 = '<text:p>NIR <text:span text:style-name="T1">1 85 05 78 '
    '006 084 91</text:span>, dossier ouvert.</text:p>';
const String _racine = '<office:document-content '
    'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0">'
    '<office:body><office:text>';
const String _entete = '<?xml version="1.0" encoding="UTF-8"?>$_racine';
const String _fin = '</office:text></office:body></office:document-content>';
const String _sain = '$_entete$_p1$_p2$_fin';

const String _motif = 'Fichier .odt refusé : contenu XML de '
    '« content.xml » malformé (entité ou balise illisible).';

IngestResult _ingere(String contentXml) => ingestFile(
    buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': contentXml,
    }),
    filename: 'f.odt',
    formats: tousLesFormats);

void _attendRefus(String xml, String cas) {
  final r = _ingere(xml);
  expect(r, isA<IngestRefused>(), reason: cas);
  // Égalité stricte : le motif est fixe, il ne peut rien citer du document.
  expect((r as IngestRefused).reason, _motif, reason: cas);
  expect(r.code, refusXmlMalforme, reason: cas);
}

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

  test('200 documents coupés au hasard (graine 42) : tous refusés', () {
    final alea = Random(42);
    final xml = '$_entete${[
      for (var i = 1; i <= 12; i++)
        '<text:p>Paragraphe $i de Valcourbe.'
            '</text:p>'
    ].join()}$_fin';
    // La coupure tombe après l'ouverture de la racine commencée : avant, il
    // ne reste qu'un prologue, sans texte à perdre.
    final debut = xml.indexOf('<office:') + 1;
    final lus = <int>[
      for (var i = 0; i < 200; i++)
        if (debut + alea.nextInt(xml.length - debut) case final coupe
            when _ingere(xml.substring(0, coupe)) is! IngestRefused)
          coupe
    ];
    expect(lus, isEmpty, reason: '${lus.length} / 200 lus malgré la coupure');
  });

  final variantes = <String, String>{
    'exemple de P2-785 : paragraphe sans fermeture':
        '<text:p>debut</text:p><text:p>suite',
    'coupé juste après le 1er paragraphe': '$_entete$_p1',
    'coupé au milieu d\'un style du 2e paragraphe':
        _sain.substring(0, _sain.indexOf('006 084')),
    'balises croisées': '$_entete<text:p><text:span>Mme</text:p> Valcourbe'
        '</text:span>$_fin',
    'cellule de tableau non fermée': '$_entete<table:table><table:table-row>'
        '<table:table-cell>$_p1</table:table-row></table:table>$_fin',
    'fermante sans ouvrante': '$_entete$_p1</text:p>$_p2$_fin',
    'balise ouverte jamais fermée par « > »': '$_entete$_p1<text:p$_fin',
    'commentaire non fermé': '$_entete$_p1<!-- Valcourbe $_p2$_fin',
  };
  for (final MapEntry(key: nom, value: xml) in variantes.entries) {
    test('refus : $nom', () => _attendRefus(xml, nom));
  }

  group('restent lus, texte exact (pas de faux refus)', () {
    final lus = <String, (String, String)>{
      'liste': (
        '<text:list><text:list-item><text:p>Un</text:p></text:list-item>'
            '<text:list-item><text:p>Deux</text:p></text:list-item>'
            '</text:list>',
        'Un\nDeux\n',
      ),
      'tableau, cellule vide': (
        '<table:table><table:table-row><table:table-cell><text:p>Nom</text:p>'
            '</table:table-cell><table:table-cell/><table:table-cell>'
            '<text:p>Service</text:p></table:table-cell></table:table-row>'
            '</table:table>',
        'Nom\t\tService\n',
      ),
      'paragraphe vide, tabulation, saut de ligne': (
        '<text:p/><text:p>A<text:tab/>B<text:line-break/>C</text:p>',
        '\nA\tB\nC\n',
      ),
      'commentaire, instruction, attribut avec « > »': (
        '<!-- note --><?pi x?><text:sequence-decls text:n="a>b"/>$_p1',
        'Mme Ginette Valcourbe est suivie.\n',
      ),
    };
    for (final MapEntry(key: nom, value: (corps, attendu)) in lus.entries) {
      test(nom, () {
        final r = _ingere('$_entete$corps$_fin');
        expect(r, isA<IngestedText>(), reason: nom);
        expect((r as IngestedText).text, attendu, reason: nom);
      });
    }
  });
}
