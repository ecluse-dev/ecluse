/// P2-1577 : un PDF imprimé par un navigateur soude les dernières cellules de
/// l'en-tête. La colonne « Date de naissance » n'est plus reconnue et les dates
/// repartaient en clair, sans avertissement. Données inventées.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:ecluse_ingest/src/pdf/pdf_text_source.dart';
import 'package:test/test.dart';

final class _Source implements PdfTextSource {
  _Source(this.doc);
  final PdfOpenDocument doc;
  @override
  PdfOpenDocument open(Uint8List bytes) => doc;
}

final class _Doc implements PdfOpenDocument {
  _Doc(this.texte);
  final String texte;
  @override
  bool get isEncrypted => false;
  @override
  int get pageCount => 1;
  @override
  PdfPageInfo page(int index) => PdfPageInfo(
        text: texte,
        hasContent: true,
        hasImage: false,
        hasInvisibleText: false,
        hasTextOperators: true,
        hasDoubtfulColumns: false,
      );
  @override
  PdfExtras extras(bool Function() expired) => const PdfExtras();
}

/// Structure minimale acceptée par le contrôle préalable.
final Uint8List _pdf =
    Uint8List.fromList(utf8.encode('%PDF-1.4\nxref\n0 1\n0000000000 65535 f \n'
        'trailer\n<< /Size 1 >>\nstartxref\n9\n%%EOF\n'));

IngestResult _lire(String texte) =>
    ingestPdf(_pdf, source: _Source(_Doc(texte)));

