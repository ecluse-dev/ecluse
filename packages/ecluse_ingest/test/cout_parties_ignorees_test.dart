import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:test/test.dart';

import 'support/cout.dart';
import 'support/formats.dart';
import 'zip_test_utils.dart';

/// P2-429 (audit de sécurité run-1) : après l'extraction du corps, la
/// recherche de texte dans les parties non lues (en-têtes, pieds de page,
/// notes, commentaires) passait par deux expressions régulières au coût
/// quadratique sur une entrée hostile :
///
/// - `.docx` : `<w:t>` non fermé suivi d'un long texte sans `<`, dans
///   `word/header1.xml` (deux `[^<]*` autour de `[^<\s]`) ;
/// - `.odt` : `<style:header>` non fermés répétés dans `styles.xml`
///   (`[\s\S]*?` paresseux repris à chaque ouverture).
///
/// La démo appelle `ingestFile` de façon synchrone : un tel fichier gelait
/// toutes ses routes. Coût mesuré par rapport de tailles (P2-100, voir
/// `support/cout.dart`), puis à n = 1 000 000 sous un budget fixe (« Fini
/// quand » de la fiche).
const _ns = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _odtNs = 'urn:oasis:names:tc:opendocument:xmlns:text:1.0';

const _corpsDocx = '<w:document xmlns:w="$_ns"><w:body><w:p><w:r>'
    '<w:t>Corps</w:t></w:r></w:p></w:body></w:document>';
const _corpsOdt = '<office:document-content xmlns:text="$_odtNs">'
    '<office:body><office:text><text:p>Corps</text:p></office:text>'
    '</office:body></office:document-content>';

List<int> _docx(String header) => buildStoredZip({
      'word/document.xml': _corpsDocx,
      'word/header1.xml': header,
    });

List<int> _odt(String styles) => buildStoredZip({
      'mimetype': 'application/vnd.oasis.opendocument.text',
      'content.xml': _corpsOdt,
      'styles.xml': styles,
    });

/// `<w:t>` jamais fermé, suivi de [n] caractères sans `<`.
String _runOuvert(int n) => '<w:hdr xmlns:w="$_ns"><w:p><w:r><w:t>${'a' * n}';

/// [n] `<style:header>` ouverts, jamais fermés.
String _entetesOuverts(int n) => '<office:document-styles xmlns:text="$_odtNs">'
    '${'<style:header>x' * n}';

/// Budget fixe à n = 1 000 000 : le balayage linéaire prend quelques
/// dizaines de millisecondes ; l'ancien motif, des heures. Le budget est
/// large pour une CI chargée.
const _budget = Duration(seconds: 10);

void _dansLeBudget(List<int> zip, String nom) {
  final chrono = Stopwatch()..start();
  final r = ingestFile(zip, filename: nom, formats: tousLesFormats);
  chrono.stop();
  expect(r, isA<IngestedText>());
  expect(chrono.elapsed, lessThan(_budget),
      reason: '$nom : ${chrono.elapsedMilliseconds} ms');
}

