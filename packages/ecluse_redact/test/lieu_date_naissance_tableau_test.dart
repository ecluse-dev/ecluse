import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1896 : « Besançon, le 13/01/1933 » sous « Lieu de naissance », et les
/// colonnes « Dt nais. » ou « D. naiss. », laissaient la date en clair.
void main() {
  const villes = ['Besançon', 'Dole', 'Lons-le-Saunier', 'Saint-Claude'];
  String deux(int n) => n.toString().padLeft(2, '0');
  String date(Random h) =>
      '${deux(1 + h.nextInt(28))}/${deux(1 + h.nextInt(12))}/'
      '${1925 + h.nextInt(40)}';

  /// Nombre de dates laissées en clair sur 50 tableaux.
  Future<int> enClair(
      String intitule, String Function(String, String) cellule) async {
    final hasard = Random(1896);
    var restes = 0;
    for (var i = 0; i < 50; i++) {
      final d = date(hasard);
      final valeur = cellule(villes[i % villes.length], d);
      final r =
          await Ecluse.redact('Nom\t$intitule\tChambre\nZelgof\t$valeur\t12\n');
      if (r.maskedText.contains(d)) restes++;
    }
    return restes;
  }

  final ecritures = <String, String Function(String, String)>{
    'ville, le date': (v, d) => '$v, le $d',
    'ville le date': (v, d) => '$v le $d',
    'ville, date': (v, d) => '$v, $d',
    'à ville le date': (v, d) => 'à $v le $d',
    'ville (département) le date': (v, d) => '$v (25) le $d',
  };

  for (final intitule in [
    'Lieu de naissance',
    'Lieu et date de naissance',
    'Date et lieu de naissance',
    'Date de naissance',
    'Dt nais.',
    'D. naiss.',
  ]) {
    for (final MapEntry(key: nom, value: ecriture) in ecritures.entries) {
      test('$intitule : $nom', () async {
        expect(await enClair(intitule, ecriture), 0);
      });
    }
  }

  for (final intitule in [
    'Lieu de naissance',
    'Dt nais.',
    'Dt. nais.',
    'D. naiss.',
    'D.naiss.',
    'Dt naiss',
  ]) {
    test('$intitule : date seule', () async {
      expect(await enClair(intitule, (v, d) => d), 0);
    });
  }

  test('la ville seule garde son traitement, les autres dates aussi', () async {
    const texte = 'Nom\tLieu de naissance\tEntrée\n'
        'Zelgof\tBesançon\t13/01/2020\n';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains('Besançon\t13/01/2020'));
  });

  test('sous « Lieu de naissance », la ville reste à côté de la date',
      () async {
    final r = await Ecluse.redact(
        'Nom\tLieu de naissance\tChambre\nZelgof\tBesançon, le 13/01/1933\t12\n');
    expect(r.maskedText, contains('Besançon, le [DATE_NAISSANCE_1]'));
  });
}
