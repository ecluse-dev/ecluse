// P2-1436 (fiche 2 de P2-1387) : l'initiale collée au nom dans une signature.
// Noms et numéros inventés.
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('« SZorbel » est masqué quand le nom reparaît avec le prénom', () async {
    final s = await _masque('SZorbel\n\nSoazelig Zorbel\nAide-soignante\n'
        '06 39 98 00 01');
    expect(s, isNot(contains('SZorbel')));
  });

  test('le courriel au même nom suffit', () async {
    for (final a in ['s.zorbel', 'szorbel']) {
      final s = await _masque('Cordialement,\nSZorbel\n$a@exemple.test');
      expect(s, isNot(contains('SZorbel')), reason: a);
    }
  });

  test('les positions sont celles du mot', () async {
    const t = 'ÉQuorvaux\n\nÉlouann Quorvaux';
    final r = await Ecluse.redact(t);
    expect(
        r.entities.any((e) =>
            e.type == EntityType.nom &&
            e.start == 0 &&
            e.end == 'ÉQuorvaux'.length),
        isTrue);
  });

  test('une marque à deux capitales reste lisible sans preuve', () async {
    for (final marque in ['EBay', 'DMax', 'BMagazine', 'QPark']) {
      final s = await _masque('Voici la liste.\n$marque\nCatalogue');
      expect(s, contains(marque));
    }
  });

  test('une autre initiale ne prouve rien', () async {
    final s = await _masque('TZorbel\n\nSoazelig Zorbel\n06 39 98 00 01');
    expect(s, contains('TZorbel'));
  });
}
