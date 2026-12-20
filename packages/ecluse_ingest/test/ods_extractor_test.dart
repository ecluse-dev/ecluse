import 'dart:convert';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/ods_extractor.dart';
import 'package:ecluse_ingest/src/xlsx_extractor.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'support/classeur_ods.dart';
import 'zip_test_utils.dart';

/// P2-816 : chaque ligne du § 4 de `agent/specs/P2-809.md` a son test. Contenus
/// inventés, classeurs fabriqués en mémoire.
IngestedText _lu(List<int> octets) {
  final r = lisOds(octets);
  expect(r, isA<IngestedText>(), reason: r is IngestRefused ? r.reason : null);
  return r as IngestedText;
}

IngestRefused _refuse(List<int> octets, [String? code]) {
  final r = lisOds(octets);
  expect(r, isA<IngestRefused>());
  expect((r as IngestRefused).code, code, reason: r.reason);
  // Le filet de sécurité d'`ingestFile` masquerait un oubli du lecteur.
  expect(r.reason, isNot(contains('erreur interne')));
  expect(r.reason, isNot(contains('Zeltner')));
  return r;
}

const _collapse = ' table:visibility="collapse"';

void main() {
  test('non activé : refusé ; activé : lu', () {
    final octets = classeurOds(ligneOds([texteOds('Bonjour')]));
    for (final formats in [
      formatsParDefaut,
      {...formatsParDefaut, ...formatsBureautiques, IngestFormat.xlsx},
    ]) {
      final r = ingestFile(octets, filename: 'a.ods', formats: formats);
      expect((r as IngestRefused).code, refusFormatNonActive);
    }
    expect(_lu(octets).text, 'Feuille : F1\nBonjour\n');
    expect(_lu(octets).format, IngestFormat.ods);
  });

  group('texte rendu', () {
    test('ordre du classeur, nom de feuille lu, une ligne vide entre deux', () {
      final t = _lu(buildStoredZip(partiesOds([
        feuilleOds(ligneOds([texteOds('un')]), nom: 'Suivi & co'),
        feuilleOds('', nom: 'Vide'),
        feuilleOds(ligneOds([texteOds('deux')]), nom: 'Zoé'),
      ].join())));
      expect(t.text,
          'Feuille : Suivi & co\nun\n\nFeuille : Vide\n\nFeuille : Zoé\ndeux\n');
      expect(t.warnings, isEmpty);
    });

    test('même largeur partout ; cases et lignes vides répétées', () {
      final t = _lu(classeurOds([
        ligneOds([videsOds(16384)], ' table:number-rows-repeated="3"'),
        ligneOds([
          videsOds(1), texteOds('a'), texteOds('b'), texteOds('c'), //
          videsOds(16380)
        ]),
        ligneOds([videsOds(2), texteOds('d')]),
        ligneOds([videsOds(9)], ' table:number-rows-repeated="1000"'),
        ligneOds([videsOds(3), valeurOds('float', '5', '5')]),
        ligneOds([videsOds(16384)], ' table:number-rows-repeated="1000000"'),
      ].join()));
      expect(t.text, 'Feuille : F1\na\tb\tc\n\td\t\n\n\t\t5\n');
      expect(t.warnings, isEmpty);
    });

    test('case et ligne répétées : écrites autant de fois', () {
      final t = _lu(classeurOds(ligneOds([
        texteOds('a', ' table:number-columns-repeated="3"'),
        texteOds('b'),
      ], ' table:number-rows-repeated="2"')));
      expect(t.text, 'Feuille : F1\na\ta\ta\tb\na\ta\ta\tb\n');
    });

    test('groupes et en-têtes répétés à l\'impression : lus', () {
      final t = _lu(classeurOds('<table:table-header-rows>'
          '${ligneOds([texteOds('a')])}</table:table-header-rows>'
          '<table:table-row-group><table:table-rows>'
          '${ligneOds([texteOds('b')])}</table:table-rows>'
          '</table:table-row-group>'));
      expect(t.text, 'Feuille : F1\na\nb\n');
    });

    test('mise en forme dans l\'ordre, paragraphes et tabulation réunis', () {
      final t = _lu(classeurOds(ligneOds([
        caseOds('<text:p>Odile <text:span>Bran<text:span>chu</text:span>'
            '</text:span> vue</text:p><text:p>le<text:tab/>soir'
            '<text:line-break/>x<text:s text:c="2"/>y</text:p>'),
        caseOds('<text:p><text:ruby><text:ruby-base>Zoé</text:ruby-base>'
            '<text:ruby-text>guide</text:ruby-text></text:ruby> &amp; '
            '&#233;&#xE9;</text:p>'),
        // `_x000D_` n'est un échappement que dans un `.xlsx`.
        texteOds('_x000D_'),
      ])));
      expect(t.text,
          'Feuille : F1\nOdile Branchu vue le soir x  y\tZoé & éé\t_x000D_\n');
      expect(t.warnings, isEmpty);
    });

    test('classeur sans aucune valeur : « empty »', () {
      expect(_lu(classeurOds('')).warnings, ['empty']);
    });
  });

  group('contenu masqué : non lu, compté', () {
    test('feuille masquée', () {
      final t = _lu(buildStoredZip(partiesOds(
          feuilleOds(ligneOds([texteOds('vu')])) +
              feuilleOds(
                  ligneOds([texteOds('Zeltner'), valeurOds('float', '3', '3')]),
                  nom: 'Zeltner',
                  style: 'ta2'),
          styles: '<style:style style:name="ta2" style:family="table">'
              '<style:table-properties table:display="false"/></style:style>')));
      expect(t.text, 'Feuille : F1\nvu\n');
      expect(t.warnings, ['contenu_masque_non_lu:2']);
    });

    test('ligne masquée, filtrée, repliée ou de hauteur nulle', () {
      final cachee = ligneOds([texteOds('Zeltner')]);
      for (final l in [
        ligneOds([texteOds('Zeltner')], _collapse),
        ligneOds([texteOds('Zeltner')], ' table:visibility="filter"'),
        ligneOds([texteOds('Zeltner')], ' table:style-name="ro0"'),
        '<table:table-row-group table:display="false">$cachee'
            '</table:table-row-group>',
      ]) {
        final t = _lu(classeurOds(
            ligneOds([texteOds('a')]) + l + ligneOds([texteOds('b')]),
            styles: '<style:style style:name="ro0" style:family="table-row">'
                '<style:table-row-properties style:row-height="0cm"/>'
                '</style:style>'));
        expect(t.text, 'Feuille : F1\na\nb\n', reason: l);
        expect(t.warnings, ['contenu_masque_non_lu:1'], reason: l);
      }
    });

    test('colonne masquée, repliée ou de largeur nulle : pas de champ vide',
        () {
      const visible = '<table:table-column/>';
      for (final c in [
        '<table:table-column$_collapse/>',
        '<table:table-column table:style-name="co0"/>',
        '<table:table-column-group table:display="false">$visible'
            '</table:table-column-group>',
      ]) {
        final t = _lu(classeurOds(
            '$visible$c$visible'
            '${ligneOds([texteOds('a'), texteOds('Zeltner'), texteOds('c')])}'
            // Case répétée à cheval sur la colonne masquée.
            '${ligneOds([
                  texteOds('d', ' table:number-columns-repeated="3"')
                ])}',
            styles: '<style:style style:name="co0" style:family="table-column">'
                '<style:table-column-properties style:column-width="0.0in"/>'
                '</style:style>'));
        expect(t.text, 'Feuille : F1\na\tc\nd\td\n', reason: c);
        expect(t.warnings, ['contenu_masque_non_lu:2'], reason: c);
      }
    });

    test('masqué mais vide : rien à signaler', () {
      final t = _lu(classeurOds(
          ligneOds([texteOds('a')]) + ligneOds([videsOds(4)], _collapse)));
      expect(t.warnings, isEmpty);
    });

    test('valeur cachée par le format, nombre ou texte', () {
      // Écriture de LibreOffice pour `;;;` : un paragraphe vide.
      final t = _lu(classeurOds(ligneOds([
        texteOds('a'),
        valeurOds('float', '612345678', ''),
        valeurOds('date', '1950-03-12', ''),
        caseOds('<text:p/>',
            ' office:value-type="string" office:string-value="Zeltner"'),
      ])));
      expect(t.text, 'Feuille : F1\na\n');
      expect(t.warnings, ['contenu_masque_non_lu:3']);
    });

    test('cases fusionnées : valeur au coin, le dessous est signalé', () {
      const couverte = '<table:covered-table-cell>'
          '<text:p>Zeltner</text:p></table:covered-table-cell>';
      final t = _lu(classeurOds(ligneOds([
            texteOds('Titre', ' table:number-columns-spanned="2"'),
            couverte,
            texteOds('d'),
          ]) +
          ligneOds([
            '<table:covered-table-cell table:number-columns-repeated="2"/>',
            texteOds('e'),
          ])));
      expect(t.text, 'Feuille : F1\nTitre\t\td\n\t\te\n');
      expect(t.warnings, ['contenu_masque_non_lu:1']);
    });
  });

  group('formules', () {
    test('valeur en cache lue, formule signalée, jamais rendue', () {
      final t = _lu(classeurOds(ligneOds([
        texteOds('ok', ' table:formula="of:=&quot;Zeltner&quot;"'),
        valeurOds('float', '2', '2', ' table:formula="of:=1+1"'),
        // Écriture de LibreOffice pour un résultat vide, puis une erreur.
        caseOds('<text:p/>', ' table:formula="of:=&quot;&quot;"'),
        caseOds(
            '<text:p>#DIV/0!</text:p>',
            ' table:formula="of:=1/0" office:value-type="string" '
                'office:string-value=""'),
      ])));
      expect(t.text, 'Feuille : F1\nok\t2\t\t#DIV/0!\n');
      expect(t.warnings, ['formules_non_extraites']);
    });

    test('sans valeur en cache : refusée, avec la marche à suivre', () {
      for (final a in ['', ' office:value-type="float"']) {
        final r = _refuse(
            classeurOds(ligneOds([caseOds('', ' table:formula="of:=B1"$a')])),
            refusValeurFormuleAbsente);
        expect(r.reason, contains('enregistrez-le'));
        expect(motifRefusIngestion(r), 'unreadable');
      }
    });

    test('masquée et sans valeur : comptée, sans refus', () {
      final t = _lu(classeurOds(ligneOds([texteOds('a')]) +
          ligneOds([caseOds('', ' table:formula="of:=B1"')], _collapse)));
      expect(t.warnings, ['contenu_masque_non_lu:1']);
    });
  });

  group('valeurs', () {
    (String, String) rendu(String type, String valeur, String affiche) {
      final t = _lu(classeurOds(ligneOds([valeurOds(type, valeur, affiche)])));
      return (t.text.split('\n')[1], t.warnings.join(','));
    }

    test('dates : jj/mm/aaaa, heure seulement si la case la montre', () {
      const h = '1950-03-12T08:30:05';
      for (final (valeur, affiche, attendu) in [
        ('1950-03-12', '12/03/50', '12/03/1950'),
        ('1950-03-12', 'mars-50', '12/03/1950'),
        ('1950-03-12', '12/03/1950 00:00', '12/03/1950 00:00'),
        (h, '12/03/1950', '12/03/1950'),
        (h, '12/03/1950 8:30', '12/03/1950 08:30'),
        (h, '12/03/1950 08h30', '12/03/1950 08:30'),
        (h, '12/03/1950 08:30:05', '12/03/1950 08:30:05'),
      ]) {
        expect(rendu('date', valeur, affiche), (attendu, ''), reason: affiche);
      }
      // Date que la norme admet et que le lecteur ne sait pas réécrire.
      expect(rendu('date', '-0044-03-15', '15/03/-44'),
          ('15/03/-44', 'formats_non_appliques'));
    });

    test('heures et durées', () {
      for (final (valeur, affiche, attendu) in [
        ('PT08H30M05S', '8:30', '08:30'),
        ('PT08H30M05S', '8:30:05', '08:30:05'),
        ('PT20H30M00S', '8:30 PM', '20:30'),
        ('PT00H08M30S', '08:30', '00:08:30'), // mm:ss
        ('PT30H05M00S', '30:05', '30:05'),
      ]) {
        expect(rendu('time', valeur, affiche), (attendu, ''), reason: affiche);
      }
      // Une date montrée par son heure seule : l'affichage, signalé.
      expect(rendu('time', 'PT440024H30M00.000000419S', '08:30'),
          ('08:30', 'formats_non_appliques'));
    });

    test('nombres : le texte affiché, jamais de notation E ni de ###', () {
      for (final (valeur, affiche, attendu, avert) in [
        ('612345678', '06 12 34 56 78', '06 12 34 56 78', ''),
        ('10000024', '010000024', '010000024', ''),
        ('72.4', '72,4', '72,4', ''),
        (
          '186037511800123',
          '1,86037511800123E+14',
          '186037511800123',
          'formats_non_appliques'
        ),
        (
          '612345678',
          '###',
          '612345678',
          'formats_non_appliques,zeros_de_tete_peut_etre_perdus'
        ),
        (
          '612345678',
          '612345678',
          '612345678',
          'zeros_de_tete_peut_etre_perdus'
        ),
        (
          '1234567890123456',
          '1234567890123456',
          '1234567890123456',
          'nombres_arrondis'
        ),
      ]) {
        expect(rendu('float', valeur, affiche), (attendu, avert),
            reason: affiche);
      }
      // Poste réglé en anglais : ce que l'utilisateur voit (décision 222), là où
      // le `.xlsx`, qui ne dit pas la langue, rend « 1 234,50 ».
      expect(rendu('float', '1234.5', '1,234.50'), ('1,234.50', ''));
      expect(rendu('percentage', '0.5', '50 %'), ('50 %', ''));
      expect(rendu('currency', '12.5', '12,50 €'), ('12,50 €', ''));
      expect(rendu('boolean', 'true', 'TRUE'), ('VRAI', ''));
      expect(rendu('boolean', 'false', 'FALSE'), ('FAUX', ''));
    });

    test('affichage jamais écrit par le logiciel : la valeur, signalée', () {
      final t = _lu(classeurOds(ligneOds([
        caseOds('', ' office:value-type="date" office:date-value="1950-03-12"'),
        caseOds('', ' office:value-type="string" office:string-value="Zoé"'),
        caseOds('', ' office:value-type="float" office:value="1.5"'),
      ])));
      expect(t.text, 'Feuille : F1\n12/03/1950\tZoé\t1,5\n');
      expect(t.warnings, ['formats_non_appliques']);
    });
  });

  test('le même classeur en .xlsx et en .ods rend le même texte', () {
    const formats = [
      'dd/mm/yy', '0#" "##" "##" "##" "##', '0', '000000000', //
      'dd/mm/yyyy hh:mm', 'h:mm', 'mm:ss', '[h]:mm', ';;;',
    ];
    final xlsx = buildStoredZip(partiesClasseur([
      FeuilleTest(
          [
            ligne(2, [texte('B2', 'Nom'), texte('C2', 'Né le')]),
            ligne(3, [texte('B3', 'Zoé & co'), nombre('C3', '18334', 1)]),
            ligne(4, [nombre('B4', '612345678', 2), nombre('C4', '72.4')]),
            ligne(9, [
              nombre('B9', '186037511800123', 3),
              nombre('C9', '10000024', 4),
              nombre('E9', '18334.3541666667', 5),
            ]),
            ligne(10, [
              nombre('B10', '0.354224537037037', 6),
              nombre('C10', '0.00590277777777778', 7),
              nombre('E10', '1.25347222222222', 8),
            ]),
            ligne(11, [texte('B11', 'Cachée')], ' hidden="1"'),
            ligne(12, [
              '<c r="B12" t="b"><v>1</v></c>',
              nombre('C12', '42', 9),
              texte('D12', 'cachée'),
              texte('E12', 'deux\nlignes'),
            ]),
          ].join(),
          nom: 'Suivi',
          avant: '<cols><col min="4" max="4" hidden="1"/></cols>'),
      FeuilleTest(ligne(1, [texte('A1', 'x')]), nom: 'F2', etat: 'hidden'),
      const FeuilleTest('', nom: 'F3'),
    ], formats: formats));
    final ods = buildStoredZip(partiesOds(
        feuilleOds(
                [
                  '<table:table-column table:number-columns-repeated="3"/>',
                  '<table:table-column$_collapse/><table:table-column/>',
                  ligneOds([videsOds(16384)]),
                  ligneOds([videsOds(1), texteOds('Nom'), texteOds('Né le')]),
                  ligneOds([
                    videsOds(1),
                    texteOds('Zoé & co'),
                    valeurOds('date', '1950-03-12', '12/03/50'),
                  ]),
                  ligneOds([
                    videsOds(1),
                    valeurOds('float', '612345678', '06 12 34 56 78'),
                    valeurOds('float', '72.4', '72,4'),
                  ]),
                  ligneOds([videsOds(9)], ' table:number-rows-repeated="4"'),
                  ligneOds([
                    videsOds(1),
                    valeurOds('float', '186037511800123', '186037511800123'),
                    valeurOds('float', '10000024', '010000024'),
                    videsOds(1),
                    valeurOds(
                        'date', '1950-03-12T08:30:00', '12/03/1950 08:30'),
                  ]),
                  ligneOds([
                    videsOds(1),
                    valeurOds('time', 'PT08H30M05S', '8:30'),
                    valeurOds('time', 'PT00H08M30S', '08:30'),
                    videsOds(1),
                    valeurOds('time', 'PT30H05M00S', '30:05'),
                  ]),
                  ligneOds([videsOds(1), texteOds('Cachée')], _collapse),
                  ligneOds([
                    videsOds(1),
                    valeurOds('boolean', 'true', 'VRAI'),
                    valeurOds('float', '42', ''),
                    texteOds('cachée'),
                    caseOds('<text:p>deux</text:p><text:p>lignes</text:p>'),
                  ]),
                ].join(),
                nom: 'Suivi') +
            feuilleOds(ligneOds([texteOds('x')]), nom: 'F2', style: 'ta2') +
            feuilleOds('', nom: 'F3'),
        styles: '<style:style style:name="ta2" style:family="table">'
            '<style:table-properties table:display="false"/></style:style>'));
    final a = ingestXlsx(xlsx) as IngestedText;
    final b = _lu(ods);
    expect(b.text, a.text);
    expect(b.warnings, a.warnings);
    expect(b.warnings, ['contenu_masque_non_lu:4']);
    expect(b.text, contains('12/03/1950'));
  });

  group('contenu ambigu ou illisible : refusé', () {
    final cas = <String, String>{
      'répétition nulle':
          ligneOds([texteOds('a', ' table:number-columns-repeated="0"')]),
      'répétition illisible':
          ligneOds([texteOds('a', ' table:number-columns-repeated="Zeltner"')]),
      'colonne hors de la feuille': ligneOds([videsOds(16384), texteOds('a')]),
      'ligne hors de la feuille':
          ligneOds([], ' table:number-rows-repeated="1048577"'),
      'colonne déclarée après une ligne':
          '${ligneOds([])}<table:table-column$_collapse/>',
      'trop de colonnes déclarées':
          '<table:table-column table:number-columns-repeated="16385"/>',
      'type inconnu': ligneOds([valeurOds('Zeltner', '1', 'Zeltner')]),
      'nombre illisible': ligneOds([valeurOds('float', 'Zeltner', 'Zeltner')]),
      'type sans valeur': ligneOds(
          [caseOds('<text:p>5</text:p>', ' office:value-type="float"')]),
      'texte hors d\'un paragraphe': ligneOds([caseOds('Zeltner')]),
      'texte entre les lignes': 'Zeltner',
      'élément inconnu entre les cases': ligneOds(['<autre>Zeltner</autre>']),
      'CDATA': ligneOds([caseOds('<text:p><![CDATA[Zeltner]]></text:p>')]),
      'entité inconnue': ligneOds([caseOds('<text:p>&e;</text:p>')]),
      'balise mal emboîtée': '<table:table-row><table:table-cell>'
          '</table:table-row></table:table-cell>',
      'préfixe redéfini': ligneOds(
          [caseOds('<text:p xmlns:text="urn:autre">Zeltner</text:p>')]),
      'autre préfixe pour un espace lu': ligneOds([
        caseOds('<t:p xmlns:t="urn:oasis:names:tc:opendocument:xmlns:text:1.0">'
            'Zeltner</t:p>')
      ]),
      'emboîtement démesuré': ligneOds([
        caseOds('<text:p>${'<text:span>' * 250}Zeltner'
            '${'</text:span>' * 250}</text:p>')
      ]),
    };
    for (final MapEntry(key: nom, value: contenu) in cas.entries) {
      test(nom, () => _refuse(classeurOds(contenu), refusXmlMalforme));
    }

    final parties = partiesOds(feuilleOds(ligneOds([texteOds('Zeltner')])));

    test('XML coupé', () {
      final xml = parties['content.xml']!;
      for (final n in [xml.length ~/ 2, xml.length - 5]) {
        _refuse(
            buildStoredZip({...parties, 'content.xml': xml.substring(0, n)}),
            refusXmlMalforme);
      }
      _refuse(buildStoredZip({...parties, 'styles.xml': '<office:document-'}),
          refusXmlMalforme);
    });

    test('entité déclarée ; préfixe jamais déclaré', () {
      final xml = parties['content.xml']!;
      for (final autre in [
        xml.replaceFirst('<office:document-content',
            '<!DOCTYPE a [<!ENTITY e "Zeltner">]><office:document-content'),
        xml.replaceFirst('xmlns:text=', 'xmlns:autre='),
        xml.replaceFirst(RegExp('xmlns:text="[^"]*"'), ''),
      ]) {
        _refuse(buildStoredZip({...parties, 'content.xml': autre}),
            refusXmlMalforme);
      }
    });

    test('type MIME, contenu absent, partie en double, CRC faux', () {
      _refuse(buildStoredZip({...parties}..remove('mimetype')));
      _refuse(buildStoredZip({
        ...parties,
        'mimetype': 'application/vnd.oasis.opendocument.text',
      }));
      _refuse(buildStoredZip({...parties}..remove('content.xml')));
      _refuse(buildStoredZip({...parties, 'Content.xml': 'Zeltner'}));
      final octets = buildStoredZip(parties);
      final i = latin1.decode(octets).indexOf('Zeltner');
      expect(_refuse([...octets]..[i] = 0x59).reason, contains('CRC'));
      _refuse(utf8.encode('nom;prénom'));
    });

    test('protégé par mot de passe : code « chiffre », avant tout contenu', () {
      final r = _refuse(
          buildStoredZip({
            ...parties,
            'META-INF/manifest.xml': '<manifest:manifest xmlns:manifest="m">'
                '<manifest:file-entry manifest:full-path="content.xml">'
                '<manifest:encryption-data manifest:checksum="x"/>'
                '</manifest:file-entry></manifest:manifest>',
            'content.xml': 'octets chiffrés',
          }),
          'chiffre');
      expect(motifRefusIngestion(r), 'encrypted');
    });
  });

  group('signalé : ignored_parts', () {
    List<String> avertPartie(String nom, String contenu) => _lu(buildStoredZip({
          ...partiesOds(feuilleOds(ligneOds([texteOds('a')]))),
          nom: contenu,
        })).warnings;

    test('toute partie inconnue ou non lue de l\'archive', () {
      for (final nom in [
        'Object 1/content.xml',
        'ObjectReplacements/Object 1',
        'Pictures/image.png',
        'Basic/Standard/Module1.xml',
        'META-INF/documentsignatures.xml',
        'jamais/vue.bin',
      ]) {
        expect(avertPartie(nom, 'Zeltner'), ['ignored_parts'], reason: nom);
      }
      for (final nom in [
        'meta.xml', 'settings.xml', 'manifest.rdf', //
        'Thumbnails/thumbnail.png', 'Configurations2/menubar/a.xml',
      ]) {
        expect(avertPartie(nom, '<a/>'), isEmpty, reason: nom);
      }
    });

    test('en-tête de page : signalé s\'il porte un texte choisi', () {
      for (final (contenu, signale) in [
        ('<text:sheet-name>???</text:sheet-name>', false),
        (
          'Page <text:page-number>1</text:page-number><text:s/>/ '
              '<text:page-count>99</text:page-count>',
          false
        ),
        ('<text:span>Zeltner</text:span>', true),
        ('Page Zeltner', true),
      ]) {
        expect(
            avertPartie(
                'styles.xml',
                '<office:document-styles $espacesDeTest><office:master-styles>'
                    '<style:master-page><style:header><text:p>$contenu</text:p>'
                    '</style:header></style:master-page></office:master-styles>'
                    '</office:document-styles>'),
            signale ? ['ignored_parts'] : isEmpty,
            reason: contenu);
      }
    });

    test('commentaire, dessin, lien : jamais dans la valeur de la case', () {
      for (final corps in [
        '<office:annotation><text:p>Zeltner</text:p></office:annotation>'
            '<text:p>a</text:p>',
        '<text:p>a</text:p><draw:frame><text:p>Zeltner</text:p></draw:frame>',
        '<text:p>a<text:note>Zeltner</text:note></text:p>',
        '<text:p><text:a href="http://example.org/Zeltner">a</text:a></text:p>',
        '<text:p>a</text:p><table:table><table:table-row/></table:table>',
      ]) {
        final t = _lu(classeurOds(ligneOds([caseOds(corps)])));
        expect(t.text, 'Feuille : F1\na\n', reason: corps);
        expect(t.warnings, ['ignored_parts'], reason: corps);
      }
    });

    test('contenu du classeur ou d\'une feuille hors des cases', () {
      final corps = feuilleOds(ligneOds([texteOds('a')]));
      for (final (xml, signale) in [
        ('<table:calculation-settings/>', false),
        ('<office:forms/>', false),
        ('<office:forms><form/></office:forms>', true),
        ('<table:content-validations/>', true),
        ('<table:tracked-changes/>', true),
        ('<table:data-pilot-tables/>', true),
        ('<table:shapes/>', true),
        ('<table:named-expressions/>', false),
        (
          '<table:named-expressions><table:named-range '
              'table:name="_xlnm._FilterDatabase"/></table:named-expressions>',
          false
        ),
        (
          '<table:named-expressions><table:named-range table:name="Zeltner"/>'
              '</table:named-expressions>',
          true
        ),
        (
          '<table:database-ranges><table:database-range '
              'table:name="__Anonymous_Sheet_DB__0"/></table:database-ranges>',
          false
        ),
        (
          '<table:database-ranges><table:database-range '
              'table:name="__Anonymous_Sheet_DB__0"><table:filter/>'
              '</table:database-range></table:database-ranges>',
          true
        ),
        (
          '<calcext:conditional-formats><calcext:condition '
              'calcext:value="&gt;5"/></calcext:conditional-formats>',
          false
        ),
        (
          '<calcext:conditional-formats><calcext:condition '
              'calcext:value="=&quot;Zeltner&quot;"/>'
              '</calcext:conditional-formats>',
          true
        ),
        ('<inconnu>Zeltner</inconnu>', true),
      ]) {
        for (final octets in [
          buildStoredZip(partiesOds('$corps$xml')),
          classeurOds('${ligneOds([texteOds('a')])}$xml'),
        ]) {
          final t = _lu(octets);
          expect(t.text, 'Feuille : F1\na\n');
          expect(t.warnings, signale ? ['ignored_parts'] : isEmpty,
              reason: xml);
        }
      }
    });

    test('mise en forme conditionnelle d\'un style : texte cité', () {
      for (final (condition, signale) in [
        ('cell-content()=&quot;Zeltner&quot;', true),
        ('value()&gt;=0', false),
      ]) {
        final t = _lu(classeurOds(ligneOds([texteOds('a')]),
            styles: '<style:style style:name="ce1"><style:map '
                'style:condition="$condition"/></style:style>'));
        expect(t.warnings, signale ? ['ignored_parts'] : isEmpty);
      }
    });
  });

  test('octets, balises et caractères se cumulent entre les parties', () {
    final parties = {
      ...partiesOds(feuilleOds(ligneOds([texteOds('a' * 2000)])) +
          feuilleOds(ligneOds([texteOds('b' * 2000)]), nom: 'F2')),
      'styles.xml': '<office:document-styles $espacesDeTest/>',
    };
    final octets = buildStoredZip(parties);
    final total = utf8.encode(parties.values.join()).length;
    final balises = '<'.allMatches(parties.values.join()).length;
    IngestResult lis({int o = 1 << 20, int b = 1 << 20, int c = 1 << 20}) =>
        ingestOds(octets, maxOctets: o, maxBalises: b, maxCaracteres: c);
    expect(lis(o: total, b: balises), isA<IngestedText>());
    for (final r in [lis(o: total - 1), lis(b: balises - 1), lis(c: 3000)]) {
      expect((r as IngestRefused).code, refusArchiveTropDense);
      expect(motifRefusIngestion(r), 'too_large');
    }
  });

  test('taille annoncée mensongère : plafond pendant la décompression', () {
    final p = partiesOds(feuilleOds(''));
    final r = ingestOds(
        buildZip([
          for (final MapEntry(key: nom, value: contenu) in p.entries)
            nom == 'content.xml'
                ? ZipTestEntry(nom, contenu + ' ' * 200000,
                    compression: ZipCompression.deflated,
                    declaredUncompressedSize: 10)
                : ZipTestEntry(nom, contenu),
        ]),
        maxOctets: 20000);
    expect((r as IngestRefused).code, refusArchiveTropDense);
  });
}
