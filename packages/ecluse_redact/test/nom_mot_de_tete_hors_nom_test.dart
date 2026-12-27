import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/name_detector.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// P2-1410 : « Ajoute Julie », « Prévenir Julie » : le mot de tête reste
/// lisible. Personnes inventées.
void main() {
  test('aucun mot n’est un nom ni un prénom de l’Insee', () {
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
          normName(l.split('\t').first),
      ]);
    }
    expect(NameDetector.motsDeTeteHorsNom, hasLength(54));
    expect(NameDetector.motsDeTeteHorsNom.map(normName).where(connus.contains),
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
}
