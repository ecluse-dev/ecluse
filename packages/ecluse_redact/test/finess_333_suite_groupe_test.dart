import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-403 (décision 61, sonde sur #719) : un FINESS groupé 3-3-3 suivi d'un
/// groupe de cinq chiffres (code postal) ou de trois chiffres (montant) ne
/// laisse plus aucun de ses chiffres en clair dans ce que reçoit le LLM
/// (`Ecluse.redact`). Avant : le motif 3-3-3 refusait tout nombre suivi d'un
/// quatrième groupe, la fenêtre glissait, le FINESS partait en clair ou son
/// premier groupe restait lisible. Identifiants synthétiques, clés calculées.

String avecCle(int huit) {
  final base = huit.toString().padLeft(8, '0');
  for (var c = 0; c < 10; c++) {
    if (isLuhnValid('$base$c')) return '$base$c';
  }
  throw StateError('inatteignable');
}

String groupe(String n) =>
    '${n.substring(0, 3)} ${n.substring(3, 6)} ${n.substring(6)}';

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  final f1 = groupe(avecCle(13753556));
  final f2 = groupe(avecCle(40020679));
  final f3 = groupe(avecCle(21019001));

  final textes = <String, String>{
    'date, insécable, code postal':
        'ÉTABLISSEMENT 13/10/2005 $f1 25000 BESANÇON',
    'date, tabulation, montant': '01/02/2021\t$f2 150 euros',
    'sans date, code postal': 'Établissement $f1 25000 Besançon',
    'libellé FINESS, montant': 'FINESS $f2 150 euros',
    'nombres seuls, code postal': '$f1 25000',
    'nombres seuls, montant': '$f2 150',
    'date en points, montant': 'Vu le 12.03.2020 $f3 150 euros',
    'saut de ligne avant': 'Établissement 05/06/2019\n$f3 70000 Vesoul',
  };

  for (final t in textes.entries) {
    test('aucun groupe du FINESS en clair : ${t.key}', () async {
      final m = await masque(t.value);
      for (final g in [f1, f2, f3].expand((f) => f.split(' '))) {
        if (t.value.contains(g)) {
          // « 150 » et « 25000 » ne sont pas des groupes du FINESS.
          expect(m.contains(g), isFalse, reason: 'groupe $g dans « $m »');
        }
      }
      expect(m, contains('[FINESS_1]'));
    });
  }

  test('restauration à l\'octet près', () async {
    for (final t in textes.values) {
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('voisins : le code postal et la commune restent masqués (adresse)',
      () async {
    final m = await masque('Établissement $f1 25000 Besançon.');
    expect(m, isNot(contains('25000')));
    expect(m, isNot(contains('Besançon')));
  });

  test('voisins : nom et établissement avant et après restent masqués',
      () async {
    final m =
        await masque('Mme Hélène Garcia, Clinique du Parc, $f1 25000 Besançon, '
            'contact Pierre Durand.');
    expect(m, isNot(contains('Garcia')));
    expect(m, isNot(contains('Hélène')));
    expect(m, isNot(contains('Durand')));
    expect(m, isNot(contains('Parc')));
    expect(m, isNot(contains('25000')));
  });

  test('témoin : un SIRET de clé juste reste masqué en entier', () async {
    final m = await masque('SIRET 732 829 320 00124 noté.');
    expect(m.contains(RegExp(r'\d{3}')), isFalse, reason: m);
  });

  test('témoin : un montant à clé fausse n\'est pas masqué', () async {
    expect(await masque('Facture : 1 234 567 891 150 euros.'),
        'Facture : 1 234 567 891 150 euros.');
  });
}
