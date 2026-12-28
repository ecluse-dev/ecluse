/// P2-1632 : noms à particule écrits en trois casses, sur trois chemins.
/// 100 % synthétique, écrit avant toute mesure. Ne corrige rien.
///
/// ```bash
/// dart run bench/mesure_particules_minuscules.dart [--formes]
/// ```
///
/// Chemins : `redact` (`Ecluse.redact`, sans dossier) ; `dossier` (la personne
/// a été présentée par « Mme Jeanne X » dans une première pièce) ; `liste X`
/// et `liste Jeanne X` (`Dossier(patronymesConnus: …)`, sans présentation).
/// Aucune graine : le produit particule × nom × tournure est énuméré en entier.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';

/// Vingt noms : dix noms communs, dix inventés.
const noms = [
  'tour', 'roche', 'fontaine', 'pont', 'bois', 'clos', 'mas', 'pré', //
  'jardin', 'moulin', 'goff', 'hove', 'quorvaux', 'brelivet', 'zorbec',
  'vandel', 'kermadec', 'talvern', 'orsel', 'mirbec',
];

/// Particule : (casse de titre usuelle, minuscules).
const particules = {
  'de': 'de',
  'du': 'du',
  'de la': 'de la',
  'des': 'des',
  'le': 'Le',
  'la': 'La',
  'van': 'Van',
  'von': 'Von',
  'ben': 'Ben',
  'el': 'El',
};

const tournures = [
  '{X} a mal dormi.',
  'Visite de {X} à 14 h.',
  'Appeler {X} demain.',
  'La fille de {X} est venue.',
  'Transmission : {X} refuse le repas.',
  'Vu {X} ce matin.',
  '{X} : tension à surveiller.',
  'Chambre 12, {X}, chute cette nuit.',
  'Le traitement de {X} est modifié.',
  'Rappel pour {X} avant jeudi.',
];

