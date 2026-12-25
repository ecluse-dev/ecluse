/// P2-1108 (décision 299) : « PRENDRE B. TER BESANÇON » garde son premier mot,
/// « Bilan J. von Hartzen » garde l'initiale et le patronyme masqués. Cas de la
/// sonde de #1681 et témoins de P2-1096 ; noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Cas en régression de la sonde de #1681 : chaque ligne est une pièce, ou les
/// pièces d'un même dossier.
const sonde = <List<String>>[
  ['Bilan J. von Hartzen faite ce matin.'],
  ['Toilette K. ter Braveld, chambre 12.'],
  ['Résident J. van Holubek ce matin.'],
  ['Infirmière J. Åkesson, 25000 Besançon.'],
  ['Appelle J. van Holubek ce matin.'],
  ['Nom : Bilan J. van Holubek.'],
  ['Vu par Bilan J. van Holubek.'],
  ['VU RADIO J. VAN HOLUBEK.'],
  ['DR RADIO J. VAN HOLUBEK.'],
  ['Paul Kelbrun\nBilan J. van Holubek'],
  ['Transmission K. von Hartzen.', 'Hartzen refuse le repas.'],
  [
    'Bilan J. van Holubek à prévoir.',
    'La fille de holubek passe. Holubek dort.'
  ],
  ['Mme Jeanne van Holubek est arrivée.', 'Bilan J. van Holubek à prévoir.'],
  ['Transmission J. van Holubek faite ce matin.'],
  ['TRANSMISSION J. VAN HOLUBEK À PRÉVOIR.'],
  ['Transmission K. van Holubek, chambre 12.'],
  ['Suivi du jour.\nTransmission J. van Holubek\nRAS.'],
  ['Transmission J. van Holubek faite.', 'Holubek a bien dormi.'],
  ['BILAN J. VON HARTZEN À PRÉVOIR.'],
  ['Bilan K. von Hartzen, chambre 12.'],
  ['Suivi du jour.\nBilan J. von Hartzen\nRAS.'],
  ['Bilan J. von Hartzen faite.', 'Hartzen a bien dormi.'],
  ['Toilette J. ter Braveld faite ce matin.'],
  ['TOILETTE J. TER BRAVELD À PRÉVOIR.'],
  ['Suivi du jour.\nToilette J. ter Braveld\nRAS.'],
  ['Toilette J. ter Braveld faite.', 'Braveld a bien dormi.'],
  ['Pansement J. Åkesson faite ce matin.'],
  ['PANSEMENT J. ÅKESSON À PRÉVOIR.'],
  ['Pansement K. Åkesson, chambre 12.'],
  ['Suivi du jour.\nPansement J. Åkesson\nRAS.'],
  ['Pansement J. Åkesson faite.', 'Åkesson a bien dormi.'],
  ['Radio J. dos Brelames faite ce matin.'],
  ['RADIO J. DOS BRELAMES À PRÉVOIR.'],
  ['Radio K. dos Brelames, chambre 12.'],
  ['Suivi du jour.\nRadio J. dos Brelames\nRAS.'],
  ['Radio J. dos Brelames faite.', 'Brelames a bien dormi.'],
  ['Ordonnance J. van Holubek faite ce matin.'],
  ['ORDONNANCE J. VAN HOLUBEK À PRÉVOIR.'],
  ['Ordonnance K. van Holubek, chambre 12.'],
  ['Suivi du jour.\nOrdonnance J. van Holubek\nRAS.'],
  ['Ordonnance J. van Holubek faite.', 'Holubek a bien dormi.'],
  ['Courrier J. bin Kelbar faite ce matin.'],
  ['COURRIER J. BIN KELBAR À PRÉVOIR.'],
  ['Courrier K. bin Kelbar, chambre 12.'],
  ['Suivi du jour.\nCourrier J. bin Kelbar\nRAS.'],
  ['Courrier J. bin Kelbar faite.', 'Kelbar a bien dormi.'],
  ['Facture J. von Hartzen faite ce matin.'],
  ['FACTURE J. VON HARTZEN À PRÉVOIR.'],
  ['Facture K. von Hartzen, chambre 12.'],
  ['Suivi du jour.\nFacture J. von Hartzen\nRAS.'],
  ['Facture J. von Hartzen faite.', 'Hartzen a bien dormi.'],
  ['Traitement J. Lindström faite ce matin.'],
  ['TRAITEMENT J. LINDSTRÖM À PRÉVOIR.'],
  ['Traitement K. Lindström, chambre 12.'],
  ['Suivi du jour.\nTraitement J. Lindström\nRAS.'],
  ['Traitement J. Lindström faite.', 'Lindström a bien dormi.'],
  ['Visite J. Wróblicz faite ce matin.'],
  ['VISITE J. WRÓBLICZ À PRÉVOIR.'],
  ['Visite K. Wróblicz, chambre 12.'],
  ['Suivi du jour.\nVisite J. Wróblicz\nRAS.'],
  ['Visite J. Wróblicz faite.', 'Wróblicz a bien dormi.'],
  ['Repas J. Šimáček faite ce matin.'],
  ['REPAS J. ŠIMÁČEK À PRÉVOIR.'],
  ['Repas K. Šimáček, chambre 12.'],
  ['Suivi du jour.\nRepas J. Šimáček\nRAS.'],
  ['Repas J. Šimáček faite.', 'Šimáček a bien dormi.'],
  ['APPELLE K. VON HARTZEN CE MATIN.'],
  ['Appelle J. Åkesson, 25000 Besançon.'],
  ['Merci J. van Holubek ce matin.'],
  ['MERCI K. VON HARTZEN CE MATIN.'],
  ['Merci J. Åkesson, 25000 Besançon.'],
  ['Prévient J. van Holubek ce matin.'],
  ['PRÉVIENT K. VON HARTZEN CE MATIN.'],
  ['Prévient J. Åkesson, 25000 Besançon.'],
  ['Accompagne J. van Holubek ce matin.'],
  ['ACCOMPAGNE K. VON HARTZEN CE MATIN.'],
  ['Accompagne J. Åkesson, 25000 Besançon.'],
  ['Voir J. van Holubek ce matin.'],
  ['VOIR K. VON HARTZEN CE MATIN.'],
  ['Voir J. Åkesson, 25000 Besançon.'],
  ['CONTACTER K. VON HARTZEN CE MATIN.'],
  ['Joindre J. van Holubek ce matin.'],
  ['JOINDRE K. VON HARTZEN CE MATIN.'],
  ['Joindre J. Åkesson, 25000 Besançon.'],
  ['Infirmière J. van Holubek ce matin.'],
  ['INFIRMIÈRE K. VON HARTZEN CE MATIN.'],
  ['Aide-soignant J. van Holubek ce matin.'],
  ['AIDE-SOIGNANT K. VON HARTZEN CE MATIN.'],
  ['Aide-soignant J. Åkesson, 25000 Besançon.'],
  ['RÉSIDENT K. VON HARTZEN CE MATIN.'],
  ['Résident J. Åkesson, 25000 Besançon.'],
  ['Résidente J. van Holubek ce matin.'],
  ['RÉSIDENTE K. VON HARTZEN CE MATIN.'],
  ['Résidente J. Åkesson, 25000 Besançon.'],
  ['Fils J. van Holubek ce matin.'],
  ['FILS K. VON HARTZEN CE MATIN.'],
  ['Fils J. Åkesson, 25000 Besançon.'],
  ['Fille J. van Holubek ce matin.'],
  ['FILLE K. VON HARTZEN CE MATIN.'],
  ['Fille J. Åkesson, 25000 Besançon.'],
  ['Frère J. van Holubek ce matin.'],
  ['FRÈRE K. VON HARTZEN CE MATIN.'],
  ['Frère J. Åkesson, 25000 Besançon.'],
  ['Tuteur J. van Holubek ce matin.'],
  ['TUTEUR K. VON HARTZEN CE MATIN.'],
  ['Tuteur J. Åkesson, 25000 Besançon.'],
  ['Référent J. van Holubek ce matin.'],
  ['RÉFÉRENT K. VON HARTZEN CE MATIN.'],
  ['Éducateur J. van Holubek ce matin.'],
  ['ÉDUCATEUR K. VON HARTZEN CE MATIN.'],
  ['Éducateur J. Åkesson, 25000 Besançon.'],
  ['Famille J. van Holubek ce matin.'],
  ['FAMILLE K. VON HARTZEN CE MATIN.'],
  ['Famille J. Åkesson, 25000 Besançon.'],
  ['Enfant J. van Holubek ce matin.'],
  ['ENFANT K. VON HARTZEN CE MATIN.'],
  ['Enfant J. Åkesson, 25000 Besançon.'],
  ['Interne J. van Holubek ce matin.'],
  ['INTERNE K. VON HARTZEN CE MATIN.'],
  ['Interne J. Åkesson, 25000 Besançon.'],
  ['Cadre J. van Holubek ce matin.'],
  ['CADRE K. VON HARTZEN CE MATIN.'],
  ['Cadre J. Åkesson, 25000 Besançon.'],
  ['Nièce J. van Holubek ce matin.'],
  ['NIÈCE K. VON HARTZEN CE MATIN.'],
  ['Nièce J. Åkesson, 25000 Besançon.'],
  ['Époux J. van Holubek ce matin.'],
  ['ÉPOUX K. VON HARTZEN CE MATIN.'],
  ['Époux J. Åkesson, 25000 Besançon.'],
  ['Bonjour J. van Holubek ce matin.'],
  ['BONJOUR K. VON HARTZEN CE MATIN.'],
  ['Bonjour J. Åkesson, 25000 Besançon.'],
  ['Cordialement J. van Holubek ce matin.'],
  ['CORDIALEMENT K. VON HARTZEN CE MATIN.'],
  ['Cordialement J. Åkesson, 25000 Besançon.'],
  ['Urgent J. van Holubek ce matin.'],
  ['URGENT K. VON HARTZEN CE MATIN.'],
  ['Urgent J. Åkesson, 25000 Besançon.'],
  ['Lundi J. van Holubek ce matin.'],
  ['LUNDI K. VON HARTZEN CE MATIN.'],
  ['Lundi J. Åkesson, 25000 Besançon.'],
  ['Mardi J. van Holubek ce matin.'],
  ['MARDI K. VON HARTZEN CE MATIN.'],
  ['Mardi J. Åkesson, 25000 Besançon.'],
  ['Demain J. van Holubek ce matin.'],
  ['DEMAIN K. VON HARTZEN CE MATIN.'],
  ['Demain J. Åkesson, 25000 Besançon.'],
  ['Hier J. van Holubek ce matin.'],
  ['HIER K. VON HARTZEN CE MATIN.'],
  ['Hier J. Åkesson, 25000 Besançon.'],
  ['Stagiaire J. van Holubek ce matin.'],
  ['STAGIAIRE K. VON HARTZEN CE MATIN.'],
  ['Stagiaire J. Åkesson, 25000 Besançon.'],
  ['Directeur J. van Holubek ce matin.'],
  ['DIRECTEUR K. VON HARTZEN CE MATIN.'],
  ['Directeur J. Åkesson, 25000 Besançon.'],
  ['Secrétaire J. van Holubek ce matin.'],
  ['SECRÉTAIRE K. VON HARTZEN CE MATIN.'],
  ['Secrétaire J. Åkesson, 25000 Besançon.'],
  ['Curatrice J. van Holubek ce matin.'],
  ['CURATRICE K. VON HARTZEN CE MATIN.'],
  ['Curatrice J. Åkesson, 25000 Besançon.'],
  ['Signataire : Bilan J. van Holubek.'],
  ['Mère de Bilan J. van Holubek.'],
  ['Contact : Bilan J. van Holubek.'],
  ['Référent : Bilan J. van Holubek.'],
  ['Suivi par Bilan J. van Holubek.'],
  ['À l\'attention de Bilan J. van Holubek.'],
  ['AVEC RADIO J. VAN HOLUBEK.'],
  ['CHEZ RADIO J. VAN HOLUBEK.'],
  ['APPELER RADIO J. VAN HOLUBEK.'],
  ['Bilan\u00A0J.\u00A0van Holubek attendu.'],
  ['Bilan  J.  van Holubek attendu.'],
  ['Bilan\u202FJ.\u202Fvan Holubek attendu.'],
  ['Bilan J. van Holubek né le 12/03/1951.'],
  ['Bilan J. van Holubek, 06 39 98 12 34.'],
  ['Bilan J. van Holubek\nDr Paul Kelbrun'],
  ['Bilan J. van Holubek (EHPAD Les Tilleuls)'],
  ['Bilan J. van Holubek-Quorvaux ce jour.'],
];