void main() {
  group('docx : <w:t> non fermé dans un en-tête', () {
    test('coût linéaire (4 000 -> 16 000)', () async {
      final cache = {
        for (final n in [4000, 16000]) n: _docx(_runOuvert(n))
      };
      await expectCroissanceLineaire((n) {
        ingestFile(cache[n]!, filename: 'a.docx', formats: tousLesFormats);
      }, n: 4000, plancherMs: 20);
    });

    test('n = 1 000 000 sous un budget fixe', () {
      _dansLeBudget(_docx(_runOuvert(1000000)), 'a.docx');
    });

    test('ouvertures « <w:t » sans « > » puis un seul « > » : linéaire',
        () async {
      String xml(int n) => '<w:hdr xmlns:w="$_ns">${'<w:t a ' * n}>';
      final cache = {
        for (final n in [4000, 16000]) n: _docx(xml(n))
      };
      await expectCroissanceLineaire((n) {
        ingestFile(cache[n]!, filename: 'a.docx', formats: tousLesFormats);
      }, n: 4000, plancherMs: 20);
      _dansLeBudget(_docx(xml(1000000)), 'a.docx');
    });

    test('non fermé : rien n\'est signalé (aucun texte lisible)', () {
      final r = ingestFile(_docx(_runOuvert(100)),
          filename: 'a.docx', formats: tousLesFormats) as IngestedText;
      expect(r.warnings, isNot(contains('ignored_parts')));
    });

    test('témoin fermé : signalé', () {
      final r = ingestFile(
          _docx('<w:hdr xmlns:w="$_ns"><w:p><w:r><w:t>${'a' * 100}</w:t>'
              '</w:r></w:p></w:hdr>'),
          filename: 'a.docx',
          formats: tousLesFormats) as IngestedText;
      expect(r.warnings, contains('ignored_parts'));
    });

    for (final (cas, xml, signale) in [
      ('attribut xml:space', '<w:t xml:space="preserve"> Nom </w:t>', true),
      ('espaces seuls', '<w:t>   </w:t>', false),
      ('espace insécable seul', '<w:t> </w:t>', false),
      ('<w:tab/> puis texte hors run', '<w:tab/>Nom</w:t>', false),
      ('<w:tbl> n\'est pas un run', '<w:tbl>Nom</w:t>', false),
      ('run vide puis run plein', '<w:t></w:t><w:t>Nom</w:t>', true),
      // Comportement conservé de l'ancien motif : le texte d'un run doit
      // aller jusqu'à `</w:t>` sans autre balise.
      ('balise dans le run', '<w:t>No<w:br/>m</w:t>', false),
      ('<w:t> auto-fermant puis texte', '<w:t />Nom</w:t>', true),
      ('ouverture coupée par <', '<w:t <w:t>Nom</w:t>', true),
      ('ouverture sans >', '<w:t x="1" Nom', false),
    ]) {
      test('$cas : ${signale ? 'signalé' : 'non signalé'}', () {
        final r = ingestFile(_docx('<w:hdr xmlns:w="$_ns">$xml</w:hdr>'),
            filename: 'a.docx', formats: tousLesFormats) as IngestedText;
        expect(r.warnings.contains('ignored_parts'), signale);
      });
    }
  });

  group('odt : <style:header> non fermés répétés', () {
    test('coût linéaire (4 000 -> 16 000)', () async {
      final cache = {
        for (final n in [4000, 16000]) n: _odt(_entetesOuverts(n))
      };
      await expectCroissanceLineaire((n) {
        ingestFile(cache[n]!, filename: 'a.odt', formats: tousLesFormats);
      }, n: 4000, plancherMs: 20);
    });

    test('n = 1 000 000 sous un budget fixe', () {
      _dansLeBudget(_odt(_entetesOuverts(1000000)), 'a.odt');
    });

    for (final (cas, motif, fin) in [
      ('ouvertures sans « > » puis un « > »', '<style:header a ', '>'),
      ('blocs vides fermés répétés', '<style:header></style:header>', ''),
      ('fermants d\'un nom inconnu', '<style:header></style:headerx>', ''),
    ]) {
      test('$cas : linéaire', () async {
        String xml(int n) => '<office:document-styles xmlns:text="$_odtNs">'
            '${motif * n}$fin';
        final cache = {
          for (final n in [4000, 16000]) n: _odt(xml(n))
        };
        await expectCroissanceLineaire((n) {
          ingestFile(cache[n]!, filename: 'a.odt', formats: tousLesFormats);
        }, n: 4000, plancherMs: 20);
        _dansLeBudget(_odt(xml(250000)), 'a.odt');
      });
    }

    test('non fermés : rien n\'est signalé', () {
      final r = ingestFile(_odt(_entetesOuverts(100)),
          filename: 'a.odt', formats: tousLesFormats) as IngestedText;
      expect(r.warnings, isNot(contains('ignored_parts')));
    });

    for (final (cas, xml, signale) in [
      (
        'témoin fermé',
        '<style:header><text:p>Nom</text:p></style:header>',
        true
      ),
      (
        'pied gauche avec attribut',
        '<style:footer-left style:display="true"><text:p>Nom</text:p>'
            '</style:footer-left>',
        true
      ),
      (
        'en-tête vide puis pied plein',
        '<style:header></style:header><style:footer><text:p>N</text:p>'
            '</style:footer>',
        true
      ),
      (
        'fermeture d\'un autre nom (premier fermant)',
        '<style:header><text:p>Nom</text:p></style:footer-first>',
        true
      ),
      (
        '<style:header-style> sans fermant d\'en-tête',
        '<style:header-style><text:p>Nom</text:p></style:header-style>',
        false
      ),
      (
        '<style:headerx> n\'est pas un en-tête',
        '<style:headerx><text:p>Nom</text:p></style:headerx>',
        false
      ),
      (
        'en-tête vide',
        '<style:header><text:p>  </text:p></style:header>',
        false
      ),
    ]) {
      test('$cas : ${signale ? 'signalé' : 'non signalé'}', () {
        final r = ingestFile(
            _odt('<office:document-styles xmlns:text="$_odtNs">$xml'
                '</office:document-styles>'),
            filename: 'a.odt',
            formats: tousLesFormats) as IngestedText;
        expect(r.warnings.contains('ignored_parts'), signale);
      });
    }
  });
}
