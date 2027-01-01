import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1799 : un FINESS à clé fausse derrière son étiquette restait en clair,
/// alors qu'un RPPS ou un ADELI dans le même cas est masqué. Numéros calculés,
/// de clé volontairement fausse.
void main() {
  /// Neuf chiffres dont la clé de Luhn est fausse.
  String faux(Random r) {
    final base = '70${List.generate(6, (_) => r.nextInt(10)).join()}';
    var c = r.nextInt(10);
    while (isLuhnValid('$base$c')) {
      c = (c + 1) % 10;
    }
    return '$base$c';
  }

  Future<RedactResult> lu(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r;
  }

  test('200 numéros masqués sous étiquette, avec l’avertissement', () async {
    final r = Random(1799);
    for (var i = 0; i < 200; i++) {
      final n = faux(r);
      final res = await lu('FINESS : $n');
      expect(res.maskedText, 'FINESS : [FINESS_1]');
      expect(res.warnings.join(), contains('à clé invalide'));
      expect(res.warnings.join(), isNot(contains(n)));
    }
  });

  test('écritures et colonne', () async {
    final n = faux(Random(1));
    final groupe = '${n.substring(0, 2)} ${n.substring(2, 5)} '
        '${n.substring(5, 8)} ${n.substring(8)}';
    for (final t in [
      'FINESS $n',
      'N° FINESS : $n',
      'finess n° $n',
      'FINESS géographique : $n',
      'FINESS juridique : $n',
      'N° FINESS ET : $n',
      'FINESS EJ $n',
      'FINESS : $groupe',
      'FINESS;Lits\n$n;40',
      'Nom\tN° FINESS\nFoyer\t$n',
    ]) {
      final m = (await lu(t)).maskedText;
      expect(m, isNot(contains(n)), reason: t);
      expect(m, isNot(contains(groupe)), reason: t);
    }
  });

  test('sans étiquette, ou sans numéro de neuf chiffres : inchangé', () async {
    final n = faux(Random(2));
    for (final t in [
      'Le total est $n.',
      'Référence : $n',
      'FINESS : non communiqué',
      'FINESS : 12 lits',
      'FINESS : ${n}12',
      'Le fichier FINESS compte $n lignes.',
    ]) {
      expect((await lu(t)).entities.where((e) => e.type == EntityType.finess),
          isEmpty,
          reason: t);
    }
  });
}
