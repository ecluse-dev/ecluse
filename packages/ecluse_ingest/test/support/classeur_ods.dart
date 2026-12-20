import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/ods_extractor.dart';

import '../zip_test_utils.dart';
import 'classeur.dart' show xmlDe;

/// Classeurs `.ods` fabriqués en mémoire pour les tests (P2-816). Contenus
/// inventés, aucun fichier réel.
const _odf = 'urn:oasis:names:tc:opendocument:xmlns';
const espacesDeTest = 'xmlns:office="$_odf:office:1.0" '
    'xmlns:table="$_odf:table:1.0" xmlns:text="$_odf:text:1.0" '
    'xmlns:style="$_odf:style:1.0" xmlns:calcext="urn:calcext"';
const typeOds = 'application/vnd.oasis.opendocument.spreadsheet';

/// Lit [octets]. `IngestFormat` n'a pas encore de valeur pour le `.ods` : le
/// format du résultat ne sert pas ici.
IngestResult lisOds(List<int> octets) =>
    ingestOds(octets, format: IngestFormat.xlsx);

/// Une feuille ; [contenu] suit `<table:table>` (colonnes, puis lignes).
String feuilleOds(String contenu, {String nom = 'F1', String style = ''}) =>
    '<table:table table:name="${xmlDe(nom)}"'
    '${style.isEmpty ? '' : ' table:style-name="$style"'}>'
    '$contenu</table:table>';

/// Parties d'un classeur dont `<office:spreadsheet>` vaut [corps].
Map<String, String> partiesOds(String corps, {String styles = ''}) => {
      'mimetype': typeOds,
      'META-INF/manifest.xml': '<manifest:manifest xmlns:manifest="m"/>',
      'content.xml': '<?xml version="1.0"?><office:document-content '
          '$espacesDeTest><office:automatic-styles>$styles'
          '</office:automatic-styles><office:body><office:spreadsheet>$corps'
          '</office:spreadsheet></office:body></office:document-content>',
    };

/// Classeur d'une seule feuille.
List<int> classeurOds(String contenu, {String styles = ''}) =>
    buildStoredZip(partiesOds(feuilleOds(contenu), styles: styles));

/// Ligne faite de [cases].
String ligneOds(List<String> cases, [String attributs = '']) =>
    '<table:table-row$attributs>${cases.join()}</table:table-row>';

/// Case au contenu [corps].
String caseOds(String corps, [String attributs = '']) =>
    '<table:table-cell$attributs>$corps</table:table-cell>';

/// Case de texte.
String texteOds(String valeur, [String attributs = '']) => caseOds(
    '<text:p>${xmlDe(valeur)}</text:p>',
    ' office:value-type="string"$attributs');

/// Case de type [type] : [valeur] stockée, [affiche] montré.
String valeurOds(String type, String valeur, String affiche,
        [String attributs = '']) =>
    caseOds(
        '<text:p>${xmlDe(affiche)}</text:p>',
        ' office:value-type="$type" office:'
            '${const {
          'date',
          'time',
          'boolean'
        }.contains(type) ? '$type-' : ''}'
            'value="$valeur"$attributs');

/// [n] cases vides.
String videsOds(int n) =>
    '<table:table-cell table:number-columns-repeated="$n"/>';
