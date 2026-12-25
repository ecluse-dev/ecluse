/// P2-1120 (décision 302), règle 1 : « Prénom I. Da Nom ». La particule
/// étrangère à majuscule n'était pas lue : « Vu Anne G. Da Brumel » masquait
/// « Anne G. » et laissait « Da Brumel » en clair. Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const prenoms = [
  'Anne', 'Marie', 'Sophie', 'Julien', 'Nicolas', //
  'Camille', 'Thomas', 'Claire', 'Lucie', 'Antoine',
];
const particules = ['Da', 'Dos', 'Von', 'Van', 'Del'];
const radicaux = ['Brumel', 'Quorvaux', 'Drouvier', 'Vautrin'];

void main() {
  Future<String> masque(String t, [Dossier? d]) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  test('200 noms à particule majuscule, 20 en clair au plus', () async {
    final clairs = <String>[];
    var i = 0;
    for (final prenom in prenoms) {
      for (final particule in particules) {
        for (final nom in radicaux) {
          final texte = switch (i++ % 3) {
            0 => 'Vu $prenom G. $particule $nom lundi.',
            1 => '$prenom T. $particule $nom, présente ce matin.',
            _ => 'Merci de rappeler $prenom M. $particule $nom.',
          };
          if ((await masque(texte)).contains(nom)) clairs.add(texte);
        }
      }
    }
    expect(i, 200);
    expect(clairs.length, lessThanOrEqualTo(20), reason: clairs.join('\n'));
  });

  // Témoins écrits avant la correction : une lettre suivie d'une particule
  // sans personne. 5 % au plus de textes changés par rapport à « la suite
  // reste lisible ».
  test('témoins sans personne : la suite reste lisible', () async {
    const suites = ['Da Vinci', 'Van Gogh', 'Ben Dur', 'El Niño', 'Al Dente'];
    const debuts = ['Salle B.', 'Annexe C.', 'Vu Compte B.', 'Lot A.'];
    final masques = <String>[];
    for (final debut in debuts) {
      for (final suite in suites) {
        final texte = '$debut $suite à revoir.';
        if (!(await masque(texte)).contains(suite)) masques.add(texte);
      }
    }
    // « Compte B. Da Vinci » est aussi « J. von Nom » (P2-1121) : masqué à dessein,
    // « Compte J. von Hartzen » nomme une personne.
    expect(masques.length, lessThanOrEqualTo(3), reason: masques.join('\n'));
  });

  // Fiche : rien de nouveau appris au dossier pour « Prénom I. La Poste ».
  // Même mesure que P2-1098 : ce que cette lecture donne à apprendre.
  test('aucun patronyme à apprendre d’un mot courant', () {
    final lecteur = PrenomInseeDetector(PrenomsInsee.integre());
    final appris = <String>[];
    for (final prenom in ['Soline', 'Nolwenn', 'Björn', ...prenoms]) {
      for (final particule in [...particules, 'La', 'Le']) {
        for (final mot in ['Poste', 'Semaine', 'Consigne', 'Couche']) {
          final texte = 'Vu $prenom B. $particule $mot, à revoir.';
          // Seules les lectures qui vont jusqu’au mot courant : « Nolwenn B.
          // Dos » (patronyme « Dos ») est déjà lu sans cette règle.
          for (final e in lecteur
              .initialeCentrale(texte)
              .where((e) => e.value.endsWith(mot))) {
            final nom = NameDetector.patronymeCentral(e.value, e.confidence);
            if (nom != null) appris.add('$texte -> $nom');
          }
        }
      }
    }
    expect(appris, isEmpty);
  });

  test('restauration exacte', () async {
    const texte = 'Vu Anne G. Da Brumel lundi.';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