/// 200 phrases sans personne : vingt par nom commun.
const temoins = <String, List<String>>{
  'tour': [
    'La tour de contrôle est fermée.',
    'Le tour de garde commence à vingt heures.',
    'Il fait le tour du service.',
    'C’est à son tour de passer.',
    'Un tour de rein l’a immobilisé.',
    'La tour B reste accessible.',
    'Elle a fait un tour dehors.',
    'Chacun parle à tour de rôle.',
    'Le tour du lit est protégé.',
    'La promenade fait le tour de la tour.',
    'Nous ferons un tour de table.',
    'Le tour de taille a diminué.',
    'La tour d’ascenseur est en panne.',
    'Au tour suivant, on change.',
    'Un demi-tour a suffi.',
    'La tour de refroidissement est vérifiée.',
    'Le tour des chambres est fait.',
    'Jouer un tour n’est pas grave.',
    'La tour métallique rouille.',
    'En un tour de main, c’est prêt.',
  ],
  'roche': [
    'La roche est glissante.',
    'Une roche barre le sentier.',
    'La sortie mène à la roche percée.',
    'Le musée expose une roche volcanique.',
    'Il a ramassé une petite roche.',
    'La roche mère affleure.',
    'Sous la roche, la source.',
    'La roche calcaire s’effrite.',
    'Nous longeons la roche.',
    'La roche du fond est sombre.',
    'Un bloc de roche est tombé.',
    'La roche reste humide.',
    'La couleur de la roche change.',
    'On voit la roche nue.',
    'La roche a chauffé au soleil.',
    'Il dessine la roche.',
    'La roche sédimentaire est friable.',
    'Près de la roche, un banc.',
    'La roche s’est fendue.',
    'Le guide décrit la roche.',
  ],
  'fontaine': [
    'La fontaine à eau est vide.',
    'Remplir la fontaine du couloir.',
    'La fontaine du parc est arrêtée.',
    'Ils se retrouvent à la fontaine.',
    'La fontaine réfrigérée fuit.',
    'Nettoyer la fontaine chaque lundi.',
    'La fontaine coule à nouveau.',
    'Le filtre de la fontaine est changé.',
    'La fontaine de l’entrée est neuve.',
    'Un banc fait face à la fontaine.',
    'La fontaine est hors service.',
    'Il boit à la fontaine.',
    'La fontaine sèche depuis juin.',
    'Commander une fontaine pour l’accueil.',
    'La fontaine décorative brille.',
    'Près de la fontaine, des roses.',
    'La fontaine a été détartrée.',
    'Vérifier la fontaine ce soir.',
    'La fontaine du village chante.',
    'La fontaine gèle en hiver.',
  ],
  'pont': [
    'Le pont est fermé aux camions.',
    'Nous ferons le pont en mai.',
    'Le pont élévateur est contrôlé.',
    'Un pont relie les deux ailes.',
    'Le pont de la rivière est en travaux.',
    'Passer par le pont neuf.',
    'Le pont dentaire est descellé.',
    'La navette évite le pont.',
    'Le pont roulant est à l’arrêt.',
    'Couper les ponts n’aide pas.',
    'Il pêche sous le pont.',
    'Le pont du bateau est mouillé.',
    'Un pont thermique est signalé.',
    'Le pont de l’Ascension arrive.',
    'Après le pont, tourner à droite.',
    'Le pont suspendu oscille.',
    'La hauteur du pont est limitée.',
    'Au milieu du pont, il s’arrête.',
    'Le pont sera repeint.',
    'Faire le pont désorganise le planning.',
  ],
  'bois': [
    'Le sol en bois glisse.',
    'Une promenade au bois est prévue.',
    'Le bois de chauffage est livré.',
    'L’atelier travaille le bois.',
    'Des copeaux de bois jonchent la table.',
    'La cuillère en bois est fendue.',
    'Il scie du bois.',
    'Les meubles en bois sont cirés.',
    'Le bois est humide.',
    'Une écharde de bois au doigt.',
    'Le bois du banc pourrit.',
    'La salle sent le bois neuf.',
    'Stocker le bois à l’abri.',
    'La clôture en bois penche.',
    'Ils marchent dans les bois.',
    'Le bois mort est ramassé.',
    'Un jouet en bois amuse.',
    'Le bois verni brille.',
    'La rampe en bois est solide.',
    'Poncer le bois avant peinture.',
  ],
  'clos': [
    'Le dossier est clos.',
    'La séance se tient à huis clos.',
    'Le clos des pommiers est fauché.',
    'L’incident est clos.',
    'Les volets restent clos.',
    'Il garde les yeux clos.',
    'Le débat est clos pour ce soir.',
    'Un clos entoure le verger.',
    'L’exercice clos en juin est validé.',
    'Le clos est fermé par un portail.',
    'Ticket clos sans suite.',
    'Les inscriptions sont closes, le registre clos.',
    'Le sujet est clos.',
    'Entretien clos à midi.',
    'Le clos et le couvert sont assurés.',
    'Au clos du jardin, un banc.',
    'Le chantier est clos par des barrières.',
    'Le clos potager donne bien.',
    'Le compte est clos.',
    'Scrutin clos à dix-huit heures.',
  ],
  'mas': [
    'Le mas provençal est loué.',
    'Le séjour a lieu dans un mas.',
    'Le mas est loin de la route.',
    'Ils visitent le mas voisin.',
    'Le mas a une grande cour.',
    'Réserver le mas pour juin.',
    'Le mas est en pierre.',
    'Autour du mas, des vignes.',
    'Le mas sera chauffé.',
    'La cuisine du mas est petite.',
    'Le mas accueille douze personnes.',
    'La clé du mas est à l’accueil.',
    'Le mas n’a pas d’ascenseur.',
    'Devant le mas, un olivier.',
    'Le mas est accessible.',
    'La toiture du mas fuit.',
    'Le mas ferme en hiver.',
    'Retour du mas à seize heures.',
    'Le mas dispose d’un puits.',
    'Le plan du mas est affiché.',
  ],
  'pré': [
    'Le pré est inondé.',
    'Les vaches sont dans le pré.',
    'Un pré borde la résidence.',
    'Ils pique-niquent au pré.',
    'Le pré vient d’être fauché.',
    'Le repas est pré commandé.',
    'La clôture du pré est ouverte.',
    'Traverser le pré mouille les pieds.',
    'Le pré salé est protégé.',
    'Au bout du pré, un ruisseau.',
    'Le pré fleurit en avril.',
    'Un âne broute le pré.',
    'Le pré sert de parking.',
    'La fête se tient au pré.',
    'Le pré est boueux.',
    'Vue sur le pré depuis la chambre.',
    'Le pré communal est loué.',
    'L’herbe du pré est haute.',
    'Le pré reste fermé.',
    'Il regarde le pré longuement.',
  ],
  'jardin': [
    'Le grand jardin est ouvert.',
    'L’atelier jardin reprend mardi.',
    'Elle lit au jardin.',
    'Le jardin thérapeutique est fleuri.',
    'Fermer la porte du jardin.',
    'Le jardin potager donne des tomates.',
    'Sortie au jardin après la sieste.',
    'Le jardin est tondu.',
    'Un banc du jardin est cassé.',
    'Le jardin d’hiver est chauffé.',
    'Il arrose le jardin.',
    'Le jardin public est proche.',
    'La clé du jardin manque.',
    'Les outils du jardin sont rangés.',
    'Le jardin intérieur est calme.',
    'Une chaise reste au jardin.',
    'Le jardin sera aménagé.',
    'Au fond du jardin, la serre.',
    'Le jardin suspendu plaît.',
    'Retour du jardin à midi.',
  ],
  'moulin': [
    'Le moulin à café est en panne.',
    'La sortie va au moulin.',
    'Le moulin tourne encore.',
    'Un moulin à poivre manque.',
    'Le vieux moulin se visite.',
    'La roue du moulin est neuve.',
    'Acheter de la farine au moulin.',
    'Le moulin à légumes est lavé.',
    'Le moulin à vent domine.',
    'Près du moulin, la rivière.',
    'Le moulin est restauré.',
    'Des paroles comme un moulin.',
    'On entre ici comme dans un moulin.',
    'Le moulin broie le grain.',
    'La visite du moulin dure une heure.',
    'Le moulin ferme le lundi.',
    'Un dessin de moulin décore la salle.',
    'Le moulin à huile est ancien.',
    'Nous passons devant le moulin.',
    'La cour du moulin est pavée.',
  ],
};

