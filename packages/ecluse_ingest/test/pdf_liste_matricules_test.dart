/// P2-1558 : une liste « Agent Matricule Lundi … » exportée en PDF perd des
/// tabulations. Sans elles, la colonne des matricules n'est pas lue et le
/// matricule reste, en tout ou partie, en clair. Textes inventés.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_ingest/ecluse_ingest.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/pdf_construction.dart';

/// Une page d'une ligne de texte par élément, sans autre mise en page : les
/// colonnes sont perdues, comme dans le cas mesuré.
Uint8List _page(List<String> lignes) {
  final c = StringBuffer();
  var y = 760.0;
  for (final ligne in lignes) {
    c.write('BT /F1 10 Tf 72 $y Td ($ligne) Tj ET\n');
    y -= 16;
  }
  return _pdf(latin1.encode(c.toString()));
}

Uint8List _pdf(List<int> flux) {
  return pdfObjets([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /Font << /F1 5 0 R >> >> /Contents 4 0 R >>',
    '<< /Length ${flux.length} >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Courier '
        '/Encoding /WinAnsiEncoding >>',
  ], [
    null,
    null,
    null,
    flux,
    null
  ]);
}

String _lu(List<String> lignes) =>
    (ingestFile(_page(lignes), filename: 'a.pdf') as IngestedText).text;

/// Colonnes « Nom » et « Prénom » séparées par de grands blancs : elles sortent
/// tabulées, la suite de l'en-tête non.
String _page2() {
  final c = StringBuffer();
  var y = 760.0;
  for (final (a, b, suite) in [
    ('Nom', 'Prenom', 'Matricule Lundi Mardi'),
    ('Vordu', 'Emma', 'A11111 Soir CA'),
    ('Rodu', 'Paul', 'A22222 CA CA'),
  ]) {
    c.write('BT /F1 10 Tf 72 $y Td ($a) Tj ET\n');
    c.write('BT /F1 10 Tf 172 $y Td ($b) Tj ET\n');
    c.write('BT /F1 10 Tf 272 $y Td ($suite) Tj ET\n');
    y -= 16;
  }
  final flux = latin1.encode(c.toString());
  return (ingestFile(_pdf(flux), filename: 'a.pdf') as IngestedText).text;
}

