import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/libelle_champ_detector.dart';
import 'package:test/test.dart';

/// Nom derrière un libellé de champ (P2-1001). Noms inventés par syllabes,
/// graine fixe : aucun ne vient d'une liste du dépôt.
final List<String> _noms = () {
  final alea = Random(1001);
  const debuts = [
    'Quor',
    'Stel',
    'Brav',
    'Zul',
    'Vorn',
    'Plaz',
    'Krem',
    'Dorv'
  ];
  const milieux = ['va', 'ri', 'ou', 'é', 'an', 'il'];
  const fins = ['vaux', 'quin', 'zel', 'drec', 'mont', 'nard', 'sky', 'lec'];
  String tire(List<String> l) => l[alea.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < 200) {
    noms.add('${tire(debuts)}${tire(milieux)}${tire(fins)}');
  }
  return noms.toList();
}();

final Map<String, String Function(String)> _formes = {
  'json': (v) => '{"patronyme": "$v", "id": 4}',
  'json apostrophes': (v) => "{'titulaire': '$v'}",
  'xml': (v) => '<patient><name>$v</name></patient>',
  'xml attribut': (v) => '<fiche titulaire="$v"/>',
  'clé=valeur': (v) => 'id=4&bénéficiaire=$v;statut=ok',
  'libellé bénéficiaire': (v) => 'Bénéficiaire : $v',
  'libellé titulaire': (v) => 'Titulaire : $v, compte courant',
  'libellé gras': (v) => '**Destinataire** : $v pour information',
};

/// Écritures d'un nom : une seule valeur par nom, à tour de rôle.
String _ecriture(int i) {
  final n = _noms[i];
  return switch (i % 5) {
    0 => n,
    1 => n.toUpperCase(),
    2 => 'Mylène $n',
    3 => 'Le $n',
    _ => '$n-Stelvan',
  };
}

