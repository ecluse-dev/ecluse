import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'zip_test_utils.dart';

/// P2-876 (décisions 242-243) : un `docProps/custom.xml` vide, ajouté par
/// LibreOffice, ne doit pas déclencher `ignored_parts`. Une propriété, un
/// contenu invalide ou un fichier trop gros gardent l'avertissement.
/// Contenus inventés.
IngestedText _lu(List<int> octets) =>
    ingestFile(octets, filename: 'a.xlsx', formats: {IngestFormat.xlsx})
        as IngestedText;

const _custom = 'docProps/custom.xml';
const _ns =
    'http://schemas.openxmlformats.org/officeDocument/2006/custom-properties';

List<int> _classeurAvecCustom(String contenu) {
  final p = partiesClasseur([
    FeuilleTest(ligne(1, [texte('A1', 'Valeur')]))
  ])
    ..[_custom] = contenu;
  return buildStoredZip(p);
}

void main() {
  group('docProps/custom.xml sans propriété : pas d\'ignored_parts', () {
    test('vide avec balise fermante', () {
      final t =
          _lu(_classeurAvecCustom('<Properties xmlns="$_ns"></Properties>'));
      expect(t.warnings, isNot(contains('ignored_parts')));
      expect(t.text, contains('Valeur'));
    });

    test('déclaration XML et second espace de noms, comme LibreOffice', () {
      final t = _lu(_classeurAvecCustom(
          '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
          '<Properties xmlns="$_ns" xmlns:vt="http://schemas.openxmlformats.org'
          '/officeDocument/2006/docPropsVTypes"></Properties>'));
      expect(t.warnings, isNot(contains('ignored_parts')));
    });

    test('vide en balise auto-fermante', () {
      final t = _lu(_classeurAvecCustom('<Properties xmlns="$_ns"/>'));
      expect(t.warnings, isNot(contains('ignored_parts')));
      expect(t.text, contains('Valeur'));
    });
  });

  group('docProps/custom.xml : l\'avertissement reste', () {
    test('au moins une propriété', () {
      final t = _lu(_classeurAvecCustom('<Properties xmlns="$_ns" xmlns:vt='
          '"http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">'
          '<property fmtid="{D5CDD505-2E9C-101B-9397-08002B2CF9AE}" '
          'pid="2" name="NomFictif"><vt:lpwstr>v</vt:lpwstr></property>'
          '</Properties>'));
      expect(t.warnings, contains('ignored_parts'));
    });

    test('contenu invalide', () {
      final t = _lu(_classeurAvecCustom('<<<pas du xml'));
      expect(t.warnings, contains('ignored_parts'));
    });

    // Contenus que l'essai de relecture faisait écarter en silence.
    final autres = {
      'texte sans propriété':
          '<Properties xmlns="$_ns">Nom Fictif</Properties>',
      'autre balise': '<Properties xmlns="$_ns"><note>x</note></Properties>',
      'commentaire':
          '<Properties xmlns="$_ns"><!-- Nom Fictif --></Properties>',
      'préfixe interne': '<Properties xmlns="$_ns" xmlns:x="$_ns">'
          '<x:property name="a"/></Properties>',
      'DTD': '<!DOCTYPE x [<!ENTITY a "b">]><Properties xmlns="$_ns"/>',
      'imbrication profonde': '<Properties xmlns="$_ns">${'<a>' * 200000}'
          '${'</a>' * 200000}</Properties>',
    };
    for (final MapEntry(key: nom, value: contenu) in autres.entries) {
      test(nom, () {
        expect(_lu(_classeurAvecCustom(contenu)).warnings,
            contains('ignored_parts'));
      });
    }
  });
}
