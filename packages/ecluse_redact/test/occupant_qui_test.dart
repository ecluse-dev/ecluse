import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1720 : « Occupant » et « Qui » comme en-têtes de personne (mesure
/// P2-1703). Personnes inventées.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final (entete, separateur) in [
    (['Chambre', 'Occupant'], '\t'),
    (['Lit', 'Qui'], '\t'),
    (['Chambre', 'Occupant'], ' | '),
    (['Lit', 'Qui'], ' | '),
  ]) {
    String tableau(List<String> cases) => [
          entete,
          for (var i = 0; i < cases.length; i++) ['${12 + i}', cases[i]],
        ].map((l) => l.join(separateur)).join('\n');

    test('$entete « $separateur » : nom seul et initiale masqués', () async {
      final sortie = await masque(tableau(['Zelgof', 'B. Quorvaux']));
      expect(sortie, isNot(contains('Zelgof')));
      expect(sortie, isNot(contains('Quorvaux')));
      // Le reste du tableau, positions comprises, est intact.
      expect(sortie, startsWith(entete.join(separateur)));
      expect(sortie, contains('12$separateur'));
      expect(sortie, contains('13$separateur'));
    });

    test('$entete « $separateur » : états, lieux et sigles lisibles', () async {
      for (final mot in [
        'Libre', 'Fauteuil', 'Entretien', 'Sortie', 'Réservé', 'Isolement', //
        'Occupé', 'Lundi', 'Ornans', 'Saint-Claude', 'MDPH', 'IDE',
      ]) {
        final texte = tableau([mot, 'B. $mot']);
        expect(await masque(texte), texte);
      }
    });
  }

  test('« Qui » sans chambre ni lit : un plan d’actions reste lisible',
      () async {
    const texte = 'Action\tQui\nRevoir le protocole\tZelgof';
    expect(await masque(texte), texte);
  });

  test('« Occupant » seul suffit', () async {
    expect(
        await masque('Place\tOccupant\n4\tZelgof'), isNot(contains('Zelgof')));
  });

  test('un mot masqué dans la case n’est ni repris ni appris', () async {
    final dossier = Dossier();
    addTearDown(dossier.fermer);
    final un = await Ecluse.redact(
        'Chambre\tOccupant\n12\tPlomberie\n\nPlomberie à revoir.',
        dossier: dossier);
    expect(un.maskedText, endsWith('Plomberie à revoir.'));
    final deux = await Ecluse.redact('La plomberie fuit.', dossier: dossier);
    expect(deux.maskedText, 'La plomberie fuit.');
  });
}
