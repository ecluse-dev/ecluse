import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/mot_courant.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// P2-1251 : l'accord (« s », « e ») d'un mot du vocabulaire courant ne doit
/// pas rendre lisible un nom de l'Insee.
void main() {
  test('aucun nom ni prénom de l’Insee n’est un mot courant, accord compris',
      () {
    final connus = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final f = File('../ecluse_reference/assets/$fichier');
      final texte = utf8.decode(gzip.decode(f.readAsBytesSync()));
      connus.addAll([
        for (final l in const LineSplitter().convert(texte))
          normName(l.split('\t').first).toLowerCase(),
      ]);
    }
    expect(connus.length, greaterThan(200000));
    expect(connus.where(estMotCourant), isEmpty);
    expect(
        connus.where((n) => estMotCourant(n, const ['s', 'e', 'es'])), isEmpty);
  });

  test('l’accord d’un mot ordinaire reste courant', () {
    for (final mot in const ['bracelets', 'absentes', 'lavabos']) {
      expect(estMotCourant(mot), isTrue, reason: mot);
    }
  });

  for (final t in const [
    'mme quorvaux née chèze est arrivée',
    'la famille gardère est venue',
    'le client bordère est venu',
    'LE CLIENT DOISE EST VENU',
    'La petite Gardère dort.',
    'La petite Bordère dort.',
  ]) {
    test('masqué : $t', () async {
      final masque = (await Ecluse.redact(t)).maskedText.toLowerCase();
      for (final nom in const [
        'chèze',
        'gardère',
        'bordère',
        'doise',
        'borderes'
      ]) {
        expect(masque, isNot(contains(nom)));
      }
    });
  }
}