void main() {
  const detecteur = LibelleChampDetector();

  for (final MapEntry(key: forme, value: ecrit) in _formes.entries) {
    test('$forme : 0 / 200 en clair, clés intactes, restauration exacte',
        () async {
      var enClair = 0;
      for (var i = 0; i < _noms.length; i++) {
        final valeur = _ecriture(i);
        final texte = ecrit(valeur);
        final r = await Ecluse.redact(texte);
        if (r.maskedText.toLowerCase().contains(_noms[i].toLowerCase())) {
          enClair++;
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        final avant = texte.substring(0, texte.indexOf(valeur));
        final apres = texte.substring(texte.indexOf(valeur) + valeur.length);
        expect(r.maskedText, startsWith(avant), reason: 'forme $forme, n° $i');
        expect(r.maskedText, endsWith(apres), reason: 'forme $forme, n° $i');
      }
      expect(enClair, 0);
    });

    test('$forme : 200 témoins sans personne, 10 % au plus masqués', () {
      final pris = _temoins.where((v) => detecteur.detect(ecrit(v)).isNotEmpty);
      expect(_temoins, hasLength(200));
      expect(pris.length, lessThanOrEqualTo(20));
    });
  }

  test('une chose ne devient pas un nom', () {
    for (final texte in [
      '{"name": "Salle de réunion"}',
      'Titulaire : rapport_2026.pdf',
      'Name=Ecluse Pro 3',
      'Destinataire : Potage de courgettes',
      'Titulaire : TVA 20 %',
      '<name>api-gateway-prod</name>',
      'Destinataire : Le service informatique',
    ]) {
      expect(detecteur.detect(texte), isEmpty, reason: texte);
    }
  });

  test(
    'la clé nue « nom » d’une donnée est lue (arbitrage du 25 décembre)',
    () {
      for (final (texte, attendu) in [
        ('{"nom": "Quorvaux"}', 'Quorvaux'),
        ("{'nom': 'quorvaux'}", 'quorvaux'),
        ('{"Nom" : "Le Goff"}', 'Le Goff'),
        ('<nom>Quorvaux</nom>', 'Quorvaux'),
        ('nom=Quorvaux;', 'Quorvaux'),
        ('?nom=Quorvaux&x=1', 'Quorvaux'),
      ]) {
        expect(
          [for (final e in detecteur.detect(texte)) e.value],
          [attendu],
          reason: texte,
        );
      }
      for (final texte in [
        '{"nom": "Aspirine"}',
        '{"nom": "Salle de réunion"}',
        '{"nom": "rapport_2026.pdf"}',
        '{"nom": null}',
        '{"nom": ""}',
        '{"nom": "inconnu"}',
        '{"nom_fichier": "Quorvaux"}',
        '{"prenom_nom_projet": "Alpha"}',
        '<nom>Service de cardiologie</nom>',
        'nom=logiciel de planning;',
      ]) {
        expect(detecteur.detect(texte), isEmpty, reason: texte);
      }
    },
  );

  test('clé nue « nom », témoins à l’aveugle : au plus 15 %', () {
    final masques = [
      for (final t in _temoins)
        if (detecteur.detect('{"nom": "$t"}').isNotEmpty) t,
    ];
    // ignore: avoid_print
    print('clé nue, témoins masqués : ${masques.length} / ${_temoins.length}');
    expect(masques.length, lessThanOrEqualTo(_temoins.length * 15 ~/ 100));
  });

  test('empan : ni clé, ni ponctuation, ni mots suivants', () {
    for (final (texte, attendu) in [
      ('{"name": "Quorvaux"}', 'Quorvaux'),
      ('name=Quorvaux prenom=Tymea', 'Quorvaux'),
      ('lastname=Jean+Quorvaux&x=1', 'Jean+Quorvaux'),
      ('Destinataire : J. Quorvaux.', 'J. Quorvaux'),
      ('Destinataire : Quorvaux 12 rue Haute', 'Quorvaux'),
      ('Titulaire : Quorvaux à contacter', 'Quorvaux'),
      ('Bénéficiaire : quorvaux', 'quorvaux'),
    ]) {
      expect([for (final e in detecteur.detect(texte)) e.value], [attendu],
          reason: texte);
    }
  });
}

/// Valeurs sans personne, écrites par un agent qui n'a lu ni le dépôt ni la
/// règle, mesurées après le gel de celle-ci.
const List<String> _temoins = [
  'Atelier poterie du mercredi',
  'ROUTE DES VIGNES 3',
  'cotisation annuelle 2026',
  'Vélo cargo électrique',
  'salle polyvalente B',
  'Groupe chorale adultes',
  'facture n°F-2026-0417',
  'kit de nettoyage inox',
  'Pain de seigle bio 800 g',
  'remorque bâchée 750 kg',
  'classe de CM2 - sortie nature',
  'dossier pédagogique hiver',
  'Lot de palettes EUR',
  'unité de stérilisation',
  "bons d'achat fidélité",
  'Jardin partagé du quartier',
  'ordinateur portable prêt',
  "Association des parents d'élèves",
  'atelier vitrail débutant',
  'Parking visiteurs niveau -2',
  'sac de ciment 25 kg',
  'Carton de fournitures scolaires',
  'Service de réanimation pédiatrique',
  "ticket d'entrée tarif réduit",
  'Plaquettes de frein avant',
  'bibliothèque municipale annexe',
  'comité des fêtes',
  'Pommes Gala calibre 70/75',
  'Cours de yoga senior',
  'Chèque vacances 2026 (lot)',
  'réunion de bureau trimestrielle',
  'Serveur de sauvegarde nuit',
  'Imprimante du 2e étage',
  'Cabinet de kinésithérapie annexe',
  'Maraude nocturne',
  'BOÎTE À OUTILS',
  "Rapport d'activité 2025",
  'Tondeuse thermique 46 cm',
  'Club de lecture jeunesse',
  'Carrelage grès cérame 60x60',
  'Lot n° 12 – vaisselle',
  'Vide-grenier de printemps',
  'Ateliers numériques seniors',
  'Adhérents section tennis de table',
  'Fiche de poste technicien',
  "Dossier d'admission résidence",
  'Gîte du moulin',
  'Coffret cadeau savon artisanal',
  'Table de chevet chêne massif',
  'Commande fournisseur 4471',
  'Licence logicielle annuelle',
  'Foyer logement étage 1',
  'Sortie spéléologie ados',
  'Compresseur 50 L',
  "Banque alimentaire collecte d'automne",
  "Huile d'olive première pression",
  'Mutuelle santé groupe',
  'Terrain de pétanque',
  'Journal de bord véhicule 3',
  'Séjour linguistique anglais',
  'Stock dormant rayon 4',
  'chantier rénovation toiture',
  'RAPPORT DE MAINTENANCE PRÉVENTIVE',
  'Frigo de réserve 2',
  'Équipe handball seniors F',
  'Kit de premiers secours',
  'Lampes LED GU10 lot de 10',
  'Atelier couture upcycling',
  'Tournée bus scolaire ligne 4',
  'Pharmacie à usage interne',
  'Panier de légumes semaine 42',
  'Fauteuil roulant pliable',
  'Club informatique retraités',
  'Licence eau potable compteur 2',
  'Contrat de maintenance copieur',
  'Verger conservatoire',
  'Sandwich thon crudités',
  'Salon du livre jeunesse',
  'Logiciel de paie module congés',
  'Sirop de sureau maison',
  'Groupe de parole aidants',
  'Bassin de rétention est',
  'Tablier de cuisine enfant',
  'Projet tutoré BTS',
  'Cuve inox 300 L',
  'Visite de chantier semaine 3',
  'Bar à eau événement',
  'Fichier clients export mars',
  "Prestation d'hygiène bloc",
  "Sirène d'alarme incendie",
  'Atelier de réparation vélos',
  'Pieds de table réglables',
  'Formation gestes et postures',
  'Cahier des charges v2',
  'Gymnase du lycée nord',
  'Brocante de la place',
  'Bouteille isotherme 500 ml',
  'Fête de la musique buvette',
  'Cuisine collective réfectoire',
  'Serre tunnel 6 m',
  'Cours de conduite accompagnée',
  'Déchets verts collectes',
  'Rouleaux de papier essuie-tout',
  'Pack eau minérale 6 x 1,5 L',
  'Demande de subvention culture',
  'Coupe-bordure sans fil',
  'Boîte à idées salariés',
  'Restaurant du marché',
  'Atelier théâtre ados',
  'Réseau Wi-Fi invités',
  'Clé USB chiffrée 32 Go',
  'Bureau 2.14',
  'Cellule de crise hivernale',
  'Bon de commande n°88',
  'Formation SST recyclage',
  'Boulangerie artisanale 2',
  'Zone de chargement quai B',
  'Caisse enregistreuse 3',
  'Sécurité incendie registre',
  'Caméra de surveillance parking',
  'LIVRAISON PALETTE 12',
  'Lait entier UHT 1 L',
  'Pinceaux aquarelle set',
  "Chantier d'insertion espaces verts",
  'Dossier FSE 2026',
  'Association de chasse',
  'Ruche pédagogique',
  'Vitrine réfrigérée 1 m',
  'Cours de fabrication de bijoux',
  'Mobilier de jardin acacia',
  'Chariot de ménage',
  'Relevé de compteur gaz',
  "Groupe d'entraide veuvage",
  'Carte de fidélité bronze',
  'Espace coworking mezzanine',
  "Repas de fin d'année",
  'Lot de bouteilles de vin rouge',
  'Scanner de documents A3',
  'Pack formation Excel débutant',
  'Terrasse extérieure sud',
  "Rapport d'incident trimestriel",
  'Tracteur tondeuse',
  'Accueil de jour',
  'Café associatif du mardi',
  'Plateau repas diabétique',
  'Caisse de dons annuelle',
  'Pneus hiver 205/55 R16',
  'Club des supporters',
  'Bâche de protection 4x6',
  'Maquette de bateau',
  'Toile de tente 3 places',
  'Bibliothèque de prêt jouets',
  'Chaise haute bébé',
  'Bon cadeau 50 €',
  "Cahiers d'exercices CE1",
  'Centre aéré juillet',
  'Plan de prévention chantier',
  'Licence sportive 2026-2027',
  'Miel de châtaignier 500 g',
  'Sac de couchage 3 saisons',
  'Projet culturel de territoire',
  'Atelier calligraphie',
  'Dossier de demande CAF',
  'Parc à vélos sécurisé',
  'Plaque signalétique extérieure',
  'Maison des jeunes',
  'Escalier de secours nord',
  "Tuyau d'arrosage 25 m",
  "Rapport d'audit énergétique",
  'Classe de maternelle moyenne section',
  'Vrac céréales bio',
  'Chiffons microfibre',
  'Cuisine pédagogique',
  'Pâtes fraîches maison',
  'Mise à jour du firmware routeur',
  'Parrainage solidaire',
  'Boîte aux lettres équipe',
  'Crèche familiale',
  'Sac à dos randonnée 30 L',
  'Savon de Marseille 300 g',
  'Ticket restauration',
  'Antenne relais test',
  'Cuisine mobile traiteur',
  'Ensemble de bols en grès',
  'Atelier mosaïque',
  'Commande de bouchons liège',
  'Compte de résultat 2025',
  'Recyclerie du village',
  'Rallye photo intergénérationnel',
  "Liste d'attente stage",
  'Lecteur de badges porte',
  'Cintres bois x50',
  'Vaisselle jetable compostable',
  'Foyer de vie',
  'Trousse de secours véhicule',
  'Essai gratuit 30 jours',
  'Coffre-fort ignifugé',
  'Préparation de commandes lot 7',
  'Stage de natation adultes',
  'Mélangeur à béton 160 L',
];
