import 'package:ecluse_core/ecluse_core.dart' show EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Code postal seul sur sa ligne, reprise de #669 (P2-375, 5e reprise ;
/// décision 49 du mainteneur, règle permanente de la décision 59).
///
/// Quatre versions successives ont listé ce qui ANNONCE une adresse (17, 15,
/// 45 régressions de la sonde : une liste de libellés n'est jamais complète).
/// Règle finale, sans aucune liste : un code postal seul sur sa ligne reste
/// masqué dans tous les cas où `main` le masquait ; la ligne d'après n'est
/// absorbée dans l'adresse que si elle est une commune CONNUE (grande commune,
/// commune du département du code postal). Un mot courant sous le nombre
/// (« Merci », « Bon ») reste lisible ; le nombre masqué en trop est un faux
/// positif accepté (principe 0).
/// Chaque entrée ci-dessous est un cas des rapports de la sonde ; « ⏎ » y est
/// un saut de ligne, « ⇥ » une tabulation. Textes synthétiques.
String _brut(String s) => s.replaceAll('⏎', '\n').replaceAll('⇥', '\t');

void main() {
  // Régressions 1 à 17 de la sonde : masquées sur `main`, elles doivent le
  // rester. (code postal, commune) attendus absents du texte masqué.
  const regressions = <String, List<String>>{
    'Adresse :⏎⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Adresse :⏎⇥⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Adresse :⏎Mme Durand⏎⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Adresse :⏎12 rue des Lilas⏎⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Inès Schmitt⏎⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Patient : Hugo Roux⏎⏎25120⏎Saint-Hippolyte⏎Tél 06 12 34 56 78': [
      '25120',
      'Saint-Hippolyte'
    ],
    'Domicile :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Adr :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Coordonnées :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Lieu de vie :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Vit à :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Personne de confiance :⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Contact :⏎25500⏎Morteau⏎Mme Léa Petit': ['25500', 'Morteau', 'Petit'],
    'Suivi :⏎12 Grande Rue⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Suivi :⏎3 r. des Lilas⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Suivi :⏎3 Rte de Besançon⏎25290⏎Montfaucon': ['25290', 'Montfaucon'],
    'Réf :⏎90000⏎Belfort': ['90000', 'Belfort'],
  };
  regressions.forEach((texte, absents) {
    test('${texte.replaceAll('\n', '⏎')} : masqué comme sur main', () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      for (final v in absents) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  });

  // Témoins : un nombre de cinq chiffres seul sur sa ligne puis des mots
  // courants n'est pas une adresse (faux positifs 30 à 41 de la sonde, et les
  // 13 témoins de #660). Le nombre reste lisible pour le LLM.
  const temoins = <String>[
    'Cours de l\'action⏎12345⏎Hausse',
    'Place libre⏎12345⏎Oui',
    'Route nationale fermée⏎12345⏎Fin',
    'Square des mots⏎12345⏎Fin',
    'Voie orale⏎12345⏎Stable',
    'Il habite seul⏎Bilan⏎12345⏎Stable',
    'Voie 2 fermée⏎Trafic⏎12345⏎Fin',
    'Mme Durand appelle⏎Résultat du test⏎12345⏎Bon',
    'Cours de l\'action : 3 hausses⏎Bilan du jour⏎12345⏎Bon',
    'Passage en revue⏎12345⏎Total',
    'Cours du jour⏎12345⏎Bon',
    'Cité dans le rapport⏎12345⏎Bon',
    'Chez le patient : agitation⏎12345⏎Fin',
    'Expédié hier⏎12345⏎Reçu',
  ];
  for (final texte in temoins) {
    test('${texte.replaceAll('\n', '⏎')} : pas une adresse', () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      expect(r.entities.where((e) => e.type == EntityType.adresse), isEmpty,
          reason: r.maskedText);
      expect(r.maskedText, contains(RegExp(r'\d{5}')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }

  // Les 13 témoins de #660 : `main` masquait le nombre ET le mot d'après
  // (« Merci », « Bon » pris pour une commune). Désormais le mot reste
  // lisible ; le nombre reste masqué (faux positif accepté, comme sur `main`).
  const temoinsMot = <String, String>{
    'Total :⏎54321⏎Remarques': 'Remarques',
    'Montant :⏎25000⏎Hors Taxes': 'Hors Taxes',
    'Score :⏎12345⏎Bon': 'Bon',
    'Note :⏎12345⏎Voir Annexe': 'Voir Annexe',
    'Dossier :⏎12345⏎Lundi': 'Lundi',
    'Question 2 :⏎10000⏎Oui': 'Oui',
    'Compteur :⏎12345⏎Ok': 'Ok',
    'Réunion :⏎10000⏎Merci': 'Merci',
    'Budget 2025 :⏎30000⏎Accepté': 'Accepté',
    'Résultat :⏎12345⏎Patient Stable': 'Patient Stable',
    'Code :⏎54321⏎Valide': 'Valide',
    'Lot 7 :⏎74885⏎Premier Trimestre⏎Merci de confirmer.': 'Premier Trimestre',
    'Lot 7 :⏎87230⏎Accepté': 'Accepté',
    'Adresse :⏎25290⏎Merci': 'Merci',
    'Domicile :⏎25290⏎Signature⏎M. Hugo Roux': 'Signature',
    '12 rue des Lilas⏎25290⏎Oui': 'Oui',
  };
  temoinsMot.forEach((texte, mot) {
    test('${texte.replaceAll('\n', '⏎')} : mot courant lisible', () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, contains(mot), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  });

  // Une commune connue suivie ou précédée d'un mot ou d'un nom sur la MÊME
  // ligne reste masquée avec lui, comme sur `main` (corpus de voisins,
  // décision 59 : « Montfaucon Mme Durand » laissait la commune en clair
  // quand seule la ligne exactement égale à une commune était absorbée).
  const communeEtVoisin = <String, List<String>>{
    'Adresse :⏎25290⏎Montfaucon Mme Durand⏎IBAN FR7630006000011234567890189': [
      '25290',
      'Montfaucon'
    ],
    'Adresse :⏎25290⏎Montfaucon Merci': ['25290', 'Montfaucon'],
    'Adresse :⏎25290⏎Bon Montfaucon': ['25290', 'Montfaucon'],
    'Domicile :⏎25500⏎Hugo Roux Morteau': ['25500', 'Morteau'],
  };
  communeEtVoisin.forEach((texte, absents) {
    test('${texte.replaceAll('\n', '⏎')} : commune et voisin masqués',
        () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      for (final v in absents) {
        expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  });

  // Une commune qui contient un mot courant reste masquée : seule une ligne
  // faite UNIQUEMENT de mots courants est écartée.
  const communesAvecMotCourant = [
    'Adresse :⏎25000⏎Bon Secours',
    'Domicile :⏎25000⏎Fins',
    'Contact :⏎25000⏎Total Montfaucon',
    '75001⏎Paris',
    'Adresse :⏎75001⏎Paris',
  ];
  for (final texte in communesAvecMotCourant) {
    test('${texte.replaceAll('\n', '⏎')} : adresse masquée', () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains(RegExp(r'\d{5}'))),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }

  // 3e et 4e passages de la sonde : ligne de mots courants sous le code
  // postal, libellé ou voie de toute forme avant. Le libellé n'est pas dans la
  // liste fermée : le code postal reste masqué comme sur `main` (le mot qui
  // suit peut rester en clair).
  const annonces = <String>[
    '12 rue des Lilas⏎25290⏎Oui',
    'M. Hugo Roux\r⏎12 rue des Lilas\r⏎25290\r⏎BONJOUR',
    'Mme Inès Schmitt⏎12 rue des Lilas⏎25290⏎Bonjour',
    'Mme Inès Schmitt⏎12\u00A0rue des Lilas⏎25290\u00A0⏎Merci',
    'Adresse :⏎12 rue des Lilas⏎25290⏎Suite',
    'Adresse : 12 rue des Lilas⏎25290⏎Cordialement⏎Mme Léa Petit',
    'Destinataire :⏎Mme Léa Petit⏎3 avenue de la Gare⏎25500⏎Urgent',
    'Domicile :⏎25290⏎Signature⏎M. Hugo Roux',
    'Patient : Hugo Roux⏎Adresse :⏎25290⏎Suivi',
    'Adresse :⏎25290⏎Lundi⏎Mme Durand',
    'Domicile :⇥⏎25290⏎Néant',
    'Adresse :⏎25290⏎Merci',
    'Adresse :⏎25290⏎Voir Annexe',
    'Adresse :⏎25290⏎Moyen Bon',
    'Adresse :⏎25290⏎Tous\u2019Libre',
    'Mme Durand⏎⏎25290⏎Merci',
    'Domicile :⏎⏎25290⏎Merci',
    'Suivi :⏎3 r. des Lilas⏎25290⏎Merci',
    // 4e passage : annonce hors liste, hors fenêtre ou non reconnue.
    'Adresse :⏎⏎⏎25290⏎Merci',
    'Mme Durand⏎Bât B⏎⏎25290⏎Merci',
    'Hospitalisé à la Clinique Les Acacias :⏎25290⏎Merci',
    '12 bis⏎25290⏎Merci',
    'Patient : Hugo Roux, 54 ans⏎25290⏎Suivi',
    'Mme Durand⏎⏎⏎25290⏎Merci',
    '12 ZA des Prés⏎25290⏎Merci',
    '12 Clos des Vignes⏎25290⏎Merci',
    '12 Montée du Moulin⏎25290⏎Merci',
    '4 Rés. Les Pins⏎25290⏎Merci',
    'Lieu dit 3 Les Prés⏎25290⏎Merci',
    '2 Rond-Point de l\'Europe⏎25290⏎Merci',
    '5 Esplanade du Lac⏎25290⏎Merci',
    '7 Mail des Tilleuls⏎25290⏎Merci',
    '9 Villa des Roses⏎25290⏎Merci',
    '3 Domaine du Parc⏎25290⏎Merci',
    '8 Traverse des Écoles⏎25290⏎Merci',
    '1 Quartier Saint-Pierre⏎25290⏎Merci',
    '2 Parvis de l\'Église⏎25290⏎Merci',
    '4 Côte du Lac⏎25290⏎Merci',
    '4 Cour des Miracles⏎25290⏎Merci',
    'Demeurant :⏎25290⏎Merci',
    'Habitant à :⏎25290⏎Merci',
    'Résidant :⏎25290⏎Merci',
    'Code postal :⏎25290⏎Merci',
    'CP :⏎25290⏎Merci',
    'Ville :⏎25290⏎Merci',
    'Expéditeur :⏎25290⏎Merci',
    'Livraison :⏎25290⏎Merci',
    'Facturation :⏎25290⏎Merci',
    'À l\'attention de :⏎25290⏎Merci',
    'Contact :⏎25290⏎Merci',
    'Personne de confiance :⏎25290⏎Merci',
    'Envoyer à :⏎25290⏎Merci',
    'Domiciliés :⏎25290⏎Merci',
    'Adresse mail :⏎25290⏎Merci',
    'Commune :⏎25290⏎Merci',
    'Lieu de résidence :⏎25290⏎Merci',
    'Hugo Roux :⏎25290⏎Merci',
    'DURAND Inès :⏎25290⏎Merci',
    'Durand, Inès :⏎25290⏎Merci',
    'DR WEBER⏎⏎25290⏎Merci',
    'Monsieur et Madame Roux⏎⏎25290⏎Merci',
    'Famille Roux⏎⏎25290⏎Merci',
    'Patient : Hugo Roux, 12 ans⏎25290⏎Merci',
    // Libellés « non postaux » qui ne sont pas seuls sur leur ligne, ou sans
    // « : » seul sur la ligne : pas dans l'exception.
    'Mme Durand, Score :⏎25290⏎Merci',
    'Adresse du lot :⏎25290⏎Merci',
  ];
  for (final texte in annonces) {
    test('${texte.replaceAll('\n', '⏎')} : code postal masqué', () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains(RegExp(r'\d{5}'))),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }

  // Témoins hors de la liste fermée : faux positifs ACCEPTÉS (comportement de
  // `main`, décision 42) ; ce test fixe la limite pour qu'elle ne bouge pas en
  // silence. Le nombre est masqué, rien ne fuit.
  const fauxPositifsAcceptes = <String>[
    'Courrier :⏎12345⏎Bon',
    'Adresse IP :⏎12345⏎Valide',
    'Destinataire :⏎12345⏎Inconnu',
    'Chez nous :⏎12345⏎Total',
    // Sans libellé de la liste : main les masquait déjà.
    'Envoyé le 3 mars⏎12345⏎Reçu',
    '12345⏎Bon',
    '⏎12000⏎Livraison Rapide',
    '⏎99999⏎Fin',
  ];
  for (final texte in fauxPositifsAcceptes) {
    test('${texte.replaceAll('\n', '⏎')} : faux positif accepté (main)',
        () async {
      final entree = _brut(texte);
      final r = await Ecluse.redact(entree);
      expect(r.maskedText, isNot(contains('12345')), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), entree);
    });
  }
}
