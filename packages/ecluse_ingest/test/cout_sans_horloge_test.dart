import 'dart:io';

import 'package:test/test.dart';

/// P2-603 (décision 127) : aucun test d'`ecluse_ingest` ne compare une durée
/// murale à un seuil de 1 s ou moins.
///
/// Pourquoi : ces seuils échouaient au hasard en CI, sans régression du
/// code (1,03 à 1,34 s pour `pdf_reexecutions_test`, 1,01 à 1,12 s pour
/// `pdf_formulaires_redessines_test` sur `main` et sur des PR de
/// documentation). Une durée de moins d'une seconde dépend de la charge de
/// la machine plus que du code ; les gardes de coût passent par les
/// compteurs de la marche (`support/travail.dart`) ou par une horloge
/// injectée.
///
/// Ce test relit les sources des tests. Il ne voit que les formes écrites
/// dans le dépôt jusqu'ici (`Duration(seconds: 1)` et moins, millisecondes
/// sous 1 000, médiane « + 300 ms ») : une forme nouvelle lui échapperait.
/// Les seuils plus larges (3 s et plus) restent permis : ce sont des gardes
/// contre un blocage, pas des mesures de coût fin.
void main() {
  test('aucun seuil de durée murale de 1 s ou moins dans les tests', () {
    final dossier = Directory('test');
    final fautes = <String>[];
    for (final f in dossier.listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      if (f.path.endsWith('cout_sans_horloge_test.dart')) continue;
      final lignes = f.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        final l = lignes[i];
        if (l.trimLeft().startsWith('//')) continue;
        if (_seuilCourt(l)) fautes.add('${f.path}:${i + 1}: ${l.trim()}');
      }
    }
    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });

  test('le relevé reconnaît les formes visées', () {
    for (final l in [
      'expect(duree, lessThan(const Duration(seconds: 1)));',
      'expect(duree, lessThan(uneSeconde));',
      'expect(chrono.elapsedMilliseconds, lessThan(1000));',
      "expect(durees[2], lessThan(300), reason: 'médiane');",
      'expect(masque <= 2 * reference || masque <= reference + 300, isTrue,',
      'expect(chrono.elapsed, lessThan(const Duration(milliseconds: 800)));',
    ]) {
      expect(_seuilCourt(l), isTrue, reason: l);
    }
    for (final l in [
      'expect(duree, lessThan(const Duration(seconds: 3)));',
      'expect(w.formExecutions, lessThan(20000));',
      'expect(brut.length, lessThan(32 * 1024));',
      'expect(w.scannedBytes, lessThan(1000));',
    ]) {
      expect(_seuilCourt(l), isFalse, reason: l);
    }
  });
}

final _dureeCourte = RegExp(
    r'Duration\((?:seconds:\s*[01]\b|milliseconds:\s*\d{1,3}\b|microseconds:)');
final _millis = RegExp(r'lessThan(?:OrEqualTo)?\(\s*(\d+)\s*\)');

/// Vrai si la ligne compare une durée à un seuil de 1 s ou moins.
bool _seuilCourt(String l) {
  if (!l.contains('expect(')) return false;
  if (l.contains('uneSeconde')) return true;
  if (l.contains('lessThan') && _dureeCourte.hasMatch(l)) return true;
  final duree = RegExp(r'elapsed|duree|durees|[mM]s\b|reference').hasMatch(l);
  if (!duree) return false;
  if (RegExp(r'reference\s*\+\s*\d+').hasMatch(l)) return true;
  final m = _millis.firstMatch(l);
  return m != null && int.parse(m.group(1)!) <= 1000;
}
