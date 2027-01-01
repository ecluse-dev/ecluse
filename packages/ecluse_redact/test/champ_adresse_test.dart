import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1757 : compléments et lieu-dit sous un libellé « Adresse ». Données
/// inventées.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const formes = [
    '3e étage',
    'Bâtiment B',
    'Bât. 3',
    'appartement 12',
    'Appt 7',
    'Rés. Les Vergers',
    'Bât. B, 3e étage, appt 12',
    'lieu-dit La Combe',
    'Lieudit Les Sorbiers',
  ];

  group('champ et colonne « Adresse »', () {
    for (final forme in formes) {
      for (final (nom, texte) in [
        ('champ', 'Nom : Zelgof\nAdresse : $forme'),
        ('colonne « ; »', 'Nom;Adresse\nZelgof;$forme'),
        ('colonne tabulée', 'Nom\tAdresse\nZelgof\t$forme'),
      ]) {
        test('$nom : $forme', () async {
          final m = await masque(texte);
          for (final mot in forme.split(RegExp(r'[ ,]+'))) {
            expect(m, isNot(contains(mot)), reason: m);
          }
          expect(m, isNot(contains('Zelgof')));
        });
      }
    }

    test('derrière une voie, le complément est masqué aussi', () async {
      final m = await masque('Adresse : 12 rue des Lilas, Bât. 3');
      expect(m, isNot(contains('Bât')));
      expect(m, isNot(contains('Lilas')));
    });
  });

  group('sans libellé « Adresse », rien ne change', () {
    for (final texte in [
      'Bâtiment C : chauffage en panne',
      'Le lieu-dit figure sur la carte.',
      'Le Bâtiment B est fermé pour travaux.',
      'Réunion au 2e étage à quatorze heures.',
      'Appartement témoin : visite annulée.',
      'Adresse : à confirmer, voir si la porte 3 ferme.',
      'Adresse : Bâtiment 2',
      'Nom;Adresse\n;lieu-dit Sans objet',
    ]) {
      test(texte, () async {
        expect(await masque(texte), texte);
      });
    }
  });
}
