import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1031 : le complément d'adresse seul sur sa ligne, entre la voie et le
/// code postal. Adresses inventées, graine fixe.
void main() {
  const voies = [
    '7 impasse des Charmilles',
    '12 rue des Lilas',
    '3 bis avenue Victor Quorvaux',
    '45 chemin de la Combe',
    '8 place du Marché',
  ];
  const communes = [
    '70160 Port-sur-Saône',
    '25000 Besançon',
    '39100 Dole',
    '90000 BELFORT',
  ];
  final hasard = Random(1031);
  String numero() => '${1 + hasard.nextInt(48)}';
  String lettre() => 'ABCDEF'[hasard.nextInt(6)];

  final mots = <String, String Function()>{
    'Bâtiment': () => 'Bâtiment ${lettre()}',
    'bât.': () => 'bât. ${lettre()}',
    'Appartement': () => 'Appartement ${numero()}',
    'Appt': () => 'Appt ${numero()}',
    'Apt.': () => 'Apt. ${numero()}',
    'Escalier': () => 'Escalier ${lettre()}',
    'Porte': () => 'Porte ${numero()}',
    'Étage': () => 'Étage ${numero()}',
    '3e étage': () => '${2 + hasard.nextInt(7)}e étage',
    'deux sur la ligne': () => 'Bâtiment ${lettre()}, appartement ${numero()}',
    'deux lignes': () => 'Bâtiment ${lettre()}\nAppartement ${numero()}',
  };

  for (final MapEntry(key: mot, value: ecrire) in mots.entries) {
    test('200 compléments « $mot » sur leur ligne : aucun en clair', () async {
      final fuites = <String>[];
      var n = 0;
      for (final voie in voies) {
        for (final commune in communes) {
          for (var i = 0; i < 10; i++) {
            final complement = ecrire();
            final fin = i.isEven ? '\n' : '\r\n';
            final texte = 'Mme Zélie Morvandel$fin$voie$fin'
                '${complement.replaceAll('\n', fin)}$fin$commune';
            final r = await Ecluse.redact(texte);
            final enClair = complement
                .split(RegExp(r'[\n,]'))
                .any((m) => r.maskedText.contains(m.trim()));
            if (enClair) fuites.add(texte);
            expect(Ecluse.restore(r.maskedText, r.mapping), texte);
            n++;
          }
        }
      }
      expect(n, 200);
      expect(fuites, isEmpty, reason: fuites.take(2).join(' | '));
    });
  }

  test('une ligne qui dit autre chose qu\'un complément reste lisible',
      () async {
    for (final ligne in [
      'Bâtiment C : chauffage en panne',
      'Porte 3 à repeindre',
      'Appartement 14 : fuite d\'eau',
      'Escalier B fermé',
      'Étage 2 en travaux',
    ]) {
      final r = await Ecluse.redact(
          '7 impasse des Charmilles\n$ligne\n70160 Port-sur-Saône');
      expect(r.maskedText, contains(ligne), reason: ligne);
    }
  });

  test('sans adresse des deux côtés, ou derrière une ligne vide : rien',
      () async {
    for (final texte in [
      '7 impasse des Charmilles\nBâtiment C\nRéunion à 14 h',
      'Compte rendu\nBâtiment C\n70160 Port-sur-Saône',
      '7 impasse des Charmilles\n\nBâtiment C\n\n70160 Port-sur-Saône',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('Bâtiment C'), reason: texte);
    }
  });

  test('coût linéaire sur une longue suite d\'adresses à compléments',
      () async {
    final texte =
        '7 impasse des Charmilles\nBâtiment C\n70160 Port-sur-Saône\n' * 400;
    final chrono = Stopwatch()..start();
    await Ecluse.detect(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 30)));
  });
}