void main() {
  void refuse(String nom, String texte) {
    test('refusé : $nom', () {
      final r = _lire(texte);
      expect(r, isA<IngestRefused>());
      r as IngestRefused;
      expect(r.code, pdfRefusalUnreadableText);
      expect(r.reason, contains('naissance'));
      expect(r.reason, isNot(contains('Tassvaux')));
      expect(r.reason, isNot(contains('1961')));
    });
  }

  void lu(String nom, String texte) {
    test('lu : $nom', () => expect(_lire(texte), isA<IngestedText>()));
  }

  refuse(
    'en-tête soudé, une cellule par nom',
    'Planning\n'
        'Agent\tMatricule Date de naissance Lun 05/10 Mar 06/10\n'
        'Tassvaux Karim\tA19262\t11/08/1961\tRTT\tMatin\n'
        'Gauvoni Nadia\tA74435\t11/04/1975\tSoir\tRTT',
  );
  refuse(
    'en-tête soudé, une seule rangée',
    'Nom\tPrénom Matricule Né(e) le Lundi\n'
        'Tassvaux\tKarim\tA19262\t11/08/1961\tRTT',
  );
  refuse(
    'en-tête sans aucune tabulation',
    'Agent Matricule DDN Lundi Mardi\n'
        'Tassvaux Karim\tA19262\t11/08/1961\tRTT\tMatin',
  );
  refuse(
    'en-tête soudé dont les jours portent une date entière',
    'Agent\tMatricule Date de naissance Lun 05/10/2026 Mar 06/10/2026\n'
        'Tassvaux Karim\tA19262\t11/08/1961\tRTT\tMatin',
  );
  refuse(
    'en-tête juste mais une rangée soudée',
    'Agent\tMatricule\tDate de naissance\tLundi\n'
        'Tassvaux Karim\tA19262\t11/08/1961\tRTT\n'
        'Gauvoni Nadia A74435\t11/04/1975\tSoir',
  );
  lu(
    'tableau bien découpé',
    'Agent\tMatricule\tDate de naissance\tEntrée\n'
        'Tassvaux Karim\tA19262\t11/08/1961\t01/02/2001\n'
        'Gauvoni Nadia\tA74435\t\t01/03/2004',
  );
  lu(
    'lettre à une seule date',
    'Objet\tvotre dossier\n'
        'Date de naissance : 11/08/1961\n'
        'Nous vous recevrons le 12/03/2026.',
  );
  lu(
    'formulaire à deux colonnes',
    'Date de naissance\t11/08/1961\n'
        'Lieu de naissance\tDole\n'
        'Date d\'entrée\t01/02/2020',
  );
  lu(
    'lieu de naissance, autre date en colonne',
    'Nom\tLieu de naissance\tEntrée\n'
        'Tassvaux\tDole\t01/02/2020',
  );
  lu(
    'tableau sans rapport après une ligne vide',
    'Merci d\'indiquer votre date de naissance.\n\n'
        'Date\tActe\tSoignant\n'
        '12/03/2026\tPansement\tQuorvaux',
  );

  // P2-1597 : LibreOffice coupe « Date de naissance » sur deux lignes, que la
  // détection sait recoller (P2-1391). La garde refusait ces listes.
  const coupe = 'Nom\tPrénom\tDate de \t\t\n'
      'naissance\t\t\tChambre\tMédecin\n';
  const rangee = 'Tassvaux\tKarim\t11/08/1961\t101\tDr Quorvaux\n';

  lu(
      'en-tête coupé sur deux lignes',
      '$coupe$rangee'
          'Gauvoni\tNadia\t\t102\tDr Quorvaux');
  lu(
    'en-tête coupé après « Date »',
    'Nom\tPrénom\tDate \t\t\n'
        'de naissance\t\t\tChambre\tMédecin\n'
        '$rangee',
  );
  lu(
    'en-tête coupé répété sur la page suivante',
    '$coupe$rangee\n$coupe$rangee',
  );
  refuse(
    'en-tête coupé, date hors de sa colonne',
    '$coupe$rangee'
        'Gauvoni\tNadia\t102\t11/04/1961\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, seconde date sur la rangée',
    '${coupe}Tassvaux\tKarim\t12/03/2001\t11/08/1961\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, date suivie de texte',
    '${coupe}Tassvaux\tKarim\t11/08/1961 à Dole\t101\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, date entourée d\'espaces insécables',
    '${coupe}Tassvaux\tKarim\t\u00A011/08/1961\t101\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, rangée d\'un autre nombre de colonnes',
    '${coupe}Tassvaux Karim\tA19262\t11/08/1961\t101',
  );
  refuse(
    'en-tête coupé, tableau interrompu par une ligne sans tabulation',
    '$coupe${rangee}Page 1\n'
        'Gauvoni\tNadia\t11/04/1961\t102\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, guillemet dans une rangée',
    '${coupe}Tassvaux\t"Karim\t11/08/1961\t101\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, rangées d\'une page suivante sans en-tête',
    '$coupe$rangee\n'
        'Gauvoni\tNadia\t11/04/1961\t102\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, date sur une ligne sans tabulation après le tableau',
    '$coupe$rangee'
        'Gauvoni Nadia 11/04/1961',
  );
  refuse(
    'en-tête coupé, date sur une rangée à deux cellules',
    '$coupe$rangee'
        'Gauvoni Nadia\t11/04/1961',
  );
  refuse(
    'en-tête coupé, ligne « né le » puis page sans en-tête',
    '$coupe$rangee'
        'Merci de vérifier « né le »\n\n'
        'Gauvoni\tNadia\t11/04/1961\t102\tDr Quorvaux',
  );
  refuse(
    'second en-tête coupé à une autre colonne',
    '$coupe$rangee'
        'Nom\tDate de \t\t\t\n'
        'naissance\t\t\t\t\n'
        'Gauvoni\t11/04/1961\t\t102\tDr Quorvaux',
  );

  // Sonde de #2255 : des formes de date que la garde ne lisait pas passaient
  // sur une rangée décalée ou hors tableau.
  for (final date in const [
    '11 avril 1961',
    '11 04 1961',
    '11041961',
    '11 / 04 / 1961',
    '11‑04‑1961',
    '11–04–1961',
    '11-avril-1961',
    '1er avril 1961',
    '11 avr. 61',
    '11\u00A0avril\u00A01961',
    '11 / 04/1961',
    '11. 04. 1961',
    '11／04／1961',
    'le 11 avril 1961',
    '11 AVRIL 1961',
    'onze avril 1961',
    '110461',
  ]) {
    refuse(
      'en-tête coupé, « $date » dans une autre colonne',
      '$coupe$rangee'
          'Gauvoni\tNadia\t102\t$date\tDr Quorvaux',
    );
    refuse(
      'en-tête coupé, « $date » sur une page sans en-tête',
      '$coupe$rangee\n'
          'Liste (suite)\n'
          'Gauvoni\tNadia\t$date\t102\tDr Quorvaux',
    );
    refuse(
      'en-tête coupé, « $date » hors tableau',
      '$coupe$rangee\n'
          'Gauvoni Nadia\t$date',
    );
  }
  refuse(
    'en-tête coupé, date à retour chariot au milieu de la ligne',
    '$coupe$rangee'
        'Gauvoni\tNadia\t11/04/1961\r\t102\tDr Quorvaux',
  );
  refuse(
    'en-tête coupé, date éclatée sur trois cellules',
    '$coupe$rangee'
        'Gauvoni\tNadia\t\t11\t04\t1961',
  );
  refuse(
    'en-tête coupé, colonne « Dâte de » avant « Date de » : la détection '
        'masque la première',
    'Nom\tDâte de\tDate de \t\t\n'
        'naissance\t\t\t\tChambre\n'
        'Gauvoni\t\t11/04/1961\t102\tDr Quorvaux',
  );
  lu(
    'en-tête coupé, fins de ligne Windows, matricule, titre de page sans date',
    'Liste des résidents\r\n'
        'Nom\tPrénom\tDate de \t\t\r\n'
        'naissance\t\t\tMatricule\tChambre\r\n'
        'Tassvaux\tKarim\t11/08/1961\tA19262\t101\r\n',
  );
  lu(
    'en-tête coupé sans aucune rangée, pied daté : lu comme avant',
    '$coupe\nFait à Dole, le 12/03/2026',
  );
  refuse(
    'en-tête coupé, précédé d\'un autre que la détection lirait par virgules',
    'Réf,Date de,\n'
        'x,naissance\n'
        '$coupe$rangee',
  );
  refuse(
    'en-tête coupé, précédé d\'un autre à point-virgule',
    'a\tDate de\tb;c\n'
        'naissance\tx\n'
        '$coupe$rangee',
  );
}
