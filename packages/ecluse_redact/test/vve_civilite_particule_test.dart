import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1855 : « Vve » et « fratrie » devant une civilité ou une particule.
/// Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const noms = ['Zelgof', 'Brilirc', 'Kermolin', 'Druvarc'];

  test('le nom devant une civilité est masqué', () async {
    for (final nom in noms) {
      for (final civilite in [
        'M.', 'Mme', 'Mlle', 'Monsieur', 'Madame', 'Dr', 'Docteur', //
      ]) {
        for (final indice in ['Vve', 'La fratrie']) {
          final texte = '$indice $nom $civilite Belcourt est là.';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          expect(sortie, isNot(contains('Belcourt')), reason: texte);
        }
      }
    }
  });

  test('« Vve » devant une particule en minuscules', () async {
    for (final nom in noms) {
      for (final particule in [
        'de ', 'd’', "d'", 'du ', 'de la ', 'van ', 'van der ', //
      ]) {
        final texte = 'Chambre 4 : Vve $particule$nom, fils présent.';
        expect(await masque(texte), 'Chambre 4 : Vve [NOM_1], fils présent.',
            reason: texte);
      }
    }
    expect(await masque('Vve de La Tour'), 'Vve [NOM_1]');
  });

  test('ce qui ne nomme personne reste lisible', () async {
    for (final texte in [
      'Vve de guerre.',
      'Vve de Mars dernier.',
      'Vve du CCAS.',
      'Vve SAVS',
      'La fratrie MSA',
      'La fratrie de La Tour est suivie.',
    ]) {
      expect(await masque(texte), texte);
    }
    expect(await masque('Vve de M. Belcourt'), 'Vve de [NOM_1]');
    // Le sigle suivi d'un nom de structure : rien n'est découvert.
    expect(await masque('Vve SAVS Les Tilleuls'), isNot(contains('Tilleuls')));
  });

  // Seconde sonde de #2551 : « M » sans point est peut-être une initiale.
  test('un « M » sans point ne repart pas en clair', () async {
    for (final suite in [
      'Chambre 12', 'RAS', 'RDV mardi', 'GIR 2', 'Lundi 3 mai', //
      'Fille présente', 'Est absente.',
    ]) {
      for (final indice in ['Vve', 'La fratrie']) {
        final texte = '$indice Zelgof M $suite';
        expect(await masque(texte), '$indice [NOM_1] $suite', reason: texte);
      }
    }
    for (final texte in ['Vve Zelgof M Belcourt', 'Vve Zelgof M. Belcourt']) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('Zelgof')), reason: texte);
      expect(sortie, isNot(contains('Belcourt')), reason: texte);
    }
  });

  // Sonde de #2551 : « Médecin » est aussi un patronyme. Une garde sur les
  // deux-points le laissait en clair ; le masquer en trop est le coût accepté.
  test('« Médecin » reste masqué, avec ou sans deux-points', () async {
    for (final (texte, attendu) in [
      ('Vve Médecin est là.', 'Vve [NOM_1] est là.'),
      (
        'La fratrie Médecin : Tom et Léa sont placés.',
        'La fratrie [NOM_1] : [NOM_2] et [NOM_3] sont placés.',
      ),
      (
        'Fratrie Médecin : suivie par l’ASE.',
        'Fratrie [NOM_1] : suivie par l’ASE.'
      ),
      ('La fratrie Médecin : Dr Belcourt', 'La fratrie [NOM_1] : Dr [NOM_2]'),
      ('La Fratrie Médecin\t: Léo', 'La Fratrie [NOM_1]\t: [NOM_2]'),
    ]) {
      expect(await masque(texte), attendu, reason: texte);
    }
  });
}
