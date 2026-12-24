/// P2-1009 (décision 270) : un prénom de la table INSEE écrit seul, avec sa
/// majuscule, au milieu d'une phrase, est masqué. Règle P2 de
/// `agent/specs/P2-993.md`. Phrases et personnes inventées.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  group('masqué : prénom seul hors début de phrase', () {
    for (final (texte, prenom) in const [
      ('Nous avons reçu Souleymane ce matin.', 'Souleymane'),
      ('Le message vient de Josiane, à rappeler.', 'Josiane'),
      ('Merci de prévenir Yaroslav avant midi.', 'Yaroslav'),
      ('Le classeur de Jean-Pierre est resté ouvert.', 'Jean-Pierre'),
      ("Le dossier d'Amandine est complet.", 'Amandine'),
      ("On attend qu'Ousmane confirme.", 'Ousmane'),
      ('Participants : Fatoumata, Kevin.', 'Kevin'),
    ]) {
      test(texte, () async {
        expect(await _masque(texte), isNot(contains(prenom)));
      });
    }
  });

  group('lisible : début de phrase', () {
    // Sans majuscule significative : la règle ne lit pas ces places.
    for (final texte in const [
      'Souleymane est attendu à midi.',
      'Fin du service. Josiane reprend lundi.',
      'À faire :\n- Yaroslav à rappeler',
      '« Yaroslav viendra », dit la note.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });

  group('lisible : civilité, particule, code postal, nom d\'une chose', () {
    for (final (texte, mot) in const [
      ('Il habite à côté, Aube 57100, depuis mars.', 'Aube'),
      ('Adresse : Lyon Cedex 03, service des archives.', 'Lyon'),
      ('Nom du projet : Phoenix', 'Phoenix'),
    ]) {
      test(texte, () async => expect(await _masque(texte), contains(mot)));
    }

    test('le nom d\'un patient reste lu', () async {
      expect(await _masque('Nom du patient : Kevin'), isNot(contains('Kevin')));
    });

    test('« Da Silva » fait un seul nom', () async {
      expect(await _masque('L’infirmière Da Silva passe.'),
          'L’infirmière [NOM_1] passe.');
    });
  });

  group('lisible : mois, jours, fêtes et mots courants', () {
    for (final texte in const [
      'On prévoit un rendez-vous en Mai pour le bilan.',
      'La formation est décalée au mois de Mars.',
      'Le repas de la Toussaint est maintenu.',
      "Le goûter de l'Épiphanie aura lieu à 16 h.",
      'La décoration de la Chandeleur commence lundi.',
      "Le bureau de l'association France Travail est fermé.",
      'Le dossier du Patient est à jour.',
      'Voir la fiche Santé avant la visite.',
      // Sans accents, « Marié » se lit « Marie » dans la table de l'INSEE.
      'Le dossier de Marié a été transmis hier.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });

  test('coût accepté (décision 270) : une salle au nom de prénom', () async {
    expect(await _masque('La visio se tient dans la salle Émeraude.'),
        isNot(contains('Émeraude')));
  });

  test('un prénom seul n\'établit aucun patronyme dans le dossier', () async {
    final dossier = Dossier();
    final premier = await Ecluse.redact('Nous avons reçu Souleymane hier.',
        dossier: dossier);
    expect(premier.maskedText, isNot(contains('Souleymane')));
    final second =
        await Ecluse.redact('Souleymane reprend lundi.', dossier: dossier);
    expect(second.maskedText, 'Souleymane reprend lundi.');
    dossier.fermer();
  });

  test('la restauration rend le texte exact', () async {
    const texte = "Le dossier d'Amandine et celui de Kevin sont complets.";
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
