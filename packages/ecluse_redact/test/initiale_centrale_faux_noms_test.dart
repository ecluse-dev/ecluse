/// P2-1096 (décision 295) : « PRENDRE B. TER BESANÇON », « Menu B. das
/// Kartoffel » ne nomment personne. Quand le seul indice d'un « Prénom I. Nom »
/// est la particule ou la lettre étrangère du second mot, le premier mot ne
/// doit pas être un mot courant. Témoins de la sonde de #1663 ; noms inventés.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Familles de la sonde : au plus 10 % de textes modifiés chacune.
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

/// Faux positif puis pièce suivante : la seconde pièce reste telle quelle.
const propagations = <(String, String)>[
  ('PRENDRE B. TER BESANÇON.', 'RENDEZ-VOUS À BESANÇON.'),
  ('VOIE C. TER DOLE.', 'IL HABITE DOLE.'),
  ('NAVETTE B. TER VESOUL.', 'Courses à Vesoul jeudi.'),
  ('RADIO F. DOS PROFIL.', 'PROFIL LIPIDIQUE NORMAL.'),
  ('MALADIE B. VON WILLEBRAND.', 'DOSAGE WILLEBRAND PRÉVU.'),
  ('CUISINE A. PIÑA COLADA.', 'PIÑA FRAÎCHE SERVIE.'),
  ('PRODUIT X. RÖNTGEN.', 'SALLE RÖNTGEN FERMÉE.'),
  ('SYNDROME A. BIN OCULAIRE.', 'BILAN OCULAIRE FAIT.'),
  ('CLICHÉ B. DOS FACE.', 'PRISE DE FACE.'),
  ('VOL K. AF PARIS.', 'RETOUR DE PARIS.'),
];

/// « Prendre B. ter Besançon » : la sonde de #1663 le voyait masqué sur
/// `main` aussi.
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

/// Prénoms étrangers absents de toute liste, certains proches d'un mot, et
/// noms à particule ou lettre étrangère.
const prenoms = [
  'Radomir', 'Margit', 'Zdenko', 'Thorvald', 'Kwabena', //
  'Oyelaran', 'Priyesh', 'Tendai', 'Yrsa', 'Iluka', //
  'Li', 'Bo', 'Evander', 'Sunniva', 'Arvo', //
  'Teodric', 'Nanami', 'Chidubem', 'Ragnvald', 'Ziemowit',
];
const noms = [
  'Åkesson', 'Wróblicz', 'van Holubek', 'von Hartzen', 'Šimáček', //
  'ter Braveld', 'dos Brelames', 'Lindström', 'bin Kelbar', 'Nuñezal',
];

Future<String> masque(String t, [Dossier? d]) async =>
    (await Ecluse.redact(t, dossier: d)).maskedText;

void main() {
  for (final entree in familles.entries) {
    for (final (casse, rendre) in <(String, String Function(String))>[
      ('capitales', (t) => t),
      ('casse ordinaire', casseOrdinaire),
    ]) {
      test('témoins, ${entree.key}, $casse : 10 % au plus', () async {
        final modifies = <String>[];
        for (final temoin in entree.value.map(rendre)) {
          if (await masque(temoin) != temoin) modifies.add(temoin);
        }
        expect(modifies.length * 10, lessThanOrEqualTo(entree.value.length),
            reason: modifies.join(' | '));
      });
    }
  }

  test('un faux nom ne se propage pas à la pièce suivante', () async {
    final modifies = <String>[];
    for (final (premiere, seconde) in propagations) {
      final d = Dossier();
      await masque(premiere, d);
      if (await masque(seconde, d) != seconde) modifies.add(seconde);
    }
    expect(modifies, isEmpty);
  });

  for (final capitales in [false, true]) {
    test('200 noms étrangers inventés${capitales ? ', en capitales' : ''}',
        () async {
      var enClair = 0;
      for (var i = 0; i < prenoms.length; i++) {
        for (var j = 0; j < noms.length; j++) {
          final initiale = 'GK'[(i + j) % 2];
          var texte = '${prenoms[i]} $initiale. ${noms[j]}, présent ce matin.';
          var dernier = noms[j].split(' ').last;
          if (capitales) {
            texte = texte.toUpperCase();
            dernier = dernier.toUpperCase();
          }
          if ((await masque(texte)).contains(dernier)) enClair++;
        }
      }
      // Mesuré sur `main` b78e5239 avant la règle : la borne est son chiffre.
      expect(enClair, lessThanOrEqualTo(10));
    });
  }
}
