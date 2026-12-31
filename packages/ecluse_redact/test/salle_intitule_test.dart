import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1693 : « Salle⇥Fournisseur », en-tête d'une liste sans personne, était lu
/// comme un prénom et un nom (640 témoins sur 640). Données synthétiques.
void main() {
  Future<String> masque(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText;
  }

  test('deux intitulés de colonne restent lisibles', () async {
    for (final t in [
      'Salle\tFournisseur',
      'SALLE\tFOURNISSEUR',
      'Salle \tFournisseur',
      'Salle\t\t\tFournisseur',
      'Référence\tDésignation\tLivré le\tSalle\tFournisseur\n'
          'R12\tchaise\t12/03/2026\tB2\tMobilo',
      'Salle\tPrénom\tNom',
      'Poste\tSalle\tResponsable\nAccueil\tB2\tdirection',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('une personne reste masquée', () async {
    expect(await masque('Marie Salle\tFournisseur'), isNot(contains('Salle')));
    expect(
        await masque('M. Salle Fournisseur'), isNot(contains('Fournisseur')));
    expect(await masque('Salle\tMartin'), isNot(contains('Martin')));
    expect(
        await masque('Prénom\tNom\nSalle\tZelgof'), isNot(contains('Zelgof')));
  });

  // Cas de la sonde de #2364 : « Salle » est le nom d'une personne.
  test('« Salle » rattaché à une personne reste masqué', () async {
    for (final i in [
      'Fournisseur', 'Prénom', 'Désignation', 'Référence', 'Responsable', //
    ]) {
      for (final t in [
        'J. Salle\t$i',
        'J. Salle $i',
        'ZELGOF, Salle\t$i',
        'Salle $i, née le 12/03/1941',
        'Nom : Salle $i : Zelgof',
      ]) {
        expect(await masque(t), isNot(contains('Salle')), reason: t);
      }
    }
  });
}
