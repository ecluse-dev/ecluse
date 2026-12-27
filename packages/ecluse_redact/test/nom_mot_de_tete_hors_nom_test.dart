import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// P2-1432 (reprise de P2-1410) : « Ajoute Julie », « Aussi Julie » : le mot
/// de tête reste lisible. Personnes inventées.
void main() {
  test('aucun mot n’est une clé de l’Insee, ni une partie d’une clé', () {
    final connus = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final octets =
          File('../ecluse_reference/assets/$fichier').readAsBytesSync();
      connus.addAll([
        for (final l
            in const LineSplitter().convert(utf8.decode(gzip.decode(octets))))
          ' ${normName(l.split('\t').first)} ',
      ]);
    }
    expect(NameDetector.motsDeTeteHorsNom, hasLength(51));
    // Une seule chaîne : « SI » est trouvé dans « AIT SI ALI ».
    final cles = connus.join('\n');
    expect(
        NameDetector.motsDeTeteHorsNom
            .where((m) => cles.contains(' ${normName(m)} ')),
        isEmpty);
  });

  for (final mot in NameDetector.motsDeTeteHorsNom) {
    final tete = '${mot[0].toUpperCase()}${mot.substring(1)}';
    test('$tete reste lisible, le prénom et le nom sont masqués', () async {
      for (final nom in const ['Julie', 'Julie Zorbavel']) {
        final texte = '$tete $nom, à la réunion.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, '$tete [NOM_1], à la réunion.');
        final e = r.entities.single;
        expect(texte.substring(e.start, e.end), nom);
      }
    });
  }

  test('un nom de l’Insee devant un prénom reste masqué', () async {
    final r = await Ecluse.redact('Martin Julie, à la réunion.');
    expect(r.maskedText, '[NOM_1], à la réunion.');
  });

  // Les noms composés que la sonde de P2-1410 voyait coupés.
  for (final (texte, attendu) in const [
    ('Si Ahmed viendra demain.', '[NOM_1] viendra demain.'),
    ('SI ALI Karim, né en 1980.', '[NOM_1], né en 1980.'),
    ('SI MOHAMED Karim, né en 1980.', '[NOM_1], né en 1980.'),
    ('DE METS JULIE', '[NOM_1]'),
    ('Ait Si Ali Karim est absent.', 'Ait [NOM_1] est absent.'),
  ]) {
    test('nom composé entier : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, attendu);
    });
  }

  // P2-1427 : la place et les capitales ne changent rien.
  test('en tête, au milieu d’une phrase et en capitales', () async {
    final fautes = <String>[];
    for (final mot in NameDetector.motsDeTeteHorsNom) {
      final tete = '${mot[0].toUpperCase()}${mot.substring(1)}';
      for (final nom in const ['Julie', 'Julie Zorbavel']) {
        for (final (avant, m, n, apres) in [
          ('', tete, nom, ', à la réunion.'),
          ('La fiche dit ', mot, nom, ' à la réunion.'),
          ('La fiche dit ', tete, nom, ' à la réunion.'),
          ('', mot.toUpperCase(), nom.toUpperCase(), ', À LA RÉUNION.'),
          (
            'LA FICHE DIT ',
            mot.toUpperCase(),
            nom.toUpperCase(),
            ' À LA RÉUNION.'
          ),
        ]) {
          final texte = '$avant$m $n$apres';
          final r = (await Ecluse.redact(texte)).maskedText;
          // En capitales, le « À » qui suit est pris avec le nom, comme sur
          // `main` : seuls le mot de tête et le nom sont éprouvés ici.
          if (!r.startsWith('$avant$m [NOM_1]') ||
              n.split(' ').any(r.contains)) {
            fautes.add('$texte -> $r');
          }
        }
      }
    }
    expect(fautes, isEmpty);
  });

  test('devant une tabulation, le mot reste masqué, son voisin aussi',
      () async {
    final r = await Ecluse.redact('Aussi QUILMARREC Zorvanec\tAussi\tJulie');
    expect(r.maskedText, isNot(contains('QUILMARREC')));
  });
}
