/// P2-1024 (`agent/specs/P2-1019.md`, tâches C et E) : masquage étendu des
/// communes et des pays, éteint par défaut. Tout est inventé.
library;

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _communes = {FamilleEtendue.communes};
const _pays = {FamilleEtendue.pays};

Future<RedactResult> _masque(String texte, Set<FamilleEtendue> etendu) async {
  final r = await Ecluse.redact(texte, etendu: etendu);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte,
      reason: 'restauration inexacte');
  return r;
}

Iterable<String> _lieux(RedactResult r) =>
    r.entities.where((e) => e.type == EntityType.lieu).map((e) => e.value);

/// P2-1046 : une commune qui est aussi un mot courant n'est lue que derrière un
/// code postal, « commune de » ou « mairie de ». Témoins écrits par un agent qui
/// n'avait lu ni le détecteur ni le dépôt. Tout est inventé.
List<String> _communesLues(String texte) =>
    [for (final e in const CommuneDetector().detect(texte)) e.value];

const _temoinsMotsCourants = <String, List<String>>{
  'prep': [
    'Passer à Table à midi avec le groupe du rez-de-chaussée.',
    'Le résident a du mal à Change de position sans aide.',
    'Merci de vous reporter à Plan de soins avant la toilette.',
    'Retour de Chambre après la sieste, humeur stable.',
    'La discussion a porté sur Grand appareillage et fauteuil roulant.',
    'Surveiller l\'apparition de Signes de déshydratation.',
    'Reprise progressive de Marche avec déambulateur.',
    'Travail sur Corps et mémoire en atelier le jeudi.',
    'L\'équipe tend vers Bonne coordination entre les relèves.',
    'Patient calme depuis Angoisse nocturne de la semaine dernière.',
    'Penser à Port des bas de contention dès le lever.',
    'La question de Charge en soins sera revue en réunion.',
    'On revient sur Sens du toucher lors de la séance sensorielle.',
    'Aide partielle à Repas, surveillance des fausses routes.',
    'Sortie de Bain sans incident, peau bien séchée.',
    'Le bilan porte sur Sommeil et agitation vespérale.',
    'Orienter la personne vers Salle commune après le goûter.',
    'Aucune plainte depuis Pose du nouveau matelas.',
    'Penser à Pain mixé pour le dîner.',
    'Besoin de Lit médicalisé à réception de la prescription.',
    'Le point sur Garde du week-end est joint au compte rendu.',
    'Adapter la consigne à Fauteuil confortable et cale-pieds.',
    'Procédure de Tri du linge à relire par les nouveaux arrivants.',
    'La formation porte sur Gestes d\'urgence.',
    'Les palettes avancent vers Quai numéro trois.',
    'Contrôle effectué depuis Poste de soins du deuxième étage.',
    'Penser à Source du dysfonctionnement avant de conclure.',
    'Demande de Pont roulant pour le déchargement.',
    'Rappel sur Ordre de passage à la douche.',
    'Les cartons sont à ranger près de Réserve, à Droite de l\'entrée.',
    'Le traitement est à Jour depuis la dernière visite.',
    'Il faudra revenir à Terme sur ce point avec le médecin.',
    'Changement de Poste prévu pour l\'agent de nuit.',
    'Vigilance accrue vers Fin de service.',
    'La cadre insiste sur Place des familles dans le projet.',
    'Le colis est passé de Main en main sans signature.',
    'Mise à Plat du planning avant les congés.',
    'Retour à Calme après intervention de l\'infirmier.',
    'Vérification de Niveau du réservoir d\'oxygène.',
    'Depuis Chute du mois dernier, la prudence reste de mise.',
    'Le résident participe à Jardin thérapeutique chaque mardi.',
    'Accès à Cour intérieure autorisé avec accompagnant.',
    'Note de Service diffusée à l\'ensemble du personnel.',
    'Le groupe de travail s\'oriente vers Choix partagé du menu.',
    'Rien à signaler sur Pli fessier lors du change.',
    'Depuis Levée de la contention, aucune agitation.',
    'Commande de Gants à passer avant vendredi.',
    'Attention à Sol glissant après le ménage.',
    'La synthèse de Vie quotidienne est attendue lundi.',
    'Renvoi vers Fiche de liaison pour le détail des horaires.',
    'Mise à Feu vert de la procédure après validation qualité.',
    'Reste à Mettre à jour le registre des entrées.',
    'Le matériel est revenu de Prêt en bon état.',
    'L\'exposé sur Humeur et fatigue a duré une heure.',
    'Pensez à Pause entre deux transferts.',
    'Transmission de Consigne écrite à la relève.',
    'La réflexion sur Lien social continue en équipe.',
    'Surveillance de Voie veineuse toutes les quatre heures.',
    'Aller vers Autonomie reste l\'objectif du trimestre.',
    'Le nombre de Couches utilisées est à noter chaque matin.',
  ],
  'capitales': [
    'Motif : TROUBLE DE MARCHE',
    'Observation : PATIENT A LA TABLE DU REPAS',
    'Consigne : CHANGE COMPLET MATIN ET SOIR',
    'Commentaire : PLAN DE SOINS A REVOIR',
    'Objet : DEMANDE DE CHAMBRE INDIVIDUELLE',
    'Remarque : GRAND FAUTEUIL A PREVOIR',
    'Alerte : SIGNES DE DESHYDRATATION',
    'Bilan : TOILETTE DU CORPS AU LAVABO',
    'Avis : BONNE TOLERANCE DU TRAITEMENT',
    'Symptôme : ANGOISSE A LA TOMBEE DE LA NUIT',
    'Équipement : PORT DE BAS DE CONTENTION',
    'Sujet : CHARGE DE TRAVAIL EN HAUSSE',
    'Atelier : EVEIL DES SENS',
    'Surveillance : RISQUE DE CHUTE A LA DOUCHE',
    'Régime : PAIN MIXE ET EAU GELIFIEE',
    'Transmission : SOMMEIL AGITE DEPUIS LUNDI',
    'Libellé : LIVRAISON A QUAI AVANT MIDI',
    'Statut : DOSSIER EN ATTENTE DE SIGNATURE',
    'Décision : SORTIE SUR AVIS MEDICAL',
    'Note : REPAS PRIS A LA SALLE COMMUNE',
    'Incident : BRIS DE VERRE DANS LE COULOIR',
    'Instruction : MISE A JOUR DU REGISTRE',
    'Réclamation : LINGE MANQUANT AU RETOUR',
    'Activité : JARDIN ET CUISINE LE MERCREDI',
    'Diagnostic infirmier : ALTERATION DE LA MOBILITE',
    'Priorité : PREVENTION DES ESCARRES',
    'Entretien : POINT AVEC LA FAMILLE SUR RENDEZ-VOUS',
    'Matériel : LIT A HAUTEUR VARIABLE',
    'Contrôle : NIVEAU DE LA CUVE A LA BAISSE',
    'Affectation : POSTE DE NUIT A POURVOIR',
    'Mouvement : RETOUR DE CONSULTATION A PIED',
    'Aide : MARCHE AVEC CANNE A DROITE',
    'Projet : PLACE DES PROCHES DANS LE SOIN',
    'Titre : NOTE DE SERVICE SUR LES CONGES',
    'Humeur : CALME ET SOURIANTE CE MATIN',
    'Douleur : GENE A LA JAMBE GAUCHE',
    'Hydratation : BOIRE A CHAQUE PASSAGE',
    'Stock : RUPTURE DE GANTS TAILLE MOYENNE',
    'Retour : COLIS ABIME A LA RECEPTION',
    'Orientation : SUIVI PAR LE KINE A PREVOIR',
    'Vigilance : SOL GLISSANT DEVANT LA PORTE',
    'Rappel : TRI DES DECHETS DE SOINS',
    'Demande : PRET DE FAUTEUIL ROULANT',
    'Ordre du jour : BILAN DE LA GARDE',
    'Situation : REFUS DE LA PRISE EN CHARGE',
    'Conduite à tenir : LEVER EN DEUX TEMPS',
    'Procédure : LAVAGE DES MAINS A L\'ENTREE',
    'Évaluation : SENS DE L\'ORIENTATION DIMINUE',
    'Compte rendu : REUNION A TABLE RONDE',
    'Appareil : CHARGE DE LA BATTERIE A VERIFIER',
    'Lieu de pose : FACE INTERNE DU BRAS',
    'Geste : CHANGE DU PANSEMENT TOUS LES DEUX JOURS',
    'Action : RANGEMENT DE LA RESERVE',
    'Planning : GRAND MENAGE LE VENDREDI',
    'Consigne de nuit : RONDE TOUTES LES DEUX HEURES',
    'Signalement : FUITE SOUS LE LAVABO',
    'Catégorie : PLAN DE FORMATION ANNUEL',
    'Toilette : BONNE PARTICIPATION DU RESIDENT',
    'Qualité : ECART RELEVE SUR LA TRACABILITE',
    'Sécurité : PORTE COUPE-FEU MAINTENUE FERMEE',
  ],
  'nombre': [
    'Référence 45210 Charge incomplète au départ.',
    'Facture n° 78123 Plan de maintenance annuel.',
    'Lot 36504 Change complet taille moyenne.',
    'Dossier 52817 Chambre double demandée.',
    'Total 14250 Table comprise, hors livraison.',
    'Commande 90342 Grand format en rupture.',
    'Bon de livraison 27816 Marche antidérapante pour escalier.',
    'Ticket 61409 Signes d\'usure sur la sangle.',
    'Inventaire 33872 Corps de pompe à remplacer.',
    'Devis 80156 Bonne pour accord à signer.',
    'Enregistrement 24963 Angoisse signalée à la relève.',
    'Colis 57038 Port payé par l\'expéditeur.',
    'Article 19450 Sens unique de montage.',
    'Avoir 68214 Pain livré en double.',
    'Fiche 41377 Repas mixé à confirmer.',
    'Matricule interne 73015 Poste à pourvoir.',
    'Série 29684 Lit à commande électrique.',
    'Numéro 84501 Bain thérapeutique non facturé.',
    'Référence 12096 Gants nitrile sans poudre.',
    'Lot 65743 Couches de nuit absorption forte.',
    'Facture 39820 Sommeil et confort, coussin de positionnement.',
    'Bordereau 47261 Palette filmée et cerclée.',
    'Code produit 56308 Fauteuil garde-robe pliant.',
    'Demande 91027 Salle à réserver pour la formation.',
    'Archive 22485 Note classée sans suite.',
    'Incident 70639 Chute sans conséquence déclarée.',
    'Commande 34192 Verre à découpe nasale.',
    'Dossier 86470 Pièce manquante à réclamer.',
    'Bon 15837 Source lumineuse pour la veilleuse.',
    'Stock 62954 Prise murale défectueuse.',
    'Article 43709 Cale de maintien latéral.',
    'Référence 75286 Plateau repas isotherme.',
    'Facture 28041 Transport aller et retour.',
    'Lot 93517 Savon doux en bidon.',
    'Dossier 17362 Suite à donner avant la fin du mois.',
    'Ordre de travail 58420 Porte coulissante bloquée.',
    'Réception 31968 Carton ouvert à la livraison.',
    'Total 46075 Unités comptées en réserve.',
    'Ticket 69831 Fenêtre difficile à fermer.',
    'Contrat 82193 Terme reconduit tacitement.',
    'Quittance 25748 Solde réglé en une fois.',
    'Commande 49316 Drap de glisse réutilisable.',
    'Lot 77624 Bande élastique adhésive.',
    'Référence 13589 Rampe d\'accès amovible.',
    'Fiche 54902 Trousse de secours à compléter.',
    'Devis 67135 Pose incluse dans le prix.',
    'Numéro 20471 Alerte doublon dans le registre.',
    'Facture 95206 Location de matériel au trimestre.',
    'Envoi 38754 Pli recommandé sans accusé.',
    'Dossier 71490 Recours en cours d\'examen.',
    'Inventaire 44863 Balance à étalonner.',
    'Série 63027 Pompe à nutrition révisée.',
    'Bon 89345 Mousse de protection pour barrières.',
    'Lot 26918 Eau gélifiée parfum menthe.',
    'Référence 51674 Tapis de sol antifatigue.',
    'Commande 72058 Niveau à bulle pour l\'atelier.',
    'Ticket 18293 Alarme déclenchée par erreur.',
    'Demande 40786 Congé à valider par la direction.',
    'Total 96412 Étiquettes imprimées cette année.',
    'Avoir 35129 Retour accepté après contrôle.',
  ],
  'etiquette': [
    'Type de Table : ronde',
    'Fréquence du Change : quatre fois par jour',
    'Plan de prévention : actualisé',
    'Numéro de Chambre : non renseigné',
    'Taille Grand modèle : oui',
    'Signes observés : pâleur et fatigue',
    'Périmètre de Marche : vingt mètres',
    'Soins du Corps : aide partielle',
    'Bonne pratique : identifier chaque flacon',
    'Sens de circulation : antihoraire',
    'Niveau d\'Angoisse : modéré',
    'Frais de Port : offerts',
    'Charge maximale : cent vingt kilos',
    'Régime du Repas : sans sel',
    'Qualité du Sommeil : fragmentée',
    'Type de Lit : médicalisé',
    'Température du Bain : trente-sept degrés',
    'Salle réservée : la petite',
    'Mode de Pose : adhésif',
    'Choix du Pain : complet',
    'Tour de Garde : de nuit',
    'Référent du Tri : à désigner',
    'Poste occupé : aide-soignant',
    'Source du signalement : famille',
    'Accès au Quai : sur badge',
    'Ordre de priorité : deuxième',
    'Date de Fin : à préciser',
    'Place assise : près de la fenêtre',
    'Main dominante : gauche',
    'Aspect du Pli : sec et intact',
    'Risque de Chute : élevé',
    'Activité au Jardin : arrosage',
    'Entretien de la Cour : hebdomadaire',
    'Chef de Service : poste vacant',
    'Pointure des Gants : moyenne',
    'État du Sol : humide',
    'Projet de Vie : en cours de rédaction',
    'Fiche de Prêt : signée',
    'Humeur du Jour : enjouée',
    'Durée de la Pause : quinze minutes',
    'Voie d\'administration : orale',
    'Degré d\'Autonomie : partiel',
    'Stock de Couches : suffisant',
    'Sortie du Linge : mardi matin',
    'Retour au Calme : après dix minutes',
    'Point de Vigilance : hydratation',
    'Lien de parenté : neveu',
    'Terme du contrat : indéterminé',
    'Pont élévateur : en maintenance',
    'Feu de signalisation interne : vert',
    'Droit à l\'image : refusé',
    'Face examinée : antérieure',
    'Rampe d\'accès : installée',
    'Porte coupe-feu : conforme',
    'Solde du compte : créditeur',
    'Suite à donner : aucune',
    'Cale de maintien : sous les talons',
    'Drap de glisse : disponible',
    'Eau gélifiée : parfum citron',
    'Alerte en cours : non',
  ],
};