/// Témoins de P2-1096 : le premier mot reste lisible.
const familles = <String, List<String>>{
  'mots d\'usage, lettre ou particule': [
    'MENU B. DAS KARTOFFEL', 'RADIO F. DOS PROFIL', 'CLICHÉ B. DOS FACE', //
    'CLICHÉ C. DOS PROFIL GAUCHE', 'SIGNALER TOUTE DOULEUR E. VON WILLEBRAND',
    'MALADIE B. VON WILLEBRAND', 'FACTEUR W. VON WILLEBRAND', //
    'BILAN H. VON WILLEBRAND', 'SYNDROME A. BIN OCULAIRE', //
    'CURE B. TER RECONDUITE', 'ALINÉA B. TER SUIVANT', //
    'PARAGRAPHE C. TER ABROGÉ',
  ],
  'trajets et sigles': [
    'PRENDRE B. TER BESANÇON', 'TRAIN A. TER BELFORT', 'VOIE C. TER DOLE', //
    'NAVETTE B. TER VESOUL', 'VOL K. AF PARIS', 'CAR B. TER RETARDÉ', //
    'ARRÊT D. TER GARE', 'TICKET A. TER ALLER', 'PIÈCE B. AF JOINTE', //
    'ECG P. AF CONFIRMÉE', 'SOIR B. TER SUPPRIMÉ',
  ],
  'mots étrangers ou accentués': [
    'MENU J. JALAPEÑOS MAISON', 'CUISINE A. PIÑA COLADA', //
    'PLAT C. KÖFTE MAISON', 'PRODUIT X. RÖNTGEN', 'JEU D. MÖLKKY', //
    'TEST B. SCHÖBER',
  ],
  'étiquettes de formulaire': [
    'EXAMEN : RADIO F. DOS PROFIL', //
    'ANTÉCÉDENT : MALADIE B. VON WILLEBRAND', //
    'TRAJET : PRENDRE A. TER DOLE',
  ],
};

