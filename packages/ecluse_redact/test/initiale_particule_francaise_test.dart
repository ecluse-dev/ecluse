/// P2-1098 (décision 295) : « Prénom I. Le Nom ». La particule française à
/// majuscule arrêtait la lecture : « Vu Anne G. Le Goff » masquait « Anne G. »
/// et laissait « Le Goff » en clair. Les indices restent ceux de P2-1040.
/// Phrases et noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const prenoms = [
  'Anne', 'Marie', 'Sophie', 'Julien', 'Nicolas', //
  'Camille', 'Thomas', 'Claire', 'Lucie', 'Antoine',
];
const particules = ['Le', 'La', 'Du', 'De', 'De La'];
const radicaux = ['Brumel', 'Quorvaux', 'Drouvier', 'Vautrin'];

void main() {
  Future<String> masque(String t, [Dossier? d]) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  test('200 noms à particule, aucun en clair', () async {
    final clairs = <String>[];
    var i = 0;
    for (final prenom in prenoms) {
      for (final particule in particules) {
        for (final nom in radicaux) {
          final texte = (i++).isEven
              ? 'Vu $prenom G. $particule $nom lundi.'
              : '$prenom T. $particule $nom, présente ce matin.';
          if ((await masque(texte)).contains(nom)) clairs.add(texte);
        }
      }
    }
    expect(i, 200);
    expect(clairs, isEmpty);
  });

  // Ce que cette lecture trouve derrière « Le », « La »… ne donne rien à
  // apprendre au dossier : sinon « Poste » ou « Consigne » seraient masqués
  // dans toute la pièce suivante. Les autres lecteurs ne sont pas mesurés ici.
  test('aucun patronyme à apprendre d’un mot courant à particule', () {
    final lecteur = PrenomInseeDetector(PrenomsInsee.integre());
    final appris = <String>[];
    for (final prenom in [
      'Soline', 'Ilyes', 'Aboubacar', 'Nolwenn', 'Björn', 'Wiliam', 'Timéo', //
      ...prenoms,
    ]) {
      for (final article in particules) {
        for (final mot in ['Poste', 'Semaine', 'Consigne', 'Couche']) {
          final texte = 'Vu $prenom B. $article $mot, à revoir.';
          for (final e in lecteur.initialeCentrale(texte)) {
            final nom = NameDetector.patronymeCentral(e.value, e.confidence);
            if (nom != null) appris.add('$texte -> $nom');
          }
        }
      }
    }
    expect(appris, isEmpty);
  });

  for (final texte in [
    'Salle B. La Fontaine libre.',
    'Appeler Marie B. La réunion est annulée.',
    'Vu Annexe B. Le Protocole.',
    'Vu Compte B. Le Rendu.',
  ]) {
    test('reste comme avant : $texte', () async {
      expect(await masque(texte), contains(texte.split('B. ').last));
    });
  }

  test('lettre étrangère : le patronyme reste masqué dans la pièce suivante',
      () async {
    final d = Dossier();
    await masque('Vu Margit G. Le Åkesson lundi.', d);
    expect(await masque('Åkesson rappellera demain.', d),
        isNot(contains('Åkesson')));
  });

  test('restauration exacte', () async {
    const texte = 'Vu Anne G. De La Brumel lundi.';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('un sigle ou un nom commun ouvre une phrase neuve', () async {
    for (final suite in ['La MSA est à revoir.', 'Le Traitement est changé.']) {
      final r = await Ecluse.redact('Vu Claude B. $suite');
      expect(r.maskedText, endsWith(suite));
    }
  });
}
