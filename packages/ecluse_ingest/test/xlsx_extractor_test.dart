import 'dart:convert';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_ingest/src/motif_refus.dart';
import 'package:ecluse_ingest/src/xlsx_extractor.dart';
import 'package:test/test.dart';

import 'support/classeur.dart';
import 'zip_test_utils.dart';

/// P2-810 : chaque ligne du § 4 de `agent/specs/P2-809.md` a son test. Contenus
/// inventés, classeurs fabriqués en mémoire.
IngestedText _lu(List<int> octets) {
  final r =
      ingestFile(octets, filename: 'a.xlsx', formats: {IngestFormat.xlsx});
  expect(r, isA<IngestedText>(), reason: r is IngestRefused ? r.reason : null);
  return r as IngestedText;
}

IngestRefused _refuse(List<int> octets, [String? code]) {
  final r =
      ingestFile(octets, filename: 'a.xlsx', formats: {IngestFormat.xlsx});
  expect(r, isA<IngestRefused>());
  expect((r as IngestRefused).code, code, reason: r.reason);
  // Le filet de sécurité d'`ingestFile` masquerait un oubli du lecteur.
  expect(r.reason, isNot(contains('erreur interne')));
  expect(r.reason, isNot(contains('Zeltner')));
  return r;
}

/// Classeur à une feuille dont une partie est remplacée ou ajoutée.
List<int> _avecPartie(String nom, String contenu, {String lignes = ''}) =>
    buildStoredZip({
      ...partiesClasseur([
        FeuilleTest(lignes.isEmpty ? ligne(1, [texte('A1', 'x')]) : lignes)
      ], chaines: [
        'x'
      ]),
      nom: contenu,
    });