/// « Prendre B. ter Besançon ».
String casseOrdinaire(String t) {
  final bas = t.toLowerCase();
  var sortie = bas[0].toUpperCase() + bas.substring(1);
  sortie = sortie.replaceAllMapped(
      RegExp(r'(?<![\p{L}])(\p{Ll})\.', unicode: true),
      (m) => '${m[1]!.toUpperCase()}.');
  return sortie.replaceAllMapped(
      RegExp(r'(besançon|belfort|dole|vesoul|paris|willebrand)'),
      (m) => '${m[1]![0].toUpperCase()}${m[1]!.substring(1)}');
}

final _initialeEtNom = RegExp(
    r'(?<![\p{L}])(\p{Lu})\.[ \t\u00A0\u202F]*'
    r'((?:(?:van|von|der|ter|dos|bin|da|VAN|VON|DER|TER|DOS|BIN|DA)'
    r'[ \t\u00A0\u202F]+)*)(\p{Lu}[\p{L}\p{M}]+)',
    unicode: true);

Future<List<String>> masquer(List<String> pieces) async {
  final dossier = pieces.length > 1 ? Dossier() : null;
  return [
    for (final p in pieces)
      (await Ecluse.redact(p, dossier: dossier)).maskedText,
  ];
}

void main() {
  test('sonde de #1681 : initiale et patronyme restent masqués', () async {
    final fuites = <String>[];
    for (final pieces in sonde) {
      final lu = _initialeEtNom.firstMatch(pieces.join('\n'))!;
      final initiale = '${lu[1]}.';
      final nom = lu[3]!.toLowerCase();
      for (final sortie in await masquer(pieces)) {
        if (sortie.contains(initiale) || sortie.toLowerCase().contains(nom)) {
          fuites.add(sortie);
        }
      }
    }
    expect(fuites, isEmpty, reason: fuites.join(' | '));
  });

  test('le patronyme reste repris dans le même texte et le dossier', () async {
    for (final mot in ['Bilan', 'Transmission', 'Pansement', 'Signaler']) {
      for (final nom in ['von Hartzen', 'van Holubek', 'Åkesson']) {
        final dernier = nom.split(' ').last;
        final meme =
            await masquer(['$mot J. $nom ce matin. $dernier rappelle.']);
        expect(meme.single, isNot(contains(dernier)), reason: meme.single);
        expect(meme.single, startsWith('$mot '));
        final dossier =
            await masquer(['$mot J. $nom ce matin.', '$dernier a bien dormi.']);
        expect(dossier.last, isNot(contains(dernier)), reason: dossier.last);
        expect(dossier.first, startsWith('$mot '));
      }
    }
  });

  for (final entree in familles.entries) {
    for (final (casse, rendre) in <(String, String Function(String))>[
      ('capitales', (t) => t),
      ('casse ordinaire', casseOrdinaire),
    ]) {
      test('témoins, ${entree.key}, $casse : premier mot lisible', () async {
        for (final temoin in entree.value.map(rendre)) {
          final avant = temoin.split(RegExp(r' \p{L}\.', unicode: true)).first;
          final sortie = (await masquer([temoin])).single;
          expect(sortie, startsWith(avant), reason: temoin);
        }
      });
    }
  }

  test('une commune derrière « ter » n\'est pas apprise', () async {
    for (final (train, suite) in [
      ('PRENDRE B. TER BESANÇON.', 'Courses à la mairie de Besançon.'),
      ('Prendre B. ter Besançon.', 'Besançon reste agréable.'),
      ('NAVETTE B. TER VESOUL.', 'Vesoul reste agréable.'),
      ('VOIE C. TER DOLE.', 'Dole reste agréable.'),
    ]) {
      final d = Dossier();
      await Ecluse.redact(train, dossier: d);
      final avec = (await Ecluse.redact(suite, dossier: d)).maskedText;
      final sans = (await Ecluse.redact(suite)).maskedText;
      expect(avec, sans, reason: train);
    }
  });

  test('un patronyme répandu devant l\'initiale reste masqué', () async {
    for (final nom in ['Lemaitre', 'Flament', 'Delaitre', 'Serre', 'Petit']) {
      final sortie = (await masquer(['$nom J. von Hartzen ce matin.'])).single;
      expect(sortie, isNot(contains(nom)), reason: sortie);
    }
  });

  test('un prénom connu, ou inconnu en -er, reste masqué avec le nom',
      () async {
    for (final prenom in ['Margit', 'Evander', 'Jeanne', 'Radomir']) {
      final sortie =
          (await masquer(['Vu $prenom G. von Hartzen lundi.'])).single;
      expect(sortie, isNot(contains(prenom)), reason: sortie);
      expect(sortie, isNot(contains('Hartzen')), reason: sortie);
    }
  });

  test('les autres mentions du patronyme restent masquées (sonde de #1691)',
      () async {
    for (final (texte, nom) in [
      ('Bilan J. von Hartzen-Quorvaux fait. Voir Hartzen-Quorvaux.', 'Hartzen'),
      ('Bilan J. von O’Hartzen fait. O’Hartzen, chambre 12.', 'Hartzen'),
      ("Radio J. von O'Hartzen prévue. O'Hartzen est à jeun.", 'Hartzen'),
      ('Bilan J. Åkesson-Quorvaux fait. Åkesson-Quorvaux dort.', 'Quorvaux'),
      ('Toilette J. ter Morre faite. La fille de Morre appelle.', 'Morre'),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: texte);
    }
  });
}
