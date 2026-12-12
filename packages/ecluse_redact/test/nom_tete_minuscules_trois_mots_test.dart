import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-561 : la règle de #902 (un à trois mots en tête de ligne + séparateur +
/// date → nom) étendue (1) aux trois mots, que la lecture de base coupait
/// (« Jean Malorvin » + « Tarvenic ») et (2) aux noms en minuscules, sous
/// garde : séparateur « : » exclu et au moins un prénom connu. Chemin mesuré :
/// `Ecluse.redact`. Noms et dates synthétiques ; aucun texte réel.
void main() {
  const seps = ['-', '–', '—', ';', ',', '|', '/'];
  const dates = ['12/03/1950', '1951-07-02', '4 novembre 1948'];

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  group('trois mots : le nom entier est masqué', () {
    const noms = [
      'Jean Malorvin Tarvenic', 'Marie Brisquet Vorlande',
      'Zorglub de Quenelle', 'Anne Tarvenic Zorglub',
      'Paul Vorlande Quenelle', 'Rose Malorvin Brisquet', //
    ];
    for (final casse in ['initiales', 'capitales']) {
      test(casse, () async {
        var n = 0;
        for (final nom in noms) {
          final ecrit = casse == 'capitales' ? nom.toUpperCase() : nom;
          for (final sep in seps) {
            for (final date in dates) {
              final r = await masque('$ecrit $sep $date');
              for (final mot in ecrit.split(' ')) {
                if (mot.length < 4) continue;
                expect(r.contains(mot), isFalse, reason: 'mot en clair');
              }
              n++;
            }
          }
        }
        expect(n, greaterThanOrEqualTo(20));
      });
    }
  });

  group('minuscules : prénom connu, hors « : »', () {
    const noms = [
      'marie', 'claire dupuis', 'jean malorvin', 'anne tarvenic zorglub',
      'paul vorlande quenelle', 'sophie brisquet', 'lucas quenelle',
      'emma vorlande malorvin', 'hugo tarvenic', 'camille zorglub', //
    ];
    test('le nom entier est masqué (au moins 20 témoins)', () async {
      var n = 0;
      for (final nom in noms) {
        for (final sep in seps) {
          for (final date in dates.take(2)) {
            final r = await masque('Liste\n$nom $sep $date');
            for (final mot in nom.split(' ')) {
              if (mot.length < 4) continue;
              expect(r.contains(mot), isFalse, reason: 'mot en clair');
            }
            n++;
          }
        }
      }
      expect(n, greaterThanOrEqualTo(20));
    });

    test('garde « : » : la règle n\'ajoute rien, main fait foi', () async {
      // Avec « : » (séparateur d'un libellé), le troisième mot reste tel que
      // `main` le laisse : en clair. Avec un autre séparateur, il est masqué.
      for (final nom in [
        'anne tarvenic zorglub',
        'paul vorlande quenelle',
        'emma vorlande malorvin',
      ]) {
        final dernier = nom.split(' ').last;
        expect((await masque('$nom : 12/03/1950')).contains(dernier), isTrue,
            reason: 'la garde « : » est levée');
        expect((await masque('$nom - 12/03/1950')).contains(dernier), isFalse,
            reason: 'trois mots non masqués avec un tiret');
      }
    });

    test('libellés en minuscules : jamais masqués', () async {
      const libelles = [
        'date de sortie',
        'date de naissance',
        'ddn',
        'rdv',
        'date d\'entrée',
        'compte rendu',
        'admission',
        'naissance',
        'sortie',
        'transfert',
        'rapport',
        'ordonnance',
        'bilan',
        'ehpad',
        'foyer',
        'hôpital',
        'mdph',
        'cmp',
        'maison',
        'crèche',
        'date de la réunion',
        'date de fin',
        'date de début',
        'dlc',
        'dlu',
        'gir',
      ];
      for (final lib in libelles) {
        for (final sep in seps) {
          final texte = '$lib $sep 12/03/1950';
          final r = await masque(texte);
          expect(r.startsWith('[NOM'), isFalse,
              reason: 'libellé masqué comme nom');
        }
      }
    });

    test('un nom en minuscules sans prénom connu garde la lecture de main',
        () async {
      // Limite assumée (mesure dans la PR) : rien ne distingue « zorglub
      // quenelle » de « date de sortie » en minuscules.
      final r = await masque('zorglub quenelle - 12/03/1950');
      expect(r.contains('zorglub'), isTrue);
    });
  });

  group('voisins : la donnée voisine reste masquée', () {
    for (final texte in [
      'Jean Malorvin Tarvenic - 12/03/1950\nTél. 03 81 00 00 00',
      'Marie Brisquet Vorlande, 4 novembre 1948 : 25000 Besançon',
      'claire dupuis - 12/03/1950\nIPP 123456, EHPAD Les Tilleuls',
      'ZORGLUB DE QUENELLE ; 1951-07-02\ncourriel x.y@exemple.fr',
      'Paul Vorlande Quenelle / 12/03/1950, né à Pontarlier',
    ]) {
      test(texte.split('\n').first, () async {
        final r = await masque(texte);
        for (final mot in [
          'Malorvin', 'Tarvenic', 'Brisquet', 'Vorlande', 'dupuis', //
          'ZORGLUB', 'QUENELLE', 'Quenelle', '00 00 00', 'exemple.fr',
          'Tilleuls',
        ]) {
          expect(r.contains(mot), isFalse, reason: 'donnée en clair');
        }
      });
    }
  });
}