void main() {
  group('communes masquées', () {
    for (final (texte, valeur) in const [
      ('Visite prévue à Ornans demain.', 'Ornans'),
      ('Le car part de Pontarlier tôt.', 'Pontarlier'),
      ('Route vers Morteau coupée.', 'Morteau'),
      ('Elle vient d’Audincourt chaque semaine.', 'Audincourt'),
      ('Stage près de Saint-Vit en avril.', 'Saint-Vit'),
      ('Signé à La Rochelle ce jour.', 'La Rochelle'),
      ('Accueil à Lons-le-Saunier ouvert.', 'Lons-le-Saunier'),
      ('Courrier reçu à la mairie de Baume-les-Dames.', 'Baume-les-Dames'),
      ('Adressé à 25300 Pontarlier Cedex.', 'Pontarlier'),
      ('DÉPART À MORTEAU REPORTÉ.', 'MORTEAU'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, _communes);
        expect(r.maskedText, isNot(contains(valeur)), reason: r.maskedText);
      });
    }
  });

  group('communes : mots laissés', () {
    for (final texte in const [
      'Secteur Ornans à revoir.',
      'Ornans reste fermé.',
      'Le bilan est prévu au mois de Mars.',
      'Point à Noter pour la réunion.',
      'La fiche de Synthèse est prête.',
      'Il a Grand faim ce soir.',
      'Merci à Dole Martin pour son aide.',
      'CRISE D\'ANGOISSE EN FIN DE SOIRÉE.',
      'CHANGEMENT DE CHAMBRE DEMANDÉ.',
      'MME X N\'A PAS REÇU SON BULLETIN.',
      'COMPTE RENDU DE LA REUNION BUDGET.',
    ]) {
      test(texte, () async {
        expect(_lieux(await _masque(texte, _communes)), isEmpty);
      });
    }
  });

  group('pays masqués', () {
    for (final (texte, valeur) in const [
      ('Né en Algérie, arrivé enfant.', 'Algérie'),
      ('Retour du Portugal lundi.', 'Portugal'),
      ('Famille installée aux États-Unis.', 'États-Unis'),
      ('Il vient de Côte d\'Ivoire.', 'Côte d\'Ivoire'),
      ('Elle est née en Guinée équatoriale.', 'Guinée équatoriale'),
      ('Passeport du Mali présenté.', 'Mali'),
      ('NÉ AU MAROC EN 1950.', 'MAROC'),
      ('NÉ EN ALGERIE EN 1950.', 'ALGERIE'),
    ]) {
      test('$texte → $valeur', () async {
        final r = await _masque(texte, _pays);
        expect(_lieux(r), contains(valeur), reason: r.maskedText);
      });
    }
  });

  test('« île Maurice » est lue comme un pays, « Maurice » seul non', () {
    const d = PaysDetector();
    expect(d.detect('Voyage à l’île Maurice.').single.value, 'Maurice');
    expect(d.detect('Maurice a bien dormi.'), isEmpty);
  });

  test('« en Israël » est lu comme un pays ; le prénom seul l\'emporte',
      () async {
    expect(const PaysDetector().detect('Il part en Israël.').single.value,
        'Israël');
    final r = await _masque('Il part en Israël bientôt.', _pays);
    expect(r.maskedText, isNot(contains('Israël')));
  });

  group('pays : mots laissés', () {
    for (final texte in const [
      'Maurice a bien dormi.',
      'Dominique passe cet après-midi.',
      'La dinde sera servie à midi.',
      'Menu algérien apprécié.',
      'Rendez-vous rue du Canada.',
      'Réunion en salle Sénégal.',
      'Atelier au square d\'Italie.',
      'Elle travaille pour France Travail.',
    ]) {
      test(texte, () async {
        expect(_lieux(await _masque(texte, _pays)), isEmpty);
      });
    }
  });

  test('option éteinte : ni commune ni pays masqué', () async {
    const texte = 'Visite à Ornans, retour du Portugal.';
    expect(_lieux(await _masque(texte, const {})), isEmpty);
  });

  test('un « [LIEU_1] » déjà écrit ne reçoit pas le même jeton', () async {
    const texte = 'Le modèle a écrit [LIEU_1] ; visite à Ornans.';
    final r = await _masque(texte, _communes);
    expect(r.maskedText, isNot(contains('[LIEU_1] ;')));
    expect(r.maskedText, contains('[LIEU_'));
  });

  test('le journal d\'audit porte le type « lieu » et reste intact', () async {
    final sink = InMemoryAuditSink();
    final journal =
        JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 23));
    await Ecluse.redact('Visite à Ornans.',
        etendu: _communes, journal: journal);
    expect(sink.entries.single.counts, {'lieu': 1});
    expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
  });

  test('longue liste de lieux : le temps reste borné', () async {
    final texte = 'à Ornans, du Portugal, ' * 2000;
    final chrono = Stopwatch()..start();
    const CommuneDetector().detect(texte);
    const PaysDetector().detect(texte);
    expect(chrono.elapsed, lessThan(const Duration(seconds: 3)));
  });

  for (final MapEntry(key: famille, value: phrases)
      in _temoinsMotsCourants.entries) {
    test('témoins « $famille » : 5 % masqués au plus', () {
      final pris = [
        for (final p in phrases)
          if (_communesLues(p).isNotEmpty) p,
      ];
      // Phrases synthétiques : les afficher ne fait fuiter personne.
      // ignore: avoid_print
      print('témoins $famille : ${pris.length} / ${phrases.length}');
      expect(pris.length * 100, lessThanOrEqualTo(phrases.length * 5),
          reason: pris.join('\n'));
    });
  }

  group('mot courant : lu derrière un code postal, commune ou mairie de', () {
    for (final (texte, valeur) in const [
      ('Adressé à 25300 Charge.', 'Charge'),
      ('Courrier : 3 rue Haute, 70000 Marche', 'Marche'),
      ('Écrire à la mairie de Table.', 'Table'),
      ('Né dans la commune de Chambre.', 'Chambre'),
      ('Adressé à 25300 Grand Cedex.', 'Grand'),
    ]) {
      test(texte, () => expect(_communesLues(texte), [valeur]));
    }
  });

  group('mot courant : laissé', () {
    for (final texte in const [
      'Passer à Table à midi.',
      'Il n\'a pas envie de Change ce matin.',
      'Surveillance de Corps étrangers.',
      'Motif : CRISE D\'ANGOISSE',
      'Consigne : PAS DE PORT DE CHARGE',
      'Acte : AIDE A LA MARCHE',
      'Facture n° 20231 Marche à suivre.',
      'Lot 30012 Table élévatrice.',
      'Commande 33001 Four.',
      'Type de Table : ronde',
      'Nombre de Pas : 300',
    ]) {
      test(texte, () => expect(_communesLues(texte), isEmpty));
    }
  });

  test('une commune qui n\'est pas un mot courant reste lue', () {
    expect(_communesLues('Visite à Ornans, retour de Morteau.'),
        ['Ornans', 'Morteau']);
  });

  test('pays en capitales sans accent : toujours lus', () {
    expect([
      for (final e in const PaysDetector().detect('NÉ EN EGYPTE, ETATS-UNIS'))
        e.value,
    ], [
      'EGYPTE',
      'ETATS-UNIS'
    ]);
  });
}
