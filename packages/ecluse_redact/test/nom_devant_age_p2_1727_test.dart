import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1727 : patronyme seul devant un âge ou une chambre. Noms inventés.
void main() {
  Future<String> masque(String texte, [Dossier? dossier]) async =>
      (await Ecluse.redact(texte, dossier: dossier)).maskedText;

  const formes = [
    '# (82 ans) : à revoir.',
    '#, 82 ans, à revoir.',
    '# (ch. 12) à revoir.',
    '# 82a à revoir.',
  ];

  test('le patronyme devant un âge ou une chambre est masqué', () async {
    for (final nom in ['Zelgof', 'Quorvaux', 'ZELGOF', 'Brim-Tavaudel']) {
      for (final forme in formes) {
        for (final avant in ['', 'Vu ce matin. ', '- ']) {
          final texte = '$avant${forme.replaceFirst('#', nom)}';
          final sortie = await masque(texte);
          expect(sortie, isNot(contains(nom)), reason: texte);
          expect(sortie.replaceAll(RegExp(r'\[NOM_\d+\]'), nom), texte);
        }
      }
    }
  });

  test('ce qui n’est pas une personne reste lisible', () async {
    for (final texte in [
      'Besançon, 82 ans de jumelage.',
      'Scanner (ch. 12) en panne.',
      'Quorvaux, 82 ans d’histoire.',
      'Vu la Zelgof (ch. 12).',
      'Zelgof 12a rue des Lilas.',
      'Livraison au Zelgof, 3 jours.',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  // Témoins écrits avant la règle, six familles de 34 mots. La liste fermée a
  // été complétée d’après leurs échecs : ce test garde l’acquis, il ne mesure
  // pas le coût sur des mots neufs (voir la PR).
  const familles = {
    'usage':
        'Scanner Radio Bilan Retour Sortie Entrée Chute Pansement Dialyse Fauteuil Régime Protocole Transfert Visite Toilette Repas Traitement Perfusion Sonde Matelas Garantie Contrat Bâtiment Ascenseur Chaudière Véhicule Dossier Courrier Facture Devis Inventaire Plomberie Volet Sonnette',
    'communes':
        'Besançon Dole Vesoul Pontarlier Belfort Montbéliard Lyon Dijon Paris Ornans Morez Arbois Champagnole Gray Luxeuil Héricourt Lure Baume Morteau Audincourt Valentigney Poligny Salins Tavaux Mouchard Quingey Rougemont Saône Devecey Marnay Amagney Fraisans Orchamps Rochefort',
    'sigles':
        'IRM EHPAD USLD SSIAD HDJ CMP MAS FAM ESAT IME ITEP SESSAD SAVS SAMSAH CHRS CADA FJT MECS CCAS CPAM MDPH ARS CHU CHI UHR PASA SSR HAD SAMU SMUR EEG ECG BMR RGPD',
    'etablissements':
        'Clinique Hôpital Résidence Foyer Pavillon Institut Centre Maison Internat Annexe Accueil Dortoir Studio Lingerie Réfectoire Pharmacie Infirmerie Secrétariat Direction Cuisine Buanderie Chapelle Cafétéria Gymnase Bibliothèque Atelier Garderie Crèche École Collège Lycée Mairie Préfecture Tribunal',
    'jours_mois':
        'Lundi Mardi Mercredi Jeudi Vendredi Samedi Dimanche Janvier Février Mars Avril Mai Juin Juillet Août Septembre Octobre Novembre Décembre Noël Pâques Toussaint Ascension Pentecôte Carnaval Weekend Matin Soir Midi Nuit Printemps Automne Hiver Été',
    'etiquettes':
        'Nom Prénom Âge Chambre Lit Étage Service Unité Date Observation Mobilité Statut Remarque Total Commentaire Transmission Secteur Aile Numéro Motif Sexe Taille Poids Allergie Référent Contact Adresse Téléphone Courriel Identifiant Matricule Poste Grade Ancienneté',
  };

  for (final MapEntry(key: famille, value: mots) in familles.entries) {
    test('témoins « $famille » : au plus 10 % masqués', () async {
      final masques = <String>[];
      var total = 0;
      for (final mot in mots.split(' ')) {
        for (final forme in formes) {
          total++;
          final texte = forme.replaceFirst('#', mot);
          if (await masque(texte) != texte) masques.add(texte);
        }
      }
      expect(masques.length, lessThanOrEqualTo(total ~/ 10),
          reason: masques.join(' | '));
    });
  }

  test('un mot masqué devant un âge n’est ni repris ni appris', () async {
    final dossier = Dossier();
    addTearDown(dossier.fermer);
    final un = await masque('Zelgof (ch. 12).\n\nZelgof dort.', dossier);
    expect(un, endsWith('Zelgof dort.'));
    expect(await masque('Zelgof dort.', dossier), 'Zelgof dort.');
  });
}
