import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1594 : un prénom de la table de l'Insee en tête de ligne, suivi de
/// deux-points, est masqué (mesures P2-1569 et P2-1587). Personnes inventées.
const groupes = <String, String>{
  'français anciens':
      'Marie Jeanne Monique Nicole Françoise Colette Ginette Odette Yvette Simone '
          'Paulette Huguette Josiane Liliane Denise Raymonde Andrée Suzanne Lucienne Marcelle '
          'Jean Michel Pierre André Claude René Roger Robert Marcel Lucien '
          'Gérard Bernard Daniel Maurice Raymond Fernand Gaston Henri Georges Albert',
  'français récents': 'Léa Manon Chloé Emma Jade Louise Alice Lina Louna Léane '
      'Maëlys Ambre Romane Lilou Zoé Inaya Agathe Capucine Élise Clémence '
      'Lucas Hugo Enzo Nathan Théo Timéo Mathéo Nolan Noah Liam '
      'Ethan Sacha Gabin Maël Axel Tiago Ylan Kylian Evan Yanis',
  'arabes et berbères':
      'Fatima Khadija Aïcha Yasmina Samira Nadia Leïla Farida Zohra Malika '
          'Soraya Latifa Hafida Naïma Salima Meriem Amel Sihem Imane Ines '
          'Mohamed Ahmed Karim Rachid Mustapha Abdelkader Saïd Hocine Brahim Youssef '
          'Mehdi Sofiane Walid Nabil Farid Kamel Djamel Mokhtar Ilyes Rayan',
  'Afrique de l’Ouest et centrale':
      'Aminata Fatoumata Mariama Awa Kadiatou Ramata Coumba Binta Ndèye Adama '
          'Assa Djeneba Hawa Oumou Rokia Safiatou Nafissatou Aïssatou Sira Fanta '
          'Mamadou Moussa Ibrahima Ousmane Abdoulaye Cheikh Modou Sekou Boubacar Lamine '
          'Souleymane Bakary Demba Samba Drissa Yaya Kouadio Koffi Chinedu Kwame',
  'Europe et Asie':
      'Maria Ana Fatma Elif Zeynep Agnieszka Katarzyna Oksana Ioana Giulia '
          'Svetlana Ingrid Birgit Conchita Pilar Linh Mei Priya Thi Xuan '
          'Antonio José Manuel Joaquim Mehmet Mustafa Andrzej Piotr Ion Giuseppe '
          'Vasile Dmitri Klaus Pablo Anil Sanjay Minh Wei Arjun Hiroshi',
};

/// Les 232 libellés de soin et de formulaire de P2-1587.
const libelles =
    'Nuit Jour Matin Soir Midi Repas Douche Toilette Lever Coucher Sieste '
    'Goûter Dîner Déjeuner Petit-déjeuner Hydratation Transit Selles Urines '
    'Douleur Sommeil Humeur Comportement Mobilité Transfert Marche Chute '
    'Pansement Peau Plaie Escarre Tension Pouls Température Poids Taille '
    'Glycémie Saturation Traitement Médicament Allergie Régime Texture '
    'Boisson Activité Animation Visite Famille Sortie Retour Rendez-vous '
    'Transport Kiné Ergo Psy Médecin Infirmière Aide Équipe Relève '
    'Transmission Observation Constat Action Résultat Objectif Projet Bilan '
    'Synthèse Conclusion Remarque Note Attention Urgent Important Rappel '
    'Contact Objet Date Heure Lieu Service Chambre Unité Étage Secteur Aile '
    'Bâtiment Nom Prénom Âge Sexe Adresse Téléphone Courriel Motif '
    'Diagnostic Antécédents Histoire Examen Consigne Surveillance '
    'Prévention Contention Barrières Lit Fauteuil Canne Déambulateur '
    'Protection Change Incontinence Continence Appétit Alimentation '
    'Respiration Conscience Orientation Mémoire Langage Vue Audition '
    'Dentier Lunettes Appareil Linge Ménage Courrier Argent Coiffeur '
    'Pédicure Culte Lecture Musique Jardin Atelier Gym Mémo Info Question '
    'Réponse Demande Décision Accord Refus Présents Absents Excusés Invités '
    'Ordre Point Suite Prochaine Version Auteur Destinataire Référence '
    'Dossier Pièce Annexe Total Montant Durée Fréquence Début Fin Lundi '
    'Mardi Mercredi Jeudi Vendredi Samedi Dimanche Janvier Mars Avril Mai '
    'Juin Alerte Liberté Constance Pause Garde Congé Repos Formation '
    'Astreinte Absence Maladie Présence Arrivée Départ Entrée Admission '
    'Transfusion Perfusion Injection Insuline Vaccin Prélèvement Radio '
    'Scanner Écho Régulation Samu Soins Hygiène Confort Sécurité Autonomie '
    'Social Administratif Financier Juridique Tutelle Curatelle Mutuelle '
    'Caisse Aidant Référent Tuteur Proche Voisin Ami Fils Fille Époux '
    'Épouse Mère Père Frère Sœur ';

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('prénom absent de la liste écrite, suivi de deux-points', () async {
    for (final (entree, attendu) in const [
      ('Josiane : refus du soir.', '[NOM_1] : refus du soir.'),
      ('Kwame: a bien mangé.', '[NOM_1]: a bien mangé.'),
      ('Relève.\nYlan\u00A0: chute.', 'Relève.\n[NOM_1]\u00A0: chute.'),
      ('Relève.\r\n  Aïssatou : calme.', 'Relève.\r\n  [NOM_1] : calme.'),
    ]) {
      expect(await masque(entree), attendu, reason: entree);
    }
  });

  test('sans deux-points, ou avec un mot courant : rien ne change', () async {
    for (final t in const [
      'Josiane est à peser.',
      'Relève faite. Josiane : voir demain.',
      'Kiné : séance faite.',
      'Avril : planning affiché.',
      'Mai : congés à poser.',
      'Liberté : sortie accompagnée.',
    ]) {
      expect(await masque(t), t);
    }
  });

  test('devant un nombre, c’est une mesure : rien n’est masqué', () async {
    for (final t in const [
      'Min : 36,5\nMax : 38,9',
      'Max : 4 g par jour',
      'Max : 12 personnes',
      'Chance : 1 sur 10',
      'Min : ≥ 5',
      'Max :< 10',
      'Max : -2',
    ]) {
      expect(await masque(t), t);
    }
  });

  test(
      'les 232 libellés de P2-1587 : seul « Constance » est masqué, '
      'comme avant', () async {
    final mots = libelles.trim().split(' ');
    expect(mots, hasLength(232));
    final masques = [
      for (final mot in mots)
        if (await masque('$mot : bien pour le moment.') !=
            '$mot : bien pour le moment.')
          mot,
    ];
    expect(masques, ['Constance']);
  });

  test('au plus 10 prénoms sur 200 en clair', () async {
    final noms = [for (final g in groupes.values) ...g.split(' ')];
    expect(noms, hasLength(200));
    final enClair = [
      for (final p in noms)
        if ((await masque('$p : refus du traitement du soir.'))
            .startsWith('$p '))
          p,
    ];
    expect(enClair.length, lessThanOrEqualTo(10), reason: '$enClair');
  });
}