void main() {
  test('matricule séparé par une espace ou collé au prénom : ses colonnes', () {
    expect(
        _lu([
          'Planning',
          'Agent Matricule Lundi Mardi',
          'Quelbat Hugo A38862 Soir CA',
          'Linbavin SarahA40707 Nuit Repos',
          'RODU Paul 45872 CA Matin',
        ]),
        'Planning\n'
        'Agent\tMatricule\tLundi\tMardi\n'
        'Quelbat Hugo\tA38862\tSoir\tCA\n'
        'Linbavin Sarah\tA40707\tNuit\tRepos\n'
        'RODU Paul\t45872\tCA\tMatin');
  });

  test('aucun matricule ne reste en clair après caviardage', () async {
    final texte = _lu([
      'Agent Matricule Lundi Mardi',
      'Sophie Vordu A38862 Soir CA',
      'Thomas Quelbat A48781 CA Matin',
      'Linbavin SarahA40707 Nuit Repos',
    ]);
    final caviarde = (await Ecluse.redact(texte)).maskedText;
    for (final matricule in ['38862', '48781', '40707']) {
      expect(caviarde, isNot(contains(matricule)));
    }
    expect(RegExp(r'\bA\b').hasMatch(caviarde), isFalse, reason: caviarde);
  });

  test('les jours entiers et abrégés sont tous lus', () {
    for (final jours in [
      'Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche',
      'Lun. Mar. Mer. Jeu. Ven. Sam. Dim.',
    ]) {
      expect(
          _lu([
            'Agent Matricule $jours',
            'Vordu Emma A11111 M S N CA RH M1 7h-14h',
            'Rodu Paul A22222 Matin Soir Nuit Repos RTT J2 21h-7h',
          ]).split('\n').first,
          'Agent\tMatricule\t${jours.split(' ').join('\t')}');
    }
  });

  test('jours datés : une colonne par jour', () {
    expect(
        _lu([
          'Nom Matricule Lun 05/10 Mar 06/10',
          'Vordu Emma A11111 Soir CA',
          'Rodu Paul A22222 CA CA',
        ]),
        'Nom\tMatricule\tLun 05/10\tMar 06/10\n'
        'Vordu Emma\tA11111\tSoir\tCA\n'
        'Rodu Paul\tA22222\tCA\tCA');
  });

  test('un tableau déjà tabulé n\'est pas refait', () {
    final lu = _page2();
    expect(lu, contains('Vordu\tEmma\tA11111'));
  });

  test('témoins : sans en-tête complet ou sans deux rangées, rien ne change',
      () {
    for (final lignes in [
      // Une colonne inconnue.
      [
        'Agent Matricule Service Lundi Mardi',
        'Quelbat Hugo A38862 Soir CA CA',
        'Rodu Paul A22222 CA CA CA',
      ],
      // Une phrase.
      [
        'Agent Matricule et dossier transmis lundi',
        'Voir le bureau 12345 avant midi demain',
      ],
      // Une seule rangée.
      ['Agent Matricule Lundi Mardi', 'Quelbat Hugo A38862 Soir CA'],
      // Une rangée irrégulière : couper le tableau en démasquerait la suite.
      [
        'Agent Matricule Lundi Mardi',
        'Quelbat Hugo A38862 Soir CA',
        'Rodu Paul A22222 CA CA',
        'Vordu Emma A11111 Matin CA Repos',
      ],
      // Un remplaçant dans une case de jour : la colonne ne le masquerait pas.
      [
        'Agent Matricule Lundi Mardi',
        'Vordu Emma A38862 Zorbel CA',
        'Rodu Paul A22222 CA Zorbel',
      ],
      // Le matricule d'un tiers dans une case de jour.
      [
        'Agent Matricule Lundi Mardi',
        'Vordu Emma A38862 A11111 CA',
        'Rodu Paul A22222 CA A11111',
      ],
      // Pas de matricule.
      ['Agent Matricule Lundi Mardi', 'Soir CA', 'Nuit CA'],
    ]) {
      expect(_lu(lignes), lignes.join('\n'));
    }
  });

  // Sonde de #2242 : la liste refaite, tabulée, prenait l'en-tête du tableau
  // placé au-dessus, et l'envoi était refusé pour ses colonnes en plus.
  test('sous un tableau, la liste reste telle quelle et l\'envoi passe',
      () async {
    final c = StringBuffer();
    var y = 760.0;
    for (final cellules in const [
      ['Nom', 'Prenom'],
      ['Morel', 'Jean'],
      ['Agent Matricule Lundi Mardi'],
      ['Quelbat Hugo A38862 Soir CA'],
      ['Linbavin Sarah A40707 Nuit Repos'],
    ]) {
      for (var i = 0; i < cellules.length; i++) {
        c.write('BT /F1 10 Tf ${36 + 164 * i} $y Td (${cellules[i]}) Tj ET\n');
      }
      y -= 16;
    }
    final lu = (ingestFile(_pdf(latin1.encode(c.toString())), filename: 'a.pdf')
            as IngestedText)
        .text;
    expect(lu, contains('Morel\tJean\nAgent Matricule Lundi Mardi\n'));
    final masque = (await Ecluse.redact(lu)).maskedText;
    expect(masque, isNot(contains('Morel')));
    expect(masque, isNot(contains('Quelbat')));
    expect(masque, isNot(contains('Linbavin')));
  });

  // Seconde sonde : une ligne sans mot entre le tableau et la liste le laisse
  // ouvert, et l'envoi était refusé de même.
  test('une ligne sans mot entre le tableau et la liste ne le ferme pas',
      () async {
    for (final entre in const ['12', '2027', '04/01/2027', '1/2', '12 13']) {
      final c = StringBuffer();
      var y = 760.0;
      for (final cellules in [
        ['Nom', 'Date de naissance'],
        ['Morel Jean', '12/03/1950'],
        [entre],
        ['Agent Matricule Lundi Mardi'],
        ['Quelbat Hugo A38862 Soir CA'],
        ['Linbavin Sarah A40707 Nuit Repos'],
      ]) {
        for (var i = 0; i < cellules.length; i++) {
          c.write(
              'BT /F1 10 Tf ${36 + 164 * i} $y Td (${cellules[i]}) Tj ET\n');
        }
        y -= 16;
      }
      final lu =
          (ingestFile(_pdf(latin1.encode(c.toString())), filename: 'a.pdf')
                  as IngestedText)
              .text;
      expect(lu, contains('\nAgent Matricule Lundi Mardi\n'), reason: entre);
      // L'envoi passe. La date du tableau du haut n'est pas regardée ici : une
      // telle ligne sous un tableau à deux colonnes la laisse lisible, avec ou
      // sans liste (défaut de la détection).
      final masque = (await Ecluse.redact(lu)).maskedText;
      expect(masque, isNot(contains('Quelbat')), reason: entre);
    }
  });
}
