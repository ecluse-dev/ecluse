import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-390 : faux positifs du FINESS 3-3-3 (P2-383).
///
/// La sonde de #692 a relevé des montants et des numéros groupés pris pour un
/// FINESS : les trois derniers groupes d'un montant (« 1 234 567 890 124
/// euros ») ou d'un numéro vert (« 0 800 850 5xx ») passent la clé de Luhn un
/// cas sur dix. Valeurs synthétiques : les clés sont calculées ici.
void main() {
  const detector = FinessDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  String avecCle(String huit) {
    for (var c = 0; c < 10; c++) {
      if (isLuhnValid('$huit$c')) return '$huit$c';
    }
    throw StateError('inatteignable');
  }

  String groupe(String neuf) =>
      '${neuf.substring(0, 3)} ${neuf.substring(3, 6)} ${neuf.substring(6)}';

  // Trois groupes de clé juste, à l'écriture d'un montant ou d'un numéro vert.
  final montant = groupe(avecCle('56789012'));
  final vert = groupe(avecCle('80085054'));
  final finess = groupe(avecCle('03105183'));

  group('un montant ou un numéro groupé n\'est pas un FINESS', () {
    for (final unite in const ['€', 'euros', 'EUR', 'euro', 'Euros']) {
      for (final sep in const [' ', ' ', ' ']) {
        test('montant « 1 234 … $montant$sep$unite » : rien', () async {
          final t = 'Facture : 1 234 $montant$sep$unite.';
          final types = (await detect(t)).map((e) => e.type);
          expect(types, isNot(contains(EntityType.finess)), reason: t);
        });
      }
    }

    test('montant derrière une date, suivi de €', () async {
      final t = 'Lot 11/08/2004 975 $montant €';
      final types = (await detect(t)).map((e) => e.type);
      expect(types, isNot(contains(EntityType.finess)), reason: t);
    });

    test('numéro vert précédé d\'un 0 isolé : rien', () async {
      final t = 'Appelez le 0 $vert (gratuit).';
      final types = (await detect(t)).map((e) => e.type);
      expect(types, isNot(contains(EntityType.finess)), reason: t);
    });

    test('numéro vert en tête de ligne', () async {
      final t = '0 $vert';
      final types = (await detect(t)).map((e) => e.type);
      expect(types, isNot(contains(EntityType.finess)), reason: t);
    });
  });

  group('sens sûr : un FINESS à clé juste reste masqué', () {
    test('sans unité ni zéro : masqué, positions exactes', () async {
      final t = 'Établissement 9051 $finess noté.';
      final e = await detect(t);
      expect(e, hasLength(1));
      expect(t.substring(e.single.start, e.single.end), finess);
    });

    test('avec le mot FINESS, une unité derrière ne change rien', () async {
      final t = 'FINESS $finess € noté.';
      final e = await detect(t);
      expect(e.where((x) => x.type == EntityType.finess), hasLength(1));
    });

    test('avec le mot FINESS, un 0 isolé devant ne change rien', () async {
      final t = 'FINESS 0 $finess noté.';
      final e = await detect(t);
      expect(e.where((x) => x.type == EntityType.finess), hasLength(1));
    });

    test('unité sur la ligne suivante : le FINESS reste masqué', () async {
      final t = 'Établissement 9051 $finess\neuros dus.';
      final e = await detect(t);
      expect(e.where((x) => x.type == EntityType.finess), hasLength(1));
    });

    test('un « 0 » qui termine un nombre n\'est pas un 0 isolé', () async {
      final t = 'Établissement 90 $finess noté.';
      final e = await detect(t);
      expect(e.where((x) => x.type == EntityType.finess), hasLength(1));
      final t2 = 'Établissement 100 $finess noté.';
      final e2 = await detect(t2);
      expect(e2.where((x) => x.type == EntityType.finess), hasLength(1));
    });

    test('mot commençant par « eur » : pas une unité', () async {
      final t = 'Établissement 9051 $finess europeen.';
      final e = await detect(t);
      expect(e.where((x) => x.type == EntityType.finess), hasLength(1));
    });
  });
}
