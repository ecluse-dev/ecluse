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

  // Pilote : jamais à moitié.
  test('« porte d’entrée » et ses semblables ne sont pas amputés', () async {
    for (final forme in [
      'porte d\'entrée',
      'porte d’entrée',
      'escalier d\'honneur',
      'porte a gauche',
      'Porte D\'Entrée',
    ]) {
      for (final texte in [
        'Adresse : $forme',
        'Nom;Adresse\nZelgof;$forme',
        'Nom\tAdresse\nZelgof\t$forme',
      ]) {
        expect(await masque(texte), contains(forme), reason: texte);
      }
    }
    for (final forme in ['porte 3 bis', 'Bât. 2ter']) {
      expect(await masque('Adresse : $forme'), isNot(contains('ter')));
      expect(await masque('Adresse : $forme'), isNot(contains('bis')));
    }
    for (final forme in ['porte b', 'appt b, 2e étage', 'Bât. b étage 2']) {
      expect(await masque('Adresse : $forme'), isNot(contains(forme)));
    }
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

  group('un nom derrière « Rés. » ou « lieu-dit » reste appris (sonde)', () {
    const noms = [
      'MORVAUX Karim',
      'TISSEREL Awa',
      'VAUDRIN Jean',
      'PELLEGAT Marie',
      'OUSTRY Paul',
      'Morvaux Karim',
    ];
    const tetes = [
      'Adresse : Rés. Les Vergers ',
      'Adresse : Rés. Vergers ',
      'Nom;Adresse\nX;Rés. Les Vergers ',
      'Nom;Adresse\nX;Rés. Vergers ',
      'Nom;Adresse\nX;lieu-dit Les Essarts ',
    ];
    for (final tete in tetes) {
      for (final nom in noms) {
        test('$tete$nom', () async {
          final patronyme = nom.split(' ').first;
          final dossier = Dossier();
          await Ecluse.redact('$tete$nom', dossier: dossier);
          final suite = await Ecluse.redact('$patronyme viendra jeudi.',
              dossier: dossier);
          expect(suite.maskedText.toLowerCase(),
              isNot(contains(patronyme.toLowerCase())));
        });
      }
    }
  });

  // « Rés. Les Vergers Morvaux (Karim) » n'est pas dans la liste : le patronyme
  // n'est pas appris sans cette règle non plus.
  test('un prénom entre parenthèses laisse le patronyme appris', () async {
    final dossier = Dossier();
    await Ecluse.redact('Adresse : Rés. Morvaux (Karim)', dossier: dossier);
    final suite =
        await Ecluse.redact('Morvaux viendra jeudi.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Morvaux')));
  });

  group('« Adresse IP », « Adresse MAC » ne sont pas des adresses', () {
    for (final texte in [
      'Adresse IP : porte 80',
      'Adresse MAC : bât 12',
      'Adresse IP : appt 4',
    ]) {
      test(texte, () async {
        expect(await masque(texte), texte);
      });
    }
  });
}