/// La personne dont le nom est ce mot commun.
const porteurs = {
  'tour': 'de la Tour', 'roche': 'La Roche', 'fontaine': 'de la Fontaine', //
  'pont': 'du Pont', 'bois': 'des Bois', 'clos': 'du Clos', 'mas': 'du Mas',
  'pré': 'du Pré', 'jardin': 'du Jardin', 'moulin': 'Le Moulin',
};

const chemins = ['redact', 'dossier', 'liste X', 'liste Jeanne X'];

String _titre(String n) => n[0].toUpperCase() + n.substring(1);

/// Masque [texte] par le chemin [chemin], la ou les personnes [personnes] étant
/// celles que ce chemin connaît.
Future<RedactResult> masque(
  String chemin,
  List<String> personnes,
  String texte,
) async {
  switch (chemin) {
    case 'redact':
      return Ecluse.redact(texte);
    case 'dossier':
      final d = Dossier();
      for (final p in personnes) {
        await Ecluse.redact('Mme Jeanne $p est admise.', dossier: d);
      }
      return Ecluse.redact(texte, dossier: d);
    default:
      final d = Dossier(
        patronymesConnus: PatronymesConnus([
          for (final p in personnes) chemin == 'liste X' ? p : 'Jeanne $p',
        ]),
      );
      return Ecluse.redact(texte, dossier: d);
  }
}

bool couvert(RedactResult r, String texte, int d, int f) {
  for (var i = d; i < f; i++) {
    if (texte[i] != ' ' && !r.entities.any((e) => e.start <= i && i < e.end)) {
      return false;
    }
  }
  return true;
}

Future<void> main(List<String> args) async {
  var fausses = 0;
  final formes = <String, int>{};
  print('particule | casse | chemin | nom en clair / 200 | particule en clair');
  for (final MapEntry(key: part, value: usuelle) in particules.entries) {
    for (final casse in ['titre', 'capitales', 'minuscules']) {
      for (final chemin in chemins) {
        var nomClair = 0, partClair = 0;
        for (final nom in noms) {
          final titre = '$usuelle ${_titre(nom)}';
          final ecrit = switch (casse) {
            'titre' => titre,
            'capitales' => titre.toUpperCase(),
            _ => titre.toLowerCase(),
          };
          for (var t = 0; t < tournures.length; t++) {
            final phrase = tournures[t].replaceFirst('{X}', ecrit);
            final d = tournures[t].indexOf('{X}');
            final r = await masque(chemin, [titre], phrase);
            if (Ecluse.restore(r.maskedText, r.mapping) != phrase) fausses++;
            if (!couvert(r, phrase, d + usuelle.length + 1, d + ecrit.length)) {
              nomClair++;
              final cle = '$chemin | $casse | ${tournures[t]}';
              formes[cle] = (formes[cle] ?? 0) + 1;
            }
            if (!couvert(r, phrase, d, d + usuelle.length)) partClair++;
          }
        }
        print('$part | $casse | $chemin | $nomClair | $partClair');
      }
    }
  }
  print('\ntémoins : mots touchés sur les 200 phrases sans personne');
  for (final chemin in chemins) {
    var phrases = 0, mots = 0, total = 0;
    final exemples = <String>[];
    for (final MapEntry(key: nom, value: liste) in temoins.entries) {
      for (final phrase in liste) {
        total++;
        final r = await masque(chemin, [porteurs[nom]!], phrase);
        var n = 0;
        for (final m in RegExp(r'[\p{L}]+', unicode: true).allMatches(phrase)) {
          if (r.entities.any((e) => e.start < m.end && m.start < e.end)) n++;
        }
        if (n > 0) {
          phrases++;
          mots += n;
          exemples.add('$phrase -> ${r.maskedText}');
        }
      }
    }
    print('$chemin | phrases touchées $phrases / $total | mots masqués $mots');
    if (args.contains('--formes')) exemples.take(12).forEach(print);
  }
  print('\nrestaurations fausses : $fausses');
  if (args.contains('--formes')) {
    for (final e in formes.entries) {
      print('${e.key} : ${e.value}');
    }
  }
}
