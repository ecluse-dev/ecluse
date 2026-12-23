import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-969 (`agent/specs/P2-958.md`) : un guillemet seul au milieu ou à la fin
/// d'une cellule (pouce « 24" », « " » pour idem) est un caractère ordinaire.
/// Tout autre cas ambigu reste refusé (règle 4). Données synthétiques.
const _noms = ['Quorvel', 'Malvaux', 'Destrac', 'Guimard'];

Future<void> _masque(String texte, List<String> attendusMasques) async {
  final r = await Ecluse.redact(texte);
  for (final nom in attendusMasques) {
    expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
  }
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
}

void main() {
  for (final sep in [';', '\t', '|', ',']) {
    String t(List<String> lignes) =>
        lignes.map((l) => l.replaceAll(';', sep)).join('\n');
    final nom = sep == '\t' ? 'tabulation' : sep;

    group('séparateur $nom', () {
      test('pouce en fin de dernière ligne', () async {
        await _masque(t(['Agent;Poste', 'Quorvel;IDE', 'Malvaux;écran 24"']),
            ['Quorvel', 'Malvaux']);
      });

      test('pouce dès la première ligne de données', () async {
        await _masque(t(['Agent;Poste', 'Quorvel;écran 24"', 'Malvaux;IDE']),
            ['Quorvel', 'Malvaux']);
      });

      test('pouce au milieu d\'une cellule, avant la colonne de noms',
          () async {
        await _masque(
            t(['Matériel;Nom', 'écran 24" HP;Quorvel', 'TV 55" salon;Malvaux']),
            _noms.sublist(0, 2));
      });

      test('« " » pour idem, au milieu et à la fin', () async {
        await _masque(
            t([
              'Bénéficiaire;Service;Jour',
              'Quorvel;UHR;lundi',
              'Malvaux;";mardi',
              'Destrac;UHR; " ',
            ]),
            _noms.sublist(0, 3));
      });

      test('nom collé à un guillemet seul : masqué aussi plus loin', () async {
        await _masque(
            '${t(['Nom;Poste', 'Quorvel;IDE', 'Malvaux";AS'])}'
            '\n\nVu Malvaux lundi.',
            ['Quorvel', 'Malvaux']);
      });
    });
  }

  group('les refus voulus restent', () {
    const refus = {
      'guillemet ouvrant jamais fermé':
          'Agent;Poste\nQuorvel;IDE\nMalvaux;"de nuit',
      'champ ouvert, fermé, puis un guillemet seul':
          'Agent;Poste\nQuorvel;IDE\nMalvaux;"écran 24" large"',
      'ligne de prose à guillemet sous le tableau':
          'Agent;Poste\nQuorvel;IDE\nun écran 24" commandé',
      'colonne de trop avec un pouce':
          'Agent;Poste\nQuorvel;IDE\nMalvaux;écran 24";vu',
      // Sur `main`, le guillemet de la première ligne faisait ignorer tout le
      // tableau : la ligne fautive suivante passait, noms en clair.
      'colonne de trop sous une première ligne à pouce':
          'Agent;Poste\nQuorvel;écran 24"\nMalvaux;RH;vu',
      'colonne de trop sans guillemet':
          'Agent;Poste\nQuorvel;IDE\nMalvaux;RH;à voir',
    };
    for (final e in refus.entries) {
      test(e.key, () {
        expect(() => Ecluse.redact(e.value),
            throwsA(isA<TableauAmbiguException>()));
      });
    }
  });

  group('tableau auparavant ignoré : rien n\'est moins masqué', () {
    // La nouvelle cellule coupait le masquage plus long que la lecture
    // d'avant posait à cheval sur la tabulation.
    test('nom d\'une colonne voisine, avant une colonne de noms', () async {
      await _masque(
          'Téléphone\tNote\tNom Prénom\tNé(e) le\n'
          '03 84 64 00 00\tvoir Aubrenay\tMarc Le Goff"\t12/03/1985',
          ['Aubrenay', 'Le Goff']);
    });
  });

  test('un champ correctement cité qui contient le séparateur est inchangé',
      () async {
    await _masque('Nom;Note\n"Quorvel";"RAS ; à revoir"\nMalvaux;"24"" HD"',
        ['Quorvel', 'Malvaux']);
  });
}
