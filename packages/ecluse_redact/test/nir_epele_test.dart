import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1541 : NIR écrits par paires ou chiffre par chiffre. Données synthétiques.
void main() {
  Future<String> masque(String s) async => (await Ecluse.redact(s)).maskedText;

  group('clé fausse derrière libellé', () {
    for (final s in [
      'NIR : 18 50 53 91 23 45 61 2',
      'NIR18 50 53 91 23 45 61 2',
      'N° SS : 1 8 5 0 5 3 9 1 2 3 4 5 6 1 2',
      'N° de sécurité sociale\n1 8 5 0 5 3 9 1 2 3 4 5 6 1 2',
    ]) {
      test('« ${s.replaceAll('\n', ' ⏎ ')} »', () async {
        final m = await masque(s);
        expect(m, contains('[NIR_1]'));
        expect(m, isNot(matches(RegExp(r'[0-9] [0-9]'))));
      });
    }

    test('positions : le libellé et la suite restent lisibles', () async {
      const n = '18 50 53 91 23 45 61 2';
      final r = await Ecluse.redact('NIR : $n, à vérifier.');
      expect(r.entities.single.start, 6);
      expect(r.entities.single.value, n);
      expect(r.maskedText, 'NIR : [NIR_1], à vérifier.');
    });
  });

  test('un NIR court ne prend pas le code postal : la commune reste masquée',
      () async {
    for (final s in [
      'NIR : 18 50 53 91 23 25000 Besançon',
      'NIR : 1 8 5 0 5 3 9 1 2 3 25000 Besançon',
      'N° SS : 1 85 05 39 12 3 25200 Montbéliard',
      'N° SS : 1 8 5 0 5 3 9 1 2 3 39100 Dole, Mme Morel',
    ]) {
      final m = await masque(s);
      for (final commune in ['Besançon', 'Montbéliard', 'Dole']) {
        expect(m, isNot(contains(commune)), reason: s);
      }
    }
  });

  test('« sécurité sociale » et « n° d\'assuré » annoncent aussi un NIR',
      () async {
    for (final s in [
      'n° d\'assuré : 18 50 53 91 23 45 61 2',
      'Sécurité sociale 18 50 53 91 23 45 61 2',
    ]) {
      expect(await masque(s), endsWith('[NIR_1]'), reason: s);
    }
  });

  test('sous une colonne « NIR », à clé fausse, par paires', () async {
    expect(await masque('NOM;NIR\nZorbel;18 50 53 91 23 45 61 2'),
        endsWith(';[NIR_1]'));
  });

  test('Corse à clé juste, chiffre par chiffre, sans libellé', () async {
    final corps = '185052A123456';
    final cle = 97 - int.parse(corps.replaceFirst('2A', '19')) % 97;
    final n = '$corps${cle.toString().padLeft(2, '0')}'.split('').join(' ');
    expect(
        await masque('Merci de noter $n ici.'), 'Merci de noter [NIR_1] ici.');
  });

  test('les téléphones par paires ne sont pas lus comme des NIR', () async {
    for (final s in [
      'Téléphones : 06 39 98 57 03 04',
      'NIR absent, joindre 02 61 91 12 34',
      'Dossier NIR en cours. 01 99 00 12 34 01 99 00 56 78',
    ]) {
      final r = await Ecluse.redact(s);
      expect(r.entities.where((e) => e.type == EntityType.nir), isEmpty,
          reason: s);
    }
  });
}
