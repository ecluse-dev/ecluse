/// P2-1120 (décision 302), règle 2 : « Dr Margit G. Le Nom ». Le prénom
/// inconnu des listes écartait la lecture malgré la civilité : « Vu Dr Margit
/// G. Le Brumel » laissait « Le Brumel » en clair. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const prenoms = [
  'Margit', 'Ildiko', 'Teuta', 'Zsofia', 'Ragna', //
  'Kerstin', 'Borghild', 'Eerika', 'Tuva', 'Hedvig',
];
const civilites = ['Dr', 'Mme', 'M.', 'Docteur', 'Pr'];
const particules = ['Le', 'La', 'Du', 'De La'];
const radicaux = ['Brumel', 'Quorvaux', 'Drouvier', 'Vautrin'];
const mots = ['Poste', 'Semaine', 'Consigne', 'Couche'];

void main() {
  Future<String> masque(String t, [Dossier? d]) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  test('200 noms derrière une civilité, 20 en clair au plus', () async {
    final clairs = <String>[];
    var i = 0;
    for (final prenom in prenoms) {
      for (final civilite in civilites) {
        for (final nom in radicaux) {
          final particule = particules[i % particules.length];
          final texte = switch (i++ % 3) {
            0 => 'Vu $civilite $prenom G. $particule $nom lundi.',
            1 => '$civilite $prenom T. $particule $nom, présente ce matin.',
            _ => 'Merci de rappeler $civilite $prenom M. $particule $nom.',
          };
          if ((await masque(texte)).contains(nom)) clairs.add(texte);
        }
      }
    }
    expect(i, 200);
    expect(clairs.length, lessThanOrEqualTo(20), reason: clairs.join('\n'));
  });

  // Fiche : rien de nouveau appris au dossier. La lecture ajoutée ne donne
  // aucun patronyme à apprendre, mot courant ou non.
  test('la lecture sous civilité n’apprend rien au dossier', () {
    final lecteur = PrenomInseeDetector(PrenomsInsee.integre());
    final appris = <String>[];
    for (final prenom in ['Margit', 'Nolwenn']) {
      for (final particule in particules) {
        for (final mot in mots) {
          final texte = 'Vu Dr $prenom B. $particule $mot, à revoir.';
          for (final e in lecteur.initialeCentrale(texte)) {
            final nom = NameDetector.patronymeCentral(e.value, e.confidence);
            if (nom != null) appris.add('$texte -> $nom');
          }
        }
      }
    }
    expect(appris, isEmpty);
  });

  // Une civilité loin devant, ou sans personne, ne change rien.
  for (final texte in [
    'Vu Annexe B. Le Protocole.',
    'Vu le Dr. Compte B. La MSA est à revoir.',
    'Salle B. La Fontaine libre.',
  ]) {
    test('reste lisible : $texte', () async {
      expect(await masque(texte), contains(texte.split('B. ').last));
    });
  }

  test('restauration exacte', () async {
    const texte = 'Vu Dr Margit G. Le Brumel lundi.';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