void main() {
  group('activation', () {
    test('non activé : refusé ; activé : lu', () {
      final octets = classeur(ligne(1, [texte('A1', 'Bonjour')]));
      final r = ingestFile(octets, filename: 'a.xlsx') as IngestRefused;
      expect(r.code, refusFormatNonActive);
      expect(_lu(octets).text, 'Feuille : F1\nBonjour\n');
      expect(_lu(octets).format, IngestFormat.xlsx);
      expect(_lu(octets).warnings, isEmpty);
    });

    test('les autres tableurs restent hors périmètre', () {
      for (final e in ['xlsm', 'xlsb', 'xls', 'xltx', 'ots', 'ods']) {
        final r = ingestFile(utf8.encode('x'),
            filename: 'a.$e', formats: {IngestFormat.xlsx}) as IngestRefused;
        expect(r.code, refusFormatNonTraite, reason: e);
      }
    });
  });

  group('texte rendu', () {
    test('ordre du classeur, nom de feuille lu, une ligne vide entre deux', () {
      final t = _lu(buildStoredZip(partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'un')]), nom: 'Suivi & co'),
        const FeuilleTest('', nom: 'Vide'),
        FeuilleTest(ligne(1, [texte('A1', 'deux')]), nom: 'Zoé'),
      ])));
      expect(t.text,
          'Feuille : Suivi & co\nun\n\nFeuille : Vide\n\nFeuille : Zoé\ndeux\n');
      expect(t.warnings, isEmpty);
    });

    test('même largeur partout, cellules vides comprises', () {
      final t = _lu(classeur([
        ligne(2, [texte('B2', 'a'), texte('C2', 'b'), texte('D2', 'c')]),
        ligne(3, [texte('C3', 'd')]),
        ligne(4, [nombre('D4', '5')]),
      ].join()));
      expect(t.text, 'Feuille : F1\na\tb\tc\n\td\t\n\t\t5\n');
    });

    test('lignes vides : une seule pour toute une série', () {
      final t = _lu(classeur([
        ligne(3, [texte('A3', 'a')]),
        ligne(4, []),
        ligne(90, [texte('A90', 'b')]),
      ].join()));
      expect(t.text, 'Feuille : F1\na\n\nb\n');
    });

    test('références absentes : à la suite', () {
      final t = _lu(classeur('<row><c t="inlineStr"><is><t>a</t></is></c>'
          '<c><v>1</v></c></row><row><c><v>2</v></c></row>'));
      expect(t.text, 'Feuille : F1\na\t1\n2\t\n');
    });

    test('tabulation, saut de ligne et caractère de contrôle : une espace', () {
      final t = _lu(classeur(
          ligne(1, [
            '<c r="A1" t="s"><v>0</v></c>',
            texte('B1', 'x\ty'),
            texte('C1', 'a_x000D__x000A_b_x0000_c'),
            texte('D1', '_x005F_x000D_'),
          ]),
          chaines: ['deux\nlignes']));
      expect(t.text, 'Feuille : F1\ndeux lignes\tx y\ta b c\t_x000D_\n');
    });

    test('classeur sans aucune valeur : « empty »', () {
      expect(_lu(classeur('')).warnings, ['empty']);
    });
  });

  group('contenu masqué : non lu, compté', () {
    test('feuille masquée, visible ou non dans le menu', () {
      for (final etat in ['hidden', 'veryHidden']) {
        final t = _lu(buildStoredZip(partiesClasseur([
          FeuilleTest(ligne(1, [texte('A1', 'vu')])),
          FeuilleTest(ligne(1, [texte('A1', 'Zeltner'), nombre('B1', '3')]),
              nom: 'Zeltner', etat: etat),
        ])));
        expect(t.text, 'Feuille : F1\nvu\n');
        expect(t.warnings, ['contenu_masque_non_lu:2']);
      }
    });

    test('ligne masquée, filtrée ou de hauteur nulle : pas de ligne vide', () {
      for (final a in [' hidden="1"', ' hidden="true"', ' ht="0"']) {
        final t = _lu(classeur([
          ligne(1, [texte('A1', 'a')]),
          ligne(2, [texte('A2', 'Zeltner')], a),
          ligne(3, [texte('A3', 'b')]),
        ].join()));
        expect(t.text, 'Feuille : F1\na\nb\n', reason: a);
        expect(t.warnings, ['contenu_masque_non_lu:1'], reason: a);
      }
    });

    test('colonne masquée ou de largeur nulle : pas de champ vide', () {
      for (final a in ['hidden="1"', 'width="0"']) {
        final t = _lu(classeur(
            ligne(1, [texte('A1', 'a'), texte('B1', 'x'), texte('C1', 'c')]),
            avant: '<cols><col min="2" max="2" $a/></cols>'));
        expect(t.text, 'Feuille : F1\na\tc\n');
        expect(t.warnings, ['contenu_masque_non_lu:1']);
      }
    });

    test('masqué mais vide : rien à signaler', () {
      final t = _lu(buildStoredZip(partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'a')]) +
            ligne(2, ['<c r="A2"/>'], ' hidden="1"')),
        const FeuilleTest('', nom: 'F2', etat: 'hidden'),
      ])));
      expect(t.warnings, isEmpty);
    });

    test('valeur cachée par le format, nombre ou texte', () {
      final t = _lu(classeur(
          ligne(1, [
            texte('A1', 'a'),
            nombre('B1', '612345678', 1),
            '<c r="C1" s="1" t="s"><v>0</v></c>',
          ]),
          formats: [';;;'],
          chaines: ['Zeltner']));
      expect(t.text, 'Feuille : F1\na\n');
      expect(t.warnings, ['contenu_masque_non_lu:2']);
    });

    test('cellules fusionnées : valeur au coin, le dessous est signalé', () {
      final t = _lu(classeur(
          ligne(1, [texte('A1', 'Titre'), texte('B1', 'x'), texte('D1', 'd')]) +
              ligne(2, [texte('C2', 'y'), texte('D2', 'e')]),
          apres: '<mergeCells><mergeCell ref="A1:C2"/></mergeCells>'));
      expect(t.text, 'Feuille : F1\nTitre\t\t\td\n\t\t\te\n');
      expect(t.warnings, ['contenu_masque_non_lu:2']);
    });

    test('fusions qui se recouvrent : refusées', () {
      _refuse(
          classeur(ligne(5, [texte('A5', 'a')]),
              apres: '<mergeCells><mergeCell ref="A1:C9"/>'
                  '<mergeCell ref="B2:D3"/></mergeCells>'),
          refusXmlMalforme);
    });
  });

  group('formules', () {
    test('valeur en cache lue, formule signalée, jamais rendue', () {
      final t = _lu(classeur(ligne(1, [
        '<c r="A1" t="str"><f>"Zeltner"&amp;B1</f><v>ok</v></c>',
        '<c r="B1"><f>1+1</f><v>2</v></c>',
        // Une formule peut rendre un texte vide.
        '<c r="C1" t="str"><f>""</f><v></v></c>',
      ])));
      expect(t.text, 'Feuille : F1\nok\t2\n');
      expect(t.warnings, ['formules_non_extraites']);
    });

    test('sans valeur en cache : refusée, avec la marche à suivre', () {
      for (final v in ['', '<v/>', '<v></v>']) {
        final r = _refuse(classeur(ligne(1, ['<c r="A1"><f>B1</f>$v</c>'])),
            refusValeurFormuleAbsente);
        expect(r.reason, contains('enregistrez-le'));
        expect(motifRefusIngestion(r), 'unreadable');
      }
    });

    test('masquée et sans valeur : comptée, sans refus', () {
      final t = _lu(classeur(ligne(1, [texte('A1', 'a')]) +
          ligne(2, ['<c r="A2"><f>B1</f></c>'], ' hidden="1"')));
      expect(t.warnings, ['contenu_masque_non_lu:1']);
    });
  });

  group('valeurs', () {
    test('erreur et booléen tels qu\'affichés, date ISO', () {
      final t = _lu(classeur(ligne(1, [
        '<c r="A1" t="e"><v>#REF!</v></c>',
        '<c r="B1" t="b"><v>1</v></c>',
        '<c r="C1" t="b"><v>0</v></c>',
        '<c r="D1" t="d"><v>1950-03-12T08:30:00</v></c>',
      ])));
      expect(t.text, 'Feuille : F1\n#REF!\tVRAI\tFAUX\t12/03/1950 08:30\n');
    });

    test('date et origine 1904', () {
      final l = ligne(1, [nombre('A1', '18334', 1)]);
      expect(_lu(classeur(l, formats: ['dd/mm/yy'])).text,
          'Feuille : F1\n12/03/1950\n');
      expect(
          _lu(classeur(l, formats: ['dd/mm/yy'], proprietes: ' date1904="1"'))
              .text,
          'Feuille : F1\n13/03/1954\n');
    });

    test('format numéroté, sans description dans le fichier', () {
      final p = partiesClasseur([
        FeuilleTest(ligne(1, [nombre('A1', '18334', 1), nombre('B1', '7', 2)]))
      ]);
      p['xl/styles.xml'] = p['xl/styles.xml']!.replaceFirst(
          '</cellXfs>', '<xf numFmtId="14"/><xf numFmtId="44"/></cellXfs>');
      final t = _lu(buildStoredZip(p));
      expect(t.text, 'Feuille : F1\n12/03/1950\t7\n');
      expect(t.warnings, ['formats_non_appliques']);
    });

    test('format non appliqué, entier arrondi, zéro peut-être perdu', () {
      String avert(String v, [String f = 'General']) =>
          _lu(classeur(ligne(1, [nombre('A1', v, 1)]), formats: [f]))
              .warnings
              .join();
      expect(avert('0.5', '0%'), 'formats_non_appliques');
      expect(avert('1234567890123456'), 'nombres_arrondis');
      expect(avert('612345678'), 'zeros_de_tete_peut_etre_perdus');
      expect(avert('10000024'), 'zeros_de_tete_peut_etre_perdus');
      expect(avert('10000024', '000000000'), '');
      expect(avert('1234567'), '');
    });

    test('chaîne partagée : fragments réunis, guide phonétique exclu', () {
      final t =
          _lu(classeur(ligne(1, ['<c r="A1" t="s"><v>0</v></c>']), chaines: [
        '<r><rPr><b/></rPr><t>Odile</t></r><r><t xml:space="preserve"> '
            '</t></r><r><t>Branchu</t></r><rPh sb="0" eb="1"><t>guide</t>'
            '</rPh>'
      ]));
      expect(t.text, 'Feuille : F1\nOdile Branchu\n');
    });
  });

  group('contenu ambigu ou illisible : refusé', () {
    final cas = <String, String>{
      'chaîne hors limites': ligne(1, ['<c r="A1" t="s"><v>9</v></c>']),
      'style hors limites': ligne(1, [nombre('A1', '1', 9)]),
      'cellule en double': ligne(1, [texte('A1', 'Zeltner'), texte('A1', 'b')]),
      'cellules en désordre': ligne(1, [texte('B1', 'a'), texte('A1', 'b')]),
      'ligne en double':
          ligne(1, [texte('A1', 'a')]) + ligne(1, [texte('B1', 'b')]),
      'lignes en désordre': ligne(2, []) + ligne(1, []),
      'cellule d\'une autre ligne': ligne(1, [texte('A2', 'a')]),
      'colonne hors de la feuille': ligne(1, [texte('XFE1', 'a')]),
      'ligne hors de la feuille': ligne(1048577, []),
      'type inconnu': ligne(1, ['<c r="A1" t="z"><v>Zeltner</v></c>']),
      'nombre illisible': ligne(1, ['<c r="A1"><v>Zeltner</v></c>']),
      'deux valeurs': ligne(1, ['<c r="A1"><v>1</v><v>2</v></c>']),
      'texte et type numérique':
          ligne(1, ['<c r="A1"><is><t>Zeltner</t></is></c>']),
      'texte hors d\'une valeur': ligne(1, ['<c r="A1">Zeltner</c>']),
      'élément inconnu entre les lignes': '<autre>Zeltner</autre>',
      'CDATA': ligne(1, ['<c r="A1" t="str"><v><![CDATA[Zeltner]]></v></c>']),
      'entité inconnue': ligne(1, ['<c r="A1" t="str"><v>&e;</v></c>']),
      'balise mal emboîtée': '<row r="1"><c r="A1"></row></c>',
      'préfixe inattendu': '<x:row xmlns:x="http://schemas.openxmlformats.org/'
          'spreadsheetml/2006/main" r="1"/>',
      'espace de noms redéfini': '<row r="1" xmlns="urn:autre"/>',
    };
    for (final MapEntry(key: nom, value: lignes) in cas.entries) {
      test(nom, () => _refuse(classeur(lignes), refusXmlMalforme));
    }

    test('XML coupé, dans chaque partie lue', () {
      final p = partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'Zeltner')]))
      ], chaines: [
        'x'
      ]);
      for (final nom in p.keys.where((n) => n != '[Content_Types].xml')) {
        final coupe = p[nom]!.substring(0, p[nom]!.length * 2 ~/ 3);
        _refuse(buildStoredZip({...p, nom: coupe}), refusXmlMalforme);
      }
    });

    test('entité déclarée', () {
      final p = partiesClasseur([const FeuilleTest('')]);
      p['xl/sharedStrings.xml'] =
          '<!DOCTYPE sst [<!ENTITY e "Zeltner">]>${p['xl/sharedStrings.xml']}';
      _refuse(buildStoredZip(p), refusXmlMalforme);
    });

    test('OOXML « strict » : autre espace de noms', () {
      final p = partiesClasseur([const FeuilleTest('')]);
      p['xl/workbook.xml'] = p['xl/workbook.xml']!.replaceAll(
          'http://schemas.openxmlformats.org/spreadsheetml/2006/main',
          'http://purl.oclc.org/ooxml/spreadsheetml/main');
      _refuse(buildStoredZip(p), refusXmlMalforme);
    });

    test('partie absente, externe, hors de l\'archive, ou citée deux fois', () {
      final p = partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'a')])),
        const FeuilleTest('', nom: 'F2'),
      ]);
      const rels = 'xl/_rels/workbook.xml.rels';
      for (final (avant, apres) in [
        ('worksheets/sheet1.xml', 'worksheets/absente.xml'),
        ('worksheets/sheet1.xml', '../../hors.xml'),
        ('worksheets/sheet1.xml', 'worksheets/sheet2.xml'),
        (
          'Target="worksheets/sheet1.xml"',
          'Target="http://example.org/a.xml" TargetMode="External"'
        ),
      ]) {
        _refuse(
            buildStoredZip({...p, rels: p[rels]!.replaceFirst(avant, apres)}));
      }
      _refuse(buildStoredZip({...p}..remove('xl/workbook.xml')));
      _refuse(buildStoredZip({
        ...p,
        '_rels/.rels':
            p['_rels/.rels']!.replaceFirst('xl/workbook', 'xl/workbook2'),
        'xl/workbook2.xml': p['xl/workbook.xml']!,
      }));
    });

    test('partie en double dans l\'archive, casse ignorée', () {
      _refuse(_avecPartie('xl/Workbook.xml', '<workbook/>'));
    });

    test('CRC faux', () {
      final octets = classeur(ligne(1, [texte('A1', 'Zeltner')]));
      final i = latin1.decode(octets).indexOf('Zeltner');
      final abime = [...octets]..[i] = 0x59;
      expect(_refuse(abime).reason, contains('CRC'));
    });
  });

  group('signalé : ignored_parts', () {
    test('toute partie inconnue ou non lue de l\'archive', () {
      for (final nom in [
        'xl/comments1.xml',
        'xl/threadedComments/threadedComment1.xml',
        'xl/persons/person.xml',
        'xl/drawings/drawing1.xml',
        'xl/charts/chart1.xml',
        'xl/media/image1.png',
        'xl/pivotCache/pivotCacheDefinition1.xml',
        'xl/externalLinks/externalLink1.xml',
        'xl/worksheets/sheet7.xml', // feuille que le classeur ne cite pas
        'docProps/custom.xml',
        'jamais/vue.bin',
      ]) {
        expect(_lu(_avecPartie(nom, 'Zeltner')).warnings, ['ignored_parts'],
            reason: nom);
      }
    });

    test('parties neutres : rien à signaler', () {
      for (final nom in [
        'docProps/app.xml',
        'docProps/core.xml',
        'xl/theme/theme1.xml',
        'xl/calcChain.xml',
        'xl/printerSettings/printerSettings1.bin',
        'xl/worksheets/_rels/sheet1.xml.rels',
      ]) {
        expect(_lu(_avecPartie(nom, '<a/>')).warnings, isEmpty, reason: nom);
      }
    });

    test('contenu d\'une feuille qui n\'est pas une cellule', () {
      for (final (xml, signale) in [
        (
          '<dataValidations><dataValidation><formula1>"Zeltner"</formula1>'
              '</dataValidation></dataValidations>',
          true
        ),
        ('<hyperlinks><hyperlink ref="A1"/></hyperlinks>', true),
        ('<headerFooter><oddHeader>Zeltner</oddHeader></headerFooter>', true),
        ('<headerFooter><oddHeader></oddHeader></headerFooter>', false),
        (
          '<autoFilter ref="A1:B2"><filterColumn colId="0"/></autoFilter>',
          true
        ),
        ('<autoFilter ref="A1:B2"/>', false),
        (
          '<conditionalFormatting><cfRule><formula>A1="Zeltner"</formula>'
              '</cfRule></conditionalFormatting>',
          true
        ),
        (
          '<conditionalFormatting><cfRule><formula>A1&gt;5</formula>'
              '</cfRule></conditionalFormatting>',
          false
        ),
        ('<inconnu/>', true),
        ('<sheetProtection sheet="1"/><pageMargins left="1"/>', false),
      ]) {
        final t = _lu(classeur(ligne(1, [texte('A1', 'a')]), apres: xml));
        expect(t.warnings, signale ? ['ignored_parts'] : isEmpty, reason: xml);
        expect(t.text, 'Feuille : F1\na\n');
      }
    });

    test('nom défini par l\'utilisateur, jamais celui du tableur', () {
      for (final (nom, signale) in [
        ('Zeltner', true),
        ('_xlnm.Print_Area', false),
      ]) {
        final t = _lu(buildStoredZip(partiesClasseur([
          FeuilleTest(ligne(1, [texte('A1', 'a')]))
        ],
            apresFeuilles: '<definedNames><definedName name="$nom">F1!A1'
                '</definedName></definedNames>')));
        expect(t.warnings, signale ? ['ignored_parts'] : isEmpty);
      }
    });

    test('feuille de graphique : nom lu, contenu signalé', () {
      final p = partiesClasseur([
        FeuilleTest(ligne(1, [texte('A1', 'a')])),
        const FeuilleTest('', nom: 'Courbe'),
      ]);
      const rels = 'xl/_rels/workbook.xml.rels';
      p[rels] = p[rels]!.replaceFirst(
          'worksheet" Target="worksheets/sheet2.xml',
          'chartsheet" Target="chartsheets/sheet2.xml');
      p['xl/chartsheets/sheet2.xml'] = p.remove('xl/worksheets/sheet2.xml')!;
      final t = _lu(buildStoredZip(p));
      expect(t.text, 'Feuille : F1\na\n\nFeuille : Courbe\n');
      expect(t.warnings, ['ignored_parts']);
    });
  });

  test('protégé par mot de passe : code « chiffre » ; autre OLE : incohérent',
      () {
    const ole = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];
    final nom = [
      for (final c in 'EncryptedPackage'.codeUnits) ...[c, 0],
    ];
    final r = _refuse([...ole, ...List.filled(600, 0), ...nom], 'chiffre');
    expect(motifRefusIngestion(r), 'encrypted');
    _refuse([...ole, ...List.filled(600, 0)]);
    _refuse(utf8.encode('nom;prénom'));
  });

  group('bornes communes à toutes les parties', () {
    final parties = partiesClasseur([
      FeuilleTest(ligne(1, [texte('A1', 'a' * 2000)])),
      FeuilleTest(ligne(1, [texte('A1', 'b' * 2000)]), nom: 'F2'),
    ]);
    final deux = buildStoredZip(parties);

    void tropDense(IngestResult r) {
      expect((r as IngestRefused).code, refusArchiveTropDense);
      expect(motifRefusIngestion(r), 'too_large');
    }

    test('octets, balises et caractères se cumulent', () {
      final lues = [
        for (final MapEntry(key: nom, value: contenu) in parties.entries)
          if (nom != '[Content_Types].xml') contenu,
      ].join();
      final octets = utf8.encode(lues).length;
      final balises = '<'.allMatches(lues).length;
      expect(ingestXlsx(deux, maxOctets: octets, maxBalises: balises),
          isA<IngestedText>());
      tropDense(ingestXlsx(deux, maxOctets: octets - 1));
      tropDense(ingestXlsx(deux, maxBalises: balises - 1));
      // Chaque feuille tient sous ce plafond ; leur somme, non.
      tropDense(ingestXlsx(deux, maxCaracteres: 3000));
    });

    test('taille annoncée mensongère : plafond pendant la décompression', () {
      final p = partiesClasseur([const FeuilleTest('')]);
      tropDense(ingestXlsx(
          buildZip([
            for (final MapEntry(key: nom, value: contenu) in p.entries)
              nom == 'xl/sharedStrings.xml'
                  ? ZipTestEntry(nom, contenu + ' ' * 200000,
                      compression: ZipCompression.deflated,
                      declaredUncompressedSize: 10)
                  : ZipTestEntry(nom, contenu),
          ]),
          maxOctets: 20000));
    });
  });
}
