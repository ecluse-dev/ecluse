import 'dart:convert';
import 'dart:math' show max;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import '../drapeaux.dart';
import 'casse.dart';
import 'communes_par_departement.dart';
import 'french_first_names.dart';
import 'metier_patronyme_detector.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';
import 'fonction_apres_tabulation.dart';
import 'prenom_insee_detector.dart';
import 'verbes_conjugues.dart';
import 'mot_courant.dart';
import 'vocabulaire_ambigu.dart';

/// Noms de personnes dans un texte **sans aucune majuscule** (P2-119), ou
/// **sans aucune minuscule** (texte en capitales, P2-123).
///
/// Pourquoi un détecteur à part : [NameDetector] repère un nom à sa majuscule
/// initiale. Sur un texte tout en minuscules (dictée transcrite, message tapé
/// vite), la mesure P2-117 trouve 100 % de fuite des noms. Ce détecteur ne
/// s'active **que** si le texte n'a aucune lettre majuscule : sur un texte
/// ordinaire il ne rend rien, et le comportement d'Écluse y est inchangé par
/// construction.
///
/// Deux indices, plus prudents que ceux de [NameDetector] faute de casse :
///
/// 1. Une **civilité** (`m.`, `mme`, `mlle`, `monsieur`, `madame`,
///    `mademoiselle`, `dr`, `docteur`, `pr`, `professeur`) suivie d'un
///    prénom connu et d'un ou deux mots, ou d'un seul mot (le patronyme) →
///    confiance 0.7. « me » (maître), « mgr » et « prof » (P2-345) en font
///    partie, sous garde : « me » est aussi le pronom (« il me dit ») et
///    « prof » un mot courant ; « me » exige un prénom connu puis un
///    patronyme, « prof » un prénom connu (ou son point : « prof. »).
/// 2. Un **prénom connu** suivi d'un mot → confiance 0.5 ; derrière une
///    salutation, un prénom connu seul suffit (P2-934).
///
/// Dans les deux cas, un mot outil (« le », « est », « de »…) arrête le nom :
/// « madame la directrice » ou « monsieur est arrivé » ne donnent rien. Les
/// faux positifs restent possibles (« claire » adjectif suivi d'un nom) ;
/// en cas de doute on protège (voir `Ecluse.redact`), et `warnings` signale
/// de toute façon un texte sans majuscule (P2-118).
///
/// **Patronyme repris seul** (P2-144) : un patronyme établi par une mention
/// sûre (après une civilité, ou dans un couple prénom + nom) est ensuite
/// reconnu seul (« suite à l'entretien avec verdier »), dans le même texte et,
/// par [knownSurnames], dans les documents suivants d'un dossier. Mesure
/// P2-140 : 116 noms non détectés dans les dossiers en minuscules, tous de
/// ce type. Un mot courant égal à un patronyme établi est alors masqué :
/// même sur-masquage assumé que `NameDetector` (`LIMITES.md` § 5.4).
final class NomMinusculesDetector implements EntityDetector {
  const NomMinusculesDetector({
    this.knownSurnames = const {},
    this.formesVerbales = const {},
    this.nomsDeListe = const {},
  });

  /// Formes verbales (minuscules, accents conservés) fournies par
  /// l'application (P2-251), par exemple depuis le paquet optionnel
  /// `ecluse_lexique` : un prénom suivi d'une de ces formes est masqué **seul**,
  /// comme avec la liste fermée de `verbes_conjugues.dart` (P2-240). Vide par
  /// défaut : sortie identique à celle d'avant. Ce paquet-ci n'importe jamais
  /// le lexique (licence LGPL-LR, cœur Apache 2.0) : il ne reçoit qu'un
  /// ensemble de mots.
  final Set<String> formesVerbales;

  /// Patronymes (minuscules) établis ailleurs que dans le texte, par les
  /// documents précédents d'un dossier (P2-14, P2-144).
  final Set<String> knownSurnames;

  /// P2-1606 : noms (minuscules) de la liste de l'application. Une signature
  /// dont un des deux mots en vient est masquée tout entière ; sans cela, la
  /// signature se lit comme avant.
  final Set<String> nomsDeListe;

  /// Patronyme qu'une entité rendue par ce détecteur établit, ou `null`.
  /// Civilité (confiance 0.7) : le dernier mot, s'il n'est ni un prénom ni la
  /// civilité elle-même. Couple de deux mots (0.5) : le mot qui n'est pas un
  /// prénom, si l'autre en est un. Un mot outil, un mot d'une lettre ou un
  /// qualificatif n'établit rien.
  static String? patronymeEtabli(String value, double confidence) {
    final mots = [
      for (final m in _mot.allMatches(value.toLowerCase())) m.group(0)!
    ];
    // L'union de deux lectures peut laisser un fragment sans aucun mot (« 24 »
    // dans une cellule « Paul 24 ») : il n'établit rien.
    if (mots.isEmpty) return null;
    String? candidat;
    if (confidence == 0.7) {
      // Mention précédée d'une civilité de genre (comprise dans la mention,
      // P2-343) ; un titre en tête (« dr verdier ») est écarté de même.
      final nom = _civilites.contains(mots.first) ? mots.sublist(1) : mots;
      if (nom.isNotEmpty && (nom.length == 1 || !_prenom(nom.last))) {
        candidat = nom.last;
      }
      if (nom.length == 1 && _prenom(nom.single)) candidat = null;
    } else if (confidence == 0.5 && mots.length == 2) {
      final a = _prenom(mots[0]), b = _prenom(mots[1]);
      if (a != b) candidat = a ? mots[1] : mots[0];
      // « prénom + verbe » : le verbe n'est pas un patronyme (P2-240).
      if (a && !b && estVerbeConjugue(mots[1])) candidat = null;
    }
    if (candidat == null ||
        candidat.length < 3 ||
        _outil(candidat) ||
        // Sinon la seconde passe masque tous les « c'est » du texte (P2-927).
        _presentatifs.contains(candidat) ||
        _civilites.contains(candidat) ||
        _qualificatif(candidat)) {
      return null;
    }
    return candidat;
  }

  @override
  EntityType get type => EntityType.nom;

  static final RegExp _mot =
      RegExp(r"\p{Ll}[\p{Ll}'’-]*\p{Ll}|\p{Ll}", unicode: true);
  static final RegExp _blancs = RegExp(r'^[ \t  ]+$');

  static const Set<String> _civilites = {
    'm', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', //
    'dr', 'docteur', 'pr', 'professeur', //
    // P2-345 : titres de maître, d'évêque et de professeur. « me » est aussi
    // le pronom et « prof » un mot courant : ils ne valent civilité que
    // sous la garde `titreAdmis` de `detect`.
    'me', 'mgr', 'prof',
  };

  /// P2-1335 : « pr » tout en minuscules abrège le plus souvent « pour »
  /// (« ok pr toi »). Liste fermée (décision 332) : « toi » et « moi », et les
  /// mots relevés à la mesure P2-1282 absents des fichiers de l'Insee. Tout
  /// autre mot reste masqué (« pr martin », « pr lundi »).
  static const Set<String> _apresPrPour = {
    'toi', 'moi', 'eux', 'ça', 'prendre', 'info', 'repas', 'famille', 'rdv', //
  };

  /// P2-1431 : « veux » et « peux » écrits comme on parle (« gauthier veux
  /// sortir »). Tous deux sont au fichier des patronymes, d'où les gardes de
  /// [_verbeCommeOnParle] : la sonde de P2-1336 a montré qu'un nom suivant
  /// repartait en clair sans elles.
  static const Set<String> _verbesCommeOnParle = {'veux', 'peux'};
  static const Set<String> _negationsApresVerbe = {
    'pas', 'plus', 'rien', 'jamais', //
  };
  static final RegExp _finDePhrase = RegExp(r'[ \t\u00A0\u202F]*[.!?…](?!\S)');

  /// Civilités de genre : masquées avec la mention (P2-343 ; hors de la mention
  /// avant, P2-145).
  static const Set<String> _genre = {
    'm', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', //
  };

  /// Civilités abrégées qu'un point peut suivre (« m. », « dr. »).
  static const Set<String> _abregees = {
    'm', 'mme', 'mlle', 'dr', 'pr', 'mgr', 'prof', //
  };

  /// Jamais une partie d'un nom. Pas dans [_motsOutils] : un prénom suivi d'un
  /// mot outil n'est plus lu comme un couple, donc pourrait rester en clair.
  static const Set<String> _presentatifs = {"c'est", 'c’est'};

  /// Mot élidé par son préfixe et ce qui suit l'apostrophe.
  static final RegExp _elision =
      RegExp(r"^(c|s|j|qu|jusqu|lorsqu|puisqu|n|m|t|d|l)['’](.+)$");

  /// L'élision française n'a lieu que devant une voyelle ou un « h » :
  /// « n'diaye », « m'barek » sont des noms.
  static final RegExp _voyelleOuH = RegExp(r'^[aeiouyàâäéèêëîïôöùûüœæh]');

  /// Ce qui suit « d' », « l' », « n' », « m' » ou « t' » dans une tournure
  /// courante. Liste fermée : ces préfixes ouvrent aussi des noms (« d'arcy »,
  /// « l'hermite », « l'ami »), qui doivent rester masqués.
  static const Set<String> _suitesElidees = {
    'a', 'ai', 'as', 'est', 'était', 'avait', 'avaient', 'aura', 'auront', //
    'aurait', 'ont', 'on', 'il', 'ils', 'elle', 'elles', 'en', 'y', 'un',
    'une', 'abord', 'ailleurs', 'accord', 'après', 'autant', 'aide', 'aider',
    'appelle', 'appelé', 'accompagne', 'attend', 'autres', 'urgence', 'office',
    'emblée', 'habitude', 'ici', 'heure',
  };

  /// « s'est », « n'a », « d'abord », « comme » (P2-1042) : un mot de la phrase
  /// et jamais un patronyme. Pris avec le prénom, il était ensuite masqué
  /// partout dans le texte.
  static bool _motDeLaPhrase(String mot) {
    if (mot == 'comme') return true;
    final m = _elision.firstMatch(mot);
    if (m == null) return false;
    final prefixe = m[1]!, suite = m[2]!;
    if (!_voyelleOuH.hasMatch(suite)) return false;
    return switch (prefixe) {
      'd' || 'l' => _suitesElidees.contains(suite),
      'n' ||
      'm' ||
      't' =>
        _suitesElidees.contains(suite) || estVerbeConjugue(suite),
      // « s' », « j' », « qu' » n'ouvrent aucun nom.
      _ => true,
    };
  }

  /// [mot], écrit en capitales, est-il un mot élidé de la phrase (P2-1047) ?
  /// Même liste que [_motDeLaPhrase], sans « comme » qui n'est pas élidé.
  static bool estMotElide(String mot) =>
      mot == mot.toUpperCase() &&
      mot.length > 2 &&
      _motDeLaPhrase(mot.toLowerCase()) &&
      mot != 'COMME';

  /// Mots outils et verbes très courants : jamais un patronyme ici.
  static const Set<String> _motsOutils = {
    'le',
    'la',
    'les',
    'l',
    'un',
    'une',
    'des',
    'de',
    'du',
    'd',
    'au',
    'aux',
    'et',
    'ou',
    'ni',
    'mais',
    'donc',
    'car',
    'or',
    'que',
    'qui',
    'quoi',
    'dont',
    'où',
    'si',
    'ne',
    'pas',
    'plus',
    'très',
    'bien',
    'aussi',
    'à',
    'a',
    'en',
    'dans',
    'sur',
    'sous',
    'par',
    'pour',
    'avec',
    'sans',
    'chez',
    'vers',
    'entre',
    'depuis',
    'pendant',
    'avant',
    'après',
    'contre',
    'est',
    'sont',
    'était',
    'sera',
    'été',
    'être',
    'avoir',
    'ont',
    'avait',
    'va',
    'vont',
    'vient',
    'viendra',
    'fait',
    'dit',
    'peut',
    'doit',
    'veut',
    'il',
    'elle',
    'ils',
    'elles',
    'on',
    'nous',
    'vous',
    'je',
    'tu',
    'se',
    'sa',
    'son',
    'ses',
    'leur',
    'leurs',
    'ce',
    'cet',
    'cette',
    'ces',
    'notre',
    'votre',
    'mon',
    'ma',
    'mes',
    'lui',
    'y',
    'tout',
    'tous',
    'toute',
    'toutes',
    'même',
    'autre',
    'directeur',
    'directrice',
    'demain',
    'hier',
    'aujourd',
    'matin',
    'soir',
    'midi',
  };

  static const Map<String, String> _accents = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
    'ÿ': 'y', 'ç': 'c', 'œ': 'oe', 'æ': 'ae', 'ñ': 'n', //
  };

  /// Prénoms du gazetteer qui, en minuscules, sont d'abord un sigle de soin :
  /// « eva » est l'échelle visuelle analogique (« score eva inchangé »). Seuls
  /// ceux qu'une mesure a montrés figurent ici (P2-119, corpus témoin).
  static const Set<String> _prenomsSigles = {'eva'};

  static bool _prenom(String mot) {
    if (_prenomsSigles.contains(mot)) return false;
    final plie = mot.split('').map((c) => _accents[c] ?? c).join();
    return frenchFirstNames.contains(mot) ||
        frenchFirstNames.contains(plie) ||
        (mot.contains('-') && mot.split('-').any(_prenom));
  }

  static bool _outil(String mot) => _motsOutils.contains(mot);

  /// P2-1767 : « bonjour madame est-ce que… » : ce qui suit la civilité est la
  /// question, pas le nom. Seule cette suite exacte, derrière « madame » ou
  /// « monsieur » : les autres tournures restent masquées, « Comment » ou « Qu »
  /// pouvant être un nom (sonde de la PR).
  static final RegExp _estCeQue = RegExp(
    r"est-ce[ \t\u00A0\u202F]+(?:que(?![\wÀ-ÿ-])|qu['’])",
  );

  /// Particules d'un nom (« de la fontaine »), sous-ensemble des mots outils.
  static const Set<String> _particules = {'de', 'du', 'des', 'la', 'le'};

  /// P2-1145 : particules qui peuvent séparer une civilité du nom (« mme le
  /// quorvaux », « m. de quorvaux », « mme van der quorvaux »).
  static const Set<String> _particulesDeNom = {
    ..._articles, 'de', //
    'van', 'von', 'der', 'den', 'ter', 'ten', 'zu', 'af', 'da', 'das', 'do', //
    'dos', 'di', 'del', 'della', 'el', 'al', 'ben', 'bin', 'bint', 'ibn', //
  };

  /// « le », « la », « les » sont aussi des pronoms (« mme le refuse »).
  static const Set<String> _articles = {'le', 'la', 'les'};

  /// Ce qui suit « civilité + particule » sans être un nom (formes sans
  /// accent) : fonctions, liens, lieux, moments et compléments courants. Liste
  /// fermée, en plus de [_motsDeContacter], [_motsDeContacterHomonymes],
  /// [_motsDeDossier] et [_complementsSeuls]. Un patronyme qui y figure (« le
  /// maire », « de la salle ») reste en clair à cette place, comme avant.
  static const Set<String> _motsApresParticule = {
    // Fonctions et liens.
    'maire', 'adjoint', 'adjointe', 'president', 'presidente', 'docteur', //
    'docteure', 'professeur', 'juge', 'prefet', 'depute', 'ministre', //
    'cure', 'pere', 'mere', 'fils', 'fille', 'frere', 'soeur', 'sœur', //
    'mari', 'epoux', 'epouse', 'conjoint', 'conjointe', 'veuve', 'veuf', //
    'cousin', 'cousine', 'oncle', 'tante', 'neveu', 'niece', 'enfant', //
    'tutrice', 'curatrice', 'mandataire', 'chef', 'cheffe', 'chercheur', //
    'cadre', 'medecin', 'kine', 'psychologue', 'psychiatre', 'pharmacien', //
    'aide-soignant', 'aide-soignante', 'soignant', 'soignante', 'aidant', //
    'aidante', 'resident', 'residente', 'usager', 'usagere', 'patiente', //
    'voisin', 'voisine', 'collegue', 'stagiaire', 'interne', 'externe', //
    'directeur', 'directrice', 'gerant', 'gerante', 'proviseur', //
    'principal', 'principale', 'consul', 'commissaire', 'greffier', //
    'greffiere', 'huissier', 'facteur', 'ambulancier', 'ambulanciere', //
    'secretaire', 'comptable', 'animateur', 'animatrice', 'benevole', //
    'nouveau', 'nouvelle', 'meme', 'premier', 'premiere', 'second', //
    'seconde', 'plupart',
    // Lieux.
    'chambre', 'lit', 'couloir', 'etage', 'batiment', 'aile', 'service', //
    'unite', 'secteur', 'pavillon', 'foyer', 'accueil', 'table', 'porte', //
    'fenetre', 'fauteuil', 'douche', 'toilettes', 'refectoire', 'quartier', //
    // Moments et compléments.
    'garde', 'nuit', 'jour', 'journee', 'matinee', 'soiree', 'veille', //
    'lendemain', 'semaine', 'fois', 'suite', 'retour', 'passage', //
    'permanence', 'astreinte', 'repos', 'conge', 'conges', 'vacances', //
    'repas', 'dejeuner', 'diner', 'gouter', 'petit', 'petite', 'bonne', //
    'bon', 'mauvaise', 'mauvais', 'grande', 'grand', 'belle', 'beau', //
    'nature', 'preference', 'rigueur', 'coutume', 'nouveaute', 'fait', //
    'fin', 'debut', 'milieu', 'cours', 'part', 'cote', 'tour', 'sorte', //
    'maniere', 'facon', 'peur', 'crainte', 'mal', 'douleur', 'douleurs', //
    'date', 'heure', 'duree', 'liste', 'note', 'fiche', 'lettre', //
    'courrier', 'facture', 'somme', 'montant', 'prix', 'cout', 'frais', //
    'resultat', 'resultats', 'examen', 'examens', 'analyse', 'analyses', //
    'traitement', 'ordonnance', 'medicament', 'medicaments', 'dose', //
    'soin', 'aide', 'marche', 'distance', 'large', 'long', 'haut', //
    'sortie', 'entree', 'visite', 'venue', 'absence', 'presence', 'arrivee', //
    'depart', 'demande', 'reponse', 'decision', 'situation', 'famille', //
    'suivi', 'projet', 'vie', 'sante', 'etat', 'chute', 'crise', 'risque', //
    'besoin', 'droit', 'droits', 'choix', 'refus', 'accord', 'avis', //
    'reveil', 'coucher', 'lever', 'change', 'bain', 'linge', 'affaires', //
    'memoire', 'temps', 'moins', 'quoi', 'rien', 'peu', 'trop', //
  };

  /// Formes conjuguées absentes de [estVerbeConjugue], fréquentes derrière un
  /// pronom (« mme le conteste », « m. les confond »). Sans accent.
  static const Set<String> _verbesApresPronom = {
    'conteste', 'redemande', 'sollicite', 'confond', 'croise', 'nie', //
    'reconnait', 'redit', 'redonne', 'reprend', 'repousse', 'rejoint', //
    'ecrase', 'recrache', 'retourne', 'reclame', 'redoute', 'deteste', //
    'adore', 'apprecie', 'supporte', 'tolere', 'refuse', 'confie', //
    'consulte', 'appelle', 'interpelle', 'agresse', 'insulte', 'frappe', //
    'mord', 'griffe', 'pince', 'suit', 'fuit', 'evite', 'ignore', 'exige', //
  };

  /// Participes passés courants sans « -é » (« monsieur de venu »), sans
  /// accent.
  static const Set<String> _participes = {
    'venu', 'venue', 'revenu', 'revenue', 'devenu', 'prevenu', 'tenu', //
    'retenu', 'obtenu', 'vu', 'vue', 'revu', 'recu', 'recue', 'parti', //
    'partie', 'sorti', 'fini', 'choisi', 'servi', 'dormi', 'pris', 'prise', //
    'repris', 'compris', 'appris', 'mis', 'mise', 'remis', 'permis', //
    'admis', 'transmis', 'rendu', 'rendue', 'attendu', 'entendu', //
    'descendu', 'perdu', 'perdue', 'repondu', 'bu', 'lu', 'pu', 'su', 'du', //
    'eu', 'connu', 'connue', 'reconnu', 'voulu', 'fallu', 'vecu', 'couru', //
    'apercu', 'ouvert', 'offert', 'mort', 'morte', 'ne', 'nee', //
  };

  /// Verbes qui annoncent une information (« informer mme de la
  /// prolongation ») : la suite y est le plus souvent un complément.
  static final RegExp _verbeDInformation =
      RegExp(r'^(?:inform|pr[ée]v[ei]|avis|avert|rappel|demand|propos|annonc)');

  /// Terminaisons de noms abstraits, lues seulement derrière
  /// [_verbeDInformation] : « -ment » ou « -ance » finissent aussi des noms.
  static final RegExp _abstrait =
      RegExp(r'(?:tion|sion|ment|ité|ance|ence)s?$');

  /// Infinitifs courants absents des formes déduites de [estVerbeConjugue]
  /// (formes sans accent), pour « demander à mme de venir ».
  static const Set<String> _infinitifs = {
    'venir', 'revenir', 'prevenir', 'tenir', 'retenir', 'obtenir', 'sortir', //
    'partir', 'finir', 'choisir', 'dormir', 'ouvrir', 'offrir', 'reagir', //
    'prendre', 'reprendre', 'apprendre', 'comprendre', 'mettre', 'remettre', //
    'permettre', 'transmettre', 'repondre', 'entendre', 'attendre', 'rendre', //
    'descendre', 'vendre', 'ecrire', 'inscrire', 'dire', 'faire', 'refaire', //
    'boire', 'lire', 'conduire', 'suivre', 'vivre', 'mordre', 'perdre', //
    'voir', 'revoir', 'recevoir', 'vouloir', 'pouvoir', 'savoir', 'devoir', //
    'asseoir', 'rappeler', 'appeler', 'lever', 'relever', 'acheter', //
    'amener', 'emmener', 'ramener', 'preciser', 'reflechir', 'aller', //
    'rester', 'manger', 'ranger', 'changer', 'bouger', 'payer', 'essayer', //
    'nettoyer', 'envoyer', 'renvoyer', 'appuyer', 'ceder', 'reposer', //
    'patienter', 'repartir', 'completer', 'fournir', 'regler', 'fumer', //
    'jeter', 'deambuler', 'sonner', 'consulter', 'participer', 'quitter', //
    'cesser', 'crier', 'habiller', 'deshabiller', 'coucher', 'doucher', //
    'laver', 'alimenter', 'hydrater', 'mobiliser', 'transferer', //
    'surveiller', 'verifier', 'controler', 'signer', 'retirer', //
    'deposer', 'recuperer', 'apporter', 'ramasser', 'accompagner', //
    'rentrer', 'entrer', 'monter', 'marcher', //
    'retourner', 'garder', 'demander', 'informer', 'contacter', //
    'joindre', 'arreter', 'commencer', 'continuer', //
    'utiliser', 'porter', 'mouiller', 'uriner', 'avaler', 'macher', //
    'respirer', 'tousser', 'vomir', 'hurler', 'frapper', 'pleurer', //
  };

  static bool _infinitif(String mot) =>
      _infinitifs.contains(_plie(mot)) ||
      (mot.endsWith('r') && estVerbeConjugue(mot.substring(0, mot.length - 1)));

  /// Indice du nom qui suit la civilité [i] et une à trois particules, ou
  /// `null`. Le mot doit ressembler à un nom : ni mot outil, ni fonction, ni
  /// lieu, ni verbe.
  int? _nomDerriereParticule(String text, List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    final civilite = mots[i].group(0)!;
    // « me le dire » : pronom. « prof de sport » : le mot courant.
    if (civilite == 'me' || civilite == 'prof') return null;
    // « à 5 m de distance » : des mètres.
    if (civilite == 'm' &&
        RegExp(r'\d[ \t\u00A0\u202F]*$').hasMatch(
            text.substring(i == 0 ? 0 : mots[i - 1].end, mots[i].start))) {
      return null;
    }
    var k = i + 1;
    if (!contigu(i, k, pointAdmis: _abregees.contains(civilite))) return null;
    while (k < i + 4 &&
        _particulesDeNom.contains(mots[k].group(0)) &&
        contigu(k, k + 1)) {
      k++;
    }
    if (k == i + 1) return null;
    // « professeur de sport », « docteur de garde » : une discipline, un rôle.
    if ((civilite == 'professeur' || civilite == 'docteur') &&
        mots[i + 1].group(0) == 'de') {
      return null;
    }
    // « de la », « de l' » introduisent un complément (« mme de la tension »)
    // bien plus souvent qu'un nom : laissés comme avant.
    final chaine = [for (var n = i + 1; n < k; n++) mots[n].group(0)!];
    if (chaine.first == 'de' &&
        (chaine.length > 1 || mots[k].group(0)!.startsWith(RegExp(r"l['’]")))) {
      return null;
    }
    final particule = mots[k - 1].group(0)!;
    final mot = mots[k].group(0)!;
    final nu = _plie(mot.replaceFirst(RegExp(r"^[dl]['’]"), ''));
    if (nu.length < 2 ||
        _outil(mot) ||
        estMotNeutre(mot) ||
        _civilites.contains(mot) ||
        _particulesDeNom.contains(mot) ||
        _motDeLaPhrase(mot) ||
        _motsApresParticule.contains(nu) ||
        _participes.contains(nu) ||
        _motsDeContacter.contains(nu) ||
        _motsDeContacterHomonymes.contains(nu) ||
        _motsDeDossier.contains(nu) ||
        _complementsSeuls.contains(nu)) {
      return null;
    }
    final francaise = _articles.contains(particule) || particule == 'de';
    // Derrière « ben » ou « van », qui sont aussi des noms (« mme ben
    // arrive ») : un verbe ou un participe laisse la lecture d'avant.
    if (!francaise) {
      return estVerbeConjugue(mot) ||
              formesVerbales.contains(mot) ||
              _suffixeParticipe.hasMatch(mot)
          ? null
          : k;
    }
    if (_articles.contains(particule) &&
        (estVerbeConjugue(mot) ||
            formesVerbales.contains(mot) ||
            _verbesApresPronom.contains(nu))) {
      return null;
    }
    if (particule == 'de' && _infinitif(mot)) return null;
    if (i > 0 &&
        _abstrait.hasMatch(mot) &&
        (_verbeDInformation.hasMatch(mots[i - 1].group(0)!) ||
            (i > 1 &&
                mots[i - 1].group(0) == 'à' &&
                _verbeDInformation.hasMatch(mots[i - 2].group(0)!)))) {
      return null;
    }
    return k;
  }

  /// P2-1146 : civilités qu'on écrit collées au nom (« m.quorvaux ») ou
  /// devant un signe (« mme «quorvaux» »). « me » et « prof » gardent leur
  /// garde et n'y sont pas. « mr » n'est pas ajouté à [_civilites] : il y
  /// changerait la lecture d'avant (« claire mr x » laisserait « claire »).
  static const Set<String> _civilitesCollees = {
    'm', 'mr', 'mme', 'mlle', 'dr', 'pr', 'mgr', //
  };

  /// Ce qui ouvre un nom entre signes, après un éventuel point et des blancs.
  static final RegExp _signeOuvrant =
      RegExp(r'^\.?[ \t\u00A0\u202F]*[«"“‘][ \t\u00A0\u202F]*$');

  /// « mr x », « mr. x » : des blancs, un point admis.
  static final RegExp _pointEtBlancs = RegExp(r'^\.?[ \t\u00A0\u202F]+$');

  /// Liens de parenté qu'un prénom peut suivre (P2-1154), formes sans accent.
  static const Set<String> _liensDeProche = {
    'fille', 'fils', 'frere', 'soeur', 'sœur', 'mere', 'pere', 'mari', //
    'epoux', 'epouse', 'femme', 'compagnon', 'compagne', 'conjoint', //
    'conjointe', 'neveu', 'niece', 'oncle', 'tante', 'cousin', 'cousine', //
    'petit-fils', 'petite-fille', 'grand-mere', 'grand-pere', 'belle-fille', //
    'beau-fils', 'belle-soeur', 'belle-sœur', 'beau-frere', 'gendre', //
    'belle-mere', 'beau-pere', 'maman', 'papa',
  };

  /// Déterminant exigé devant le lien : « la mère », « sa fille ».
  static const Set<String> _determinantsDeProche = {
    'son', 'sa', 'ses', 'mon', 'ma', 'mes', 'ton', 'ta', 'tes', 'notre', //
    'votre', 'leur', 'leurs', 'le', 'la',
  };

  static final RegExp _virguleOuBlancs =
      RegExp(r'^(?:[ \t\u00A0\u202F]*,)?[ \t\u00A0\u202F]+$');

  /// Indice du mot qui suit le lien de parenté [i] et son déterminant, ou
  /// `null` : « sa fille x », « sa petite fille aînée, x ».
  int? _apresLienDeProche(String text, List<RegExpMatch> mots, int i) {
    bool blancsAvant(int k) =>
        _blancs.hasMatch(text.substring(mots[k - 1].end, mots[k].start));
    if (!_liensDeProche.contains(_plie(mots[i].group(0)!)) || !blancsAvant(i)) {
      return null;
    }
    var d = i - 1;
    // « sa petite fille yvette ».
    if (const {'petit', 'petite', 'grand', 'grande'}
            .contains(mots[d].group(0)) &&
        d > 0 &&
        blancsAvant(d)) {
      d--;
    }
    if (!_determinantsDeProche.contains(mots[d].group(0))) return null;
    var j = i + 1;
    // « sa fille aînée josiane ».
    if (const {'aine', 'ainee', 'cadet', 'cadette'}
            .contains(_plie(mots[j].group(0)!)) &&
        j + 1 < mots.length &&
        blancsAvant(j)) {
      j++;
    }
    if (!_virguleOuBlancs
        .hasMatch(text.substring(mots[j - 1].end, mots[j].start))) {
      return null;
    }
    return j;
  }

  /// Indice du prénom que le lien de parenté [i] introduit, ou `null`. Un
  /// prénom qui est aussi un mot courant (« rose », « pierre ») ne compte que
  /// devant une ponctuation, la fin ou un verbe.
  int? _prenomDeProche(String text, List<RegExpMatch> mots, int i) {
    final j = _apresLienDeProche(text, mots, i);
    if (j == null) return null;
    final prenom = mots[j].group(0)!;
    if (_outil(prenom) || !_prenom(prenom)) return null;
    if (_fauxAmis.contains(_plie(prenom)) &&
        _finDAdresse.matchAsPrefix(text, mots[j].end) == null) {
      final suite = j + 1 < mots.length ? mots[j + 1].group(0)! : '';
      if (!const {'a', 'est', 'va', 'et'}.contains(suite) &&
          !estVerbeConjugue(suite)) {
        return null;
      }
    }
    return j;
  }

  /// Ce qu'on dit d'un proche sans le nommer (état, rang, métier), sans
  /// accents. Comme la liste de P2-1133, reprise ici : des mots absents du
  /// fichier Insee des patronymes. Exceptions, écrites après le lien dans
  /// presque tous les cas : cadet, veuf, jumeau, tutrice (et leur féminin).
  static final Set<String> _etatsDeProche =
      ('agriculteur agricultrice ambulancier analphabete architecte artisan aveugle '
              'banquier benjamine bijoutier bipolaire cadet cadette caissier '
              'cantonnier carreleur chauffeur chomeur coiffeur commercant '
              'concierge conflictuel conflictuelle consanguin consanguine '
              'cooperant curateur curatrice dentiste '
              'electricien eleveur enseignant envahissant etudiant facteur '
              'fleuriste fonctionnaire fraiseur fugueur fusionnel fusionnelle '
              'horloger indulgent indulgente informaticien ingenieur instituteur '
              'interimaire invalide jumeau jumelle livreur lointain loquace '
              'magasinier magistrat malentendant malvoyant manutentionnaire '
              'mecanicien militaire muette musulman musulmane opposant '
              'paysagiste plombier policier polyglotte ponctuel ponctuelle '
              'postier protecteur protectrice schizophrene serveur soudeur '
              'sourde tuteur tutrice uterin vegetarien vegetarienne veterinaire '
              'veuf veuve viticulteur volubile '
              // Relevés par le pilote (décision 324), lisibles avant P2-1254.
              'maternel maternelle paternel paternelle gendarme boulangere '
              'courage rit '
              // Mots-outils : « votre mère dès le mois prochain ».
              'des apres avant pendant depuis jusque lors vers chez sans sous '
              'entre contre malgre selon puis ensuite enfin alors ainsi aussi '
              'encore deja jamais toujours souvent parfois hier demain ici tres '
              'trop peu assez bien mal quand comme dont mais donc car afin '
              'actuellement desormais maintenant aujourd loin hors dehors '
              'dedans dessus dessous partout')
          .split(' ')
          .toSet();

  /// P2-1254 : « sa fille quorvaux » : le patronyme, absent des prénoms,
  /// partait en clair. Un mot ordinaire du français n'en est pas un.
  bool _patronymeDeProche(String mot) {
    final nu = _plie(mot);
    final singulier = nu.endsWith('s') ? nu.substring(0, nu.length - 1) : nu;
    return _nomApresRole(mot) &&
        !_motsDeComplement.contains(singulier) &&
        !_motsDeComplement.contains(nu) &&
        !_motsDeDossier.contains(singulier) &&
        !_complementsSeuls.contains(singulier) &&
        !_participes.contains(singulier) &&
        !_etatsDeProche.contains(singulier) &&
        !_etatsDeProche.contains(nu) &&
        !_prenom(mot);
  }

  /// Indice du patronyme que le lien [i] introduit, seul ou derrière un prénom
  /// (« sa fille yvette quorvaux »), ou `null`.
  int? _nomDeProche(String text, List<RegExpMatch> mots, int i) {
    var j = _apresLienDeProche(text, mots, i);
    if (j == null) return null;
    if (_prenom(mots[j].group(0)!) &&
        !_outil(mots[j].group(0)!) &&
        j + 1 < mots.length &&
        _blancs.hasMatch(text.substring(mots[j].end, mots[j + 1].start))) {
      j++;
    }
    final mot = mots[j].group(0)!;
    // Une majuscule est lue ailleurs ; ici, le nom écrit sans elle.
    if (!_patronymeDeProche(mot)) return null;
    return j;
  }

  /// Ce qui suit « civilité + du, des, de la » dans un texte de soin sans être
  /// un nom, en plus des listes de [_nomDerriereParticule]. Formes sans accent,
  /// liste fermée écrite d'après la langue (lieux, services, soins, objets,
  /// moments). Un patronyme qui y figure reste en clair à cette place.
  static final Set<String> _motsDeComplement =
      ('accompagnement accueil admission adulte aide ainee aine alimentation '
              'animation appartement apres-midi armoire ascenseur assistance '
              'atelier auxiliaire bague bain bains banque bas bassin batiment '
              'bibliotheque bilan biberon bloc boite boulangerie bureau cabinet '
              'cafe cafeteria caisse campagne canne cantine carte cave centre '
              'chaise chambre chapelle chariot chaussure chirurgie chorale '
              'chute cite cle clinique cloche coiffeur coiffeuse collation '
              'comite commode commune comptabilite compte compresse compote '
              'conseil consultation contention cour couloir coursive courrier '
              'couverture creche cuisine curatelle deambulateur dentiste dessert '
              'deuxieme dietetique dietetecienne dieteticienne dieteticien diner '
              'direction douche douleur ehpad ensemble entree entretien equipe '
              'escalier esat etablissement etage examen facture fauteuil femme '
              'fenetre ferme fievre fille fils fond formation foyer froid fruit '
              'garde gare geriatrie gouter groupe hall hebergement hiver homme '
              'hopital hospitalisation hote infirmerie infirmier infirmiere '
              'institut jardin jour journee jus kine laboratoire laverie legume '
              'legumes lessive lettre linge lingerie lit literie logement long '
              'lundi mairie maison maternite matin medecine medecin menu '
              'mercredi mardi jeudi vendredi samedi dimanche mercerie midi '
              'mme mois montagne montre moyen mutuelle neurologie nouvelle '
              'nuit office oncologie ordre pain parc parking paroisse passage '
              'pasa pavillon pediatrie pedicure penderie pension perfusion '
              'personnel petit petite pharmacie photo piece plateau plan pole '
              'police poisson porte portage poste prefecture premier premiere '
              'preparation printemps procedure prothese protection protegee '
              'psychiatrie psychologue radio radiologie rdc rang reanimation '
              'refectoire region reeducation regime repas reseau residence '
              'retraite reunion rez-de-chaussee rue salle salon samu secours '
              'secretariat securite secteur seiour sejour sel semaine service '
              'sessad sieste site soin soir soiree sonnette sonde sortie soupe '
              'sous-sol ssiad ssr standard sucre succession succursale suite '
              'surveillance table tante tele television temperature tension '
              'the therapie toilette tresorerie trimestre troisieme tutelle '
              'uhr unite urgence urgences usld valise veille verre vestiaire '
              'viande vie vieille village ville voisin voisine voisinage yaourt '
              'glycemie couches chaussette vetement vetements linges drap draps '
              'alzheimer psy gastro cardio ortho neuro pneumo addicto dermato '
              'onco soins centre-ville bourg hameau lotissement immeuble allee '
              'avenue boulevard chemin route place square impasse quartier '
              'fondation association entreprise usine magasin ecole college lunette nouveaux '
              'lycee universite faculte tribunal greffe prison caserne '
              'court grand grande belle croix nouveaux '
// Ajout du pilote (décision 315), absents du fichier des noms.
              'appareil arrivee badge classeur compte-rendu courses '
              'deambulatoire document eau evier film formulaire groupe-de- '
              'parole kiosque lavabo lave-linge livre magazine match '
              'materiel milieu ordinateur pilulier plafond planning '
              'portable protocole questionnaire rdv rendez-vous spectacle '
              'tapis telephone transmission week-end')
          .split(' ')
          .toSet();

  /// Verbes qui ont la personne pour destinataire et « du x » pour objet.
  static final RegExp _verbeDAnnonce =
      RegExp(r'^(?:inform|pr[ée]ven|pr[ée]vien|avis|avert|annonc)');

  /// Terminaisons de noms communs abstraits ou de lieu.
  static final RegExp _nomCommun = RegExp(
      r'(?:tion|sion|ment|ité|ance|ence|erie|thèque|logie|ique|oire)s?$');

  /// [mot] peut-il être un patronyme derrière « du, des, de la » ?
  bool _nomPossible(String mot) {
    final nu = _plie(mot);
    final singulier = nu.endsWith('s') ? nu.substring(0, nu.length - 1) : nu;
    bool ecarte(Set<String> liste) =>
        liste.contains(nu) || liste.contains(singulier);
    return nu.length >= 3 &&
        !nu.contains(RegExp("['’]")) &&
        !_outil(mot) &&
        !estMotNeutre(mot) &&
        !_civilites.contains(mot) &&
        !_particulesDeNom.contains(mot) &&
        !_motDeLaPhrase(mot) &&
        !_adjectifs.contains(mot) &&
        !_suffixeParticipe.hasMatch(mot) &&
        !_nomCommun.hasMatch(mot) &&
        !estVerbeConjugue(mot) &&
        !formesVerbales.contains(mot) &&
        !_infinitif(mot) &&
        !ecarte(_motsDeComplement) &&
        !ecarte(_motsApresParticule) &&
        !ecarte(_participes) &&
        !ecarte(_motsDeContacter) &&
        !ecarte(_motsDeContacterHomonymes) &&
        !ecarte(_motsDeDossier) &&
        !ecarte(_complementsSeuls);
  }

  /// P2-1172 : ce qui annonce un nom de naissance ou d'épouse.
  static const Set<String> _annoncesDeNom = {
    'née', 'nee', 'épouse', 'epouse', 'veuve', //
  };

  static const Set<String> _determinantsDAnnonce = {
    'son', 'sa', 'ses', 'mon', 'ma', 'ton', 'ta', 'une', 'notre', 'votre', //
    'leur',
  };

  /// Ce qui suit « née », « épouse » ou « veuve » sans être un nom : état,
  /// présence, lieu, moment. Formes sans accent, liste fermée. Elle ne reprend
  /// pas les listes de « du x » en entier : « petit », « maire » ou « grand »
  /// sont des patronymes courants derrière « née ».
  static final Set<String> _suitesDAnnonce = ('absente presente hospitalisee '
          'informee prevenue rassuree epuisee fatiguee inquiete anxieuse '
          'opposee favorable malade agee seule venue recue souhaite appelle '
          'apporte gere signale coherente cooperante reticente desemparee '
          'soulagee triste calme agressive dit passera reste habite vient '
          'conduit elle-meme actuelle precedente inconsolable isolee joyeuse '
          'recente ancienne mere retraitee autonome depressive entouree '
          'aujourd desormais recemment dernierement jeune suivie vivant '
          'vivante prematuree coiffee aveugle sourde handicapee jumelle '
          'musicienne hors francaise italienne espagnole portugaise '
          'algerienne marocaine tunisienne allemande belge suisse polonaise '
          'quelques deux trois quatre cinq six sept huit neuf dix onze douze '
          'treize quatorze quinze seize vingt trente premier premiere '
          'deuxieme enceinte diabetique alitee demente valide dependante '
          'aidante aidant tutrice curatrice referente contact principale '
          'principal comprise incluse egalement actuellement toujours '
          'parfois souvent modele exemplaire courageuse discrete civile '
          'guerre pension prematurement presque environ officiellement '
          'juste ainsi alors encore deja ensuite puis enfin parents pere '
          'fille fils enfant enfants famille mari epoux conjoint lui eux '
          'elle moi toi soi cela ceci celui celle ici la-bas loin pres '
          'quelqu chaque plusieurs aucun aucune certains certaines '
          'decedee decede disparue mourante partie sortie revenue entree '
          'devenue tenue connue inconnue attendue entendue vue revue '
          'maintenant tard tot longtemps jamais surtout plutot vraiment '
          'assez fort peu beaucoup trop tellement si tres fois suite cause '
          'infirmiere medecin psychologue assistante auxiliaire employee '
          'noire grise verte bleue rouge jaune blanche claire vive pale '
          'agricultrice commercante enseignante secretaire ouvriere cadre '
          'parmi personne')
      .split(' ')
      .toSet();

  /// Terminaisons d'adjectif qui ne finissent presque jamais un patronyme.
  /// Pas « -ent » ni « -ant » (Laurent, Durant).
  static final RegExp _suffixeDAdjectif =
      RegExp(r'(?:euses?|ibles?|ables?|iques?|ives?)$');

  bool _nomApresAnnonce(String mot) {
    final nu = _plie(mot);
    return nu.length >= 3 &&
        !nu.contains(RegExp("^[dl]['’]h?[aeiouy]")) &&
        !_outil(mot) &&
        !estMotNeutre(mot) &&
        !_civilites.contains(mot) &&
        !_particulesDeNom.contains(mot) &&
        !_motDeLaPhrase(mot) &&
        !_adjectifs.contains(mot) &&
        !_suffixeParticipe.hasMatch(mot) &&
        !_suffixeDAdjectif.hasMatch(mot) &&
        !estVerbeConjugue(mot) &&
        !formesVerbales.contains(mot) &&
        !estMotCourant(nu) &&
        !_suitesDAnnonce.contains(nu) &&
        !_verbesApresPronom.contains(nu) &&
        !_annoncesDeNom.contains(mot) &&
        !_motsDeDossier.contains(nu);
  }

  /// Bornes du nom qui suit l'annonce au mot [i], ou `null` (P2-1172).
  ({int debut, int fin})? _nomAnnonce(List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    final annonce = mots[i].group(0)!.replaceFirst(RegExp(r"^l['’]"), '');
    if (!_annoncesDeNom.contains(annonce) || !contigu(i, i + 1)) {
      return null;
    }
    // « son épouse inquiète », « une veuve courageuse » : derrière un possessif
    // ou « une », « épouse » et « veuve » désignent la personne même, et la
    // suite la décrit. « née » n'est pas concerné.
    if (annonce != 'née' &&
        annonce != 'nee' &&
        i > 0 &&
        contigu(i - 1, i) &&
        _determinantsDAnnonce.contains(mots[i - 1].group(0))) {
      return null;
    }
    var k = i + 1;
    while (k < i + 3 &&
        _particulesDeNom.contains(mots[k].group(0)) &&
        contigu(k, k + 1)) {
      k++;
    }
    final mot = mots[k].group(0)!;
    // Derrière une particule (« épouse le quorvaux »), la lecture stricte de
    // « du x » : « née la veille », « épouse le projet » restent lisibles.
    if (!_nomApresAnnonce(mot) || (k > i + 1 && !_nomPossible(mot))) {
      return null;
    }
    var fin = k;
    // « veuve josette quorvaux » : le nom suit le prénom.
    if (_prenom(mot) &&
        contigu(k, k + 1) &&
        _nomApresAnnonce(mots[k + 1].group(0)!)) {
      fin++;
    }
    return (debut: i + 1, fin: fin);
  }

  /// P2-1173 : ce qui annonce le nom d'une famille. « famille » seul, ou
  /// derrière « les » pour les autres.
  static const Set<String> _annoncesDeFamille = {
    'époux', 'epoux', 'enfants', 'consorts', //
  };

  /// Ce qui suit « la famille », « les époux » ou « les enfants » sans être un
  /// nom, en plus des listes de « du x ». Écrite d'après la langue, sans
  /// accent.
  static final Set<String> _suitesDeFamille = ('proche inquiete inquiet '
          'presente present absente absent informee informe prevenue prevenu '
          'rassuree soulagee opposee favorable mecontente mecontent satisfaite '
          'satisfait cooperante aidante eloignee unie uni desunis divorce '
          'separe marie retraite age jeune mineur majeur scolarise place adopte '
          'adulte petit grand autre seul inquiets heberge suivi pris reuni venu '
          'parti arrive appellent viennent jouent mangent pleurent crient '
          'courent aiment veulent peuvent doivent sont ont nombreuse recomposee '
          'monoparentale soudee elargie disponible indisponible joignable '
          'injoignable concernee principale aujourd toujours souvent parfois '
          'desormais actuellement recemment deja encore bientot ainsi alors '
          'ensuite puis enfin vraiment assez peu beaucoup trop seulement '
          'surtout sinon cependant pourtant quand comme car donc aussi meme '
          'lui eux elle leur ses ces recue contactee rencontree accompagnee '
          'associee impliquee entiere origine accueil visite attente charge '
          'presents absents faim')
      .split(' ')
      .toSet();

  bool _nomDeFamille(String mot) {
    final nu = _plie(mot);
    final singulier = nu.endsWith('s') ? nu.substring(0, nu.length - 1) : nu;
    return _nomPossible(mot) &&
        !RegExp(r'(?:euses?|ibles?|ables?|iques?|ives?|ifs)$').hasMatch(mot) &&
        !estMotCourant(nu) &&
        !_suitesDeFamille.contains(nu) &&
        !_suitesDeFamille.contains(singulier) &&
        !_annoncesDeFamille.contains(mot) &&
        mot != 'famille' &&
        mot != 'couple';
  }

  /// Bornes du nom qui suit l'annonce de famille au mot [i], ou `null`.
  ({int debut, int fin})? _nomDeLaFamille(List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    final annonce = mots[i].group(0)!;
    final pluriel = i > 0 &&
        const {'les', 'des', 'aux', 'ces'}.contains(mots[i - 1].group(0)) &&
        contigu(i - 1, i);
    if (!(annonce == 'famille' ||
            annonce == 'couple' ||
            annonce == 'consorts' ||
            (pluriel && _annoncesDeFamille.contains(annonce))) ||
        !contigu(i, i + 1)) {
      return null;
    }
    var k = i + 1;
    while (k < i + 3 &&
        _particulesDeNom.contains(mots[k].group(0)) &&
        contigu(k, k + 1)) {
      k++;
    }
    if (!_nomDeFamille(mots[k].group(0)!)) return null;
    return (debut: i + 1, fin: k);
  }

  /// P2-1231 : rôles d'employeur, d'école et de commerce (formes sans accent).
  static const Set<String> _rolesDeCasse = {
    'salarie', 'salariee', 'stagiaire', 'eleve', 'client', 'cliente', //
  };

  /// Terminaisons d'adjectif qui ne finissent presque jamais un patronyme.
  static final RegExp _adjectifDeRole =
      RegExp(r'(?:euses?|ibles?|ables?|iques?|ives?|ifs)$');

  bool _nomApresRole(String mot) =>
      mot.length >= 3 &&
      !mot.contains(RegExp("^[dl]['’]h?[aeiouy]")) &&
      !_outil(mot) &&
      !estMotNeutre(mot) &&
      !_civilites.contains(mot) &&
      !_particulesDeNom.contains(mot) &&
      !_rolesDeCasse.contains(_plie(mot)) &&
      !_motDeLaPhrase(mot) &&
      !_adjectifs.contains(mot) &&
      !_suffixeParticipe.hasMatch(mot) &&
      !_adjectifDeRole.hasMatch(mot) &&
      !estVerbeConjugue(mot) &&
      !formesVerbales.contains(mot) &&
      !estMotCourant(_plie(mot)) &&
      !MetierPatronymeDetector.estOrdinaireDerriereRole(mot);

  /// Bornes du nom qui suit le rôle au mot [i], ou `null` (P2-1231).
  ({int debut, int fin})? _nomDerriereRole(List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    final role = mots[i].group(0)!.replaceFirst(RegExp(r"^l['’]"), '');
    if (!_rolesDeCasse.contains(_plie(role)) || !contigu(i, i + 1)) return null;
    var k = i + 1;
    while (k < i + 3 &&
        _particulesDeNom.contains(mots[k].group(0)) &&
        contigu(k, k + 1)) {
      k++;
    }
    final mot = mots[k].group(0)!;
    // Derrière une particule (« le stagiaire de quorvaux »), la lecture stricte
    // de « du x » : « le client de la banque » reste lisible.
    if (!_nomApresRole(mot) || (k > i + 1 && !_nomPossible(mot))) return null;
    var fin = k;
    if (_prenom(mot) &&
        contigu(k, k + 1) &&
        _nomApresRole(mots[k + 1].group(0)!)) {
      fin++;
    }
    return (debut: i + 1, fin: fin);
  }

  /// Indice du nom derrière « du », « des » ou « de la » ouvert au mot [p].
  int? _nomDerriereDu(List<RegExpMatch> mots, int p,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    final particule = mots[p].group(0);
    var k = p + 1;
    if (particule == 'de') {
      if (k >= mots.length || mots[k].group(0) != 'la' || !contigu(p, k)) {
        return null;
      }
      k++;
    } else if (particule != 'du' && particule != 'des') {
      return null;
    }
    if (!contigu(k - 1, k) || !_nomPossible(mots[k].group(0)!)) return null;
    return k;
  }

  static final RegExp _signeColleDevant =
      RegExp(r'[\p{N}./@_\\-]$', unicode: true);

  /// Un chiffre précède-t-il [fin], à des blancs près ? Lu à rebours : le coût
  /// ne dépend pas de la longueur du texte (P2-1406).
  static bool _chiffreAvant(String text, int fin) {
    var j = fin;
    while (j > 0 && ' \t\u00A0\u202F'.contains(text[j - 1])) {
      j--;
    }
    if (j == 0) return false;
    final c = text.codeUnitAt(j - 1);
    return c >= 0x30 && c <= 0x39;
  }

  /// Indice du nom que la civilité [i] introduit sans le blanc attendu, ou
  /// `null` (P2-1146). [entreSignes] : le masque ne prend que le nom, pour ne
  /// pas couper la paire de guillemets.
  ({int nom, bool entreSignes})? _nomColle(
      String original, String text, List<RegExpMatch> mots, int i) {
    final civilite = mots[i].group(0)!;
    final signes =
        _civilites.contains(civilite) && civilite != 'me' && civilite != 'prof';
    if (!signes && civilite != 'mr') return null;
    // « 3m.x » : des mètres ; « www.dr.x », « a_m.x » : une adresse, un nom de
    // fichier. Seul le dernier caractère compte (deux unités pour un caractère
    // hors du plan de base) : relire tout ce qui précède rendait le détecteur
    // quadratique sur une suite d'initiales (P2-1406).
    final debut = mots[i].start;
    if (_signeColleDevant
        .hasMatch(text.substring(debut < 2 ? 0 : debut - 2, debut))) {
      return null;
    }
    // « à 5 m.environ » : des mètres ; « Ch 12 M.x » : la civilité.
    if (civilite == 'm' &&
        original[debut] != 'M' &&
        _chiffreAvant(text, debut)) {
      return null;
    }
    final entre = text.substring(mots[i].end, mots[i + 1].start);
    final entreSignes = _signeOuvrant.hasMatch(entre);
    final colle = entre == '.' && _civilitesCollees.contains(civilite);
    final k = i + 1;
    if (civilite == 'mr' && _pointEtBlancs.hasMatch(entre)) {
      // « mr le x » : la particule se lit comme derrière « m. ».
      if (_particulesDeNom.contains(mots[k].group(0))) {
        final n = _nomDerriereParticule(text, mots, i, (a, b,
            {bool pointAdmis = false}) {
          if (b >= mots.length) return false;
          var e = text.substring(mots[a].end, mots[b].start);
          if (a == i && e.startsWith('.')) e = e.substring(1);
          return _blancs.hasMatch(e);
        });
        return n == null ? null : (nom: n, entreSignes: false);
      }
    } else if (!colle && !(entreSignes && (signes || civilite == 'mr'))) {
      return null;
    }
    final mot = mots[k].group(0)!;
    final nu = _plie(mot);
    if (mot.length < 2 ||
        _outil(mot) ||
        _civilites.contains(mot) ||
        _motDeLaPhrase(mot)) {
      return null;
    }
    // « mr hier » se lit comme « m. hier » ; collé ou entre signes, le mot doit
    // en plus ressembler à un nom (« m.pdf », « mme «absente» »).
    if ((colle || entreSignes) &&
        (mot.length < 3 ||
            estMotNeutre(mot) ||
            // Pas la terminaison « -aux » : elle écarterait « quorvaux ».
            _adjectifs.contains(mot) ||
            _suffixeParticipe.hasMatch(mot) ||
            estVerbeConjugue(mot) ||
            formesVerbales.contains(mot) ||
            _extensions.contains(nu) ||
            _motsApresParticule.contains(nu) ||
            _motsDeDossier.contains(nu) ||
            _complementsSeuls.contains(nu))) {
      return null;
    }
    // « m.quorvaux@… », « dr.quorvaux.fr » : une adresse.
    if (colle &&
        RegExp(r'^(?:@|\.\p{Ll})', unicode: true)
            .hasMatch(text.substring(mots[k].end))) {
      return null;
    }
    return (nom: k, entreSignes: entreSignes);
  }

  /// « m.pdf », « dr.doc » : un nom de fichier.
  static const Set<String> _extensions = {
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'csv', 'txt', 'jpg', 'png', //
  };

  /// Mots qui introduisent une personne juste avant son nom (P2-139).
  static const Set<String> _indicesPersonne = {
    'par', 'avec', 'chez', 'pour', 'contacter', 'appeler', 'rappeler', //
    'voir', 'prévenir', 'informer', 'référent', 'référente', //
  };

  /// Mots après lesquels « me » ne peut pas être le pronom (P2-676) : « avec
  /// moi », « chez moi », « par moi » prennent « moi », jamais « me ».
  static const Set<String> _avantMeSansPronom = {'avec', 'chez', 'par'};

  /// Infinitifs courants derrière « me » (« de me voir », « de me rappeler ») :
  /// le pronom, jamais un nom (P2-676).
  static const Set<String> _infinitifsApresMe = {
    'voir', 'dire', 'rappeler', 'contacter', 'appeler', 'joindre', 'rendre', //
    'donner', 'parler', 'recevoir', 'envoyer', 'répondre', 'prévenir', //
    'informer', 'aider', 'laisser', 'faire', 'transmettre', 'passer', //
    'écrire', 'demander', 'confirmer', 'montrer', 'expliquer', 'tenir', //
  };

  /// Noms de contact qui, suivis de « de », introduisent une personne et non
  /// un infinitif (« visite de me vasseur », P2-676).
  static const Set<String> _contactAvantDe = {
    'visite', 'dossier', 'demande', 'entretien', 'rendez-vous', 'courrier', //
    'appel', 'message', 'bilan', 'suivi', //
  };

  /// Débuts de phrase qui annoncent une personne, sans civilité (P2-675, famille
  /// F5 de P2-660) : les trois contextes que `NameDetector.homonymesEcartes`
  /// lit déjà pour les noms en minuscules (P2-315). Mesure : « le dossier de
  /// yaroslav vasseur est incomplet » fuyait à 4,5 % des documents du corpus
  /// adversarial en minuscules, en capitales et en casse de phrase, parce que
  /// ni le prénom ni le patronyme n'étaient connus et qu'aucune capitale ne
  /// désignait le nom.
  static const List<List<String>> _contextesDeNom = [
    ['dossier', 'de'],
    ['à', 'la', 'demande', 'de'],
    ['entretien', 'avec'],
  ];

  /// Verbe qui introduit une personne (P2-835, famille F3 de P2-793) :
  /// « contacter vasseur perrot » restait en clair à 4,0 % des documents des
  /// corpus adversariaux en minuscules, en capitales et en casse de phrase.
  /// Lu **seulement** par la règle à deux mots de [detect], jamais par celle du
  /// mot seul (« contacter » + un mot est le plus souvent un service). Suivi
  /// d'un titre de fonction (tuteur, notaire…), le nom commence au mot d'après :
  /// « contacter tuteur vasseur perrot » (le titre reste en clair).
  static const List<List<String>> _verbesDeNom = [
    ['contacter'],
    ['contacter', 'tuteur'],
    ['contacter', 'curateur'],
    ['contacter', 'notaire'],
    ['contacter', 'avocat'],
    ['contacter', 'médecin'],
    ['contacter', 'medecin'],
    ['contacter', 'juge'],
  ];

  /// Mots d'usage (services, fonctions, lieux, qualificatifs) que l'on
  /// « contacte » sans que ce soit une personne, **sans aucun équivalent dans le
  /// fichier INSEE des noms** (formes sans accent, comparées à `_plie`). Un seul
  /// de ces mots dans la paire suffit à écarter la règle des [_verbesDeNom] :
  /// aucun nom de personne ne le porte, donc « contacter secrétariat vasseur »
  /// n'est pas un nom à deux mots. Liste fermée écrite d'après la langue, pas
  /// tirée d'un corpus de mesure ; `test/nom_derriere_contacter_test.dart`
  /// vérifie qu'aucun mot n'est un patronyme INSEE. Elle ne retire rien au
  /// masquage d'avant la règle (décision 136).
  static const Set<String> _motsDeContacter = {
    // Sigles d'organismes et de services (sans équivalent dans le fichier INSEE).
    'cnil',
    'dsi',
    'samu',
    'hdj',
    'ddcs',
    'ime',
    'sessad',
    'urssaf',
    'insee',
    'chru',
    'sdis',
    'drh',
    'dpo',
    'rgpd',
    'cse',
    'udaf',
    'ase',
    'pmi',
    'dgfip',
    'dreets',
    'ddets',
    'agefiph',
    'apa',
    'pch',
    'aah',
    'cdc',
    'ssiad',
    'smti',
    'cpts',
    'ght',
    'aphp',
    'ugecam',
    'mgen',
    'carsat',
    'cram',
    'cnav',
    'accueil', 'administratif', 'administrative', 'adultes', 'agence', //
    'aile', 'alimentaire', 'ambulance', 'annexe', 'application', 'archives', //
    'assistant', 'assistante', 'association', 'assurance', 'astreinte', //
    'atelier', 'banque', 'batiment', 'benevole', 'blanchisserie', //
    'boulangerie', 'cabinet', 'cantine', 'cardiologie', 'cellule', //
    'central', 'centrale', 'centre', 'clinique', 'comptabilite', //
    'consultations', 'conventionne', 'coordination', 'courriel', 'couverte', //
    'crise', 'curatelle', 'curateur', 'dentiste', 'departement', //
    'departementaux', 'dieteticienne', 'directe', 'direction', 'educateur', //
    'educatrice', 'ehpad', 'emploi', 'enfants', 'entree', 'entretien', //
    'ergotherapeute', 'ergotherapie', 'etage', 'europeen', 'europeenne', //
    'externe', 'externes', 'federal', 'federale', 'fournisseur', 'garage', //
    'gestion', 'hebdomadaire', 'hospitaliere', 'hygiene', 'infirmerie', //
    'informatique', 'interne', 'kinesitherapeute', 'kinesitherapie', //
    'laboratoire', 'lingerie', 'locaux', 'logiciel', 'logistique', //
    'magasin', 'maintenance', 'materiel', 'maternite', 'mediatheque', //
    'medical', 'medicale', 'mobile', 'municipal', 'municipale', 'mutuelle', //
    'national', 'nationale', 'neurologie', 'nuit', 'numerique', //
    'ophtalmologue', 'orthophoniste', 'parents', 'partagee', 'patients', //
    'pediatrie', 'permanence', 'personnel', 'pharmacie', 'pharmacien', //
    'pharmacienne', 'pilotage', 'piscine', 'plateforme', 'pole', 'portable', //
    'postale', 'prefecture', 'prestataire', 'privee', 'proche', //
    'psychiatre', 'psychologique', 'psychomotricien', 'quotidien', //
    'radiologie', 'reanimation', 'regional', 'regionale', 'reseau', //
    'residence', 'residents', 'responsable', 'restauration', 'reunion', //
    'scolaire', 'secretariat', 'securite', 'siege', 'site', 'standard', //
    'standardiste', 'support', 'syndic', 'systeme', 'technique', //
    'telephone', 'telephonique', 'traitant', 'transport', 'tribunal', //
    'tutelle', 'tuteur', 'unite', 'urgence', 'usagers', //
  };

  /// Mots d'usage qui sont **aussi** des patronymes du fichier INSEE (« maison »,
  /// « garde », « salle », « centre ») : un seul ne suffit pas à écarter la
  /// règle (« contacter garde perrot » peut être un nom), il en faut **deux**
  /// dans la paire, de cette liste ou de [_motsDeContacter] (« salle commune »,
  /// « centre médical »). Le coût est un sur-masquage assumé (principe 0) :
  /// « contacter salle perrot » est masqué.
  static const Set<String> _motsDeContacterHomonymes = {
    'esat', //
    'annuel', 'avocat', 'bains', 'bloc', 'bourg', 'bureau', 'commune', //
    'courrier', 'cuisine', 'equipe', 'fixe', 'foyer', 'garde', 'gare', //
    'general', 'generale', 'greffe', 'guichet', 'hopital', 'hospitalier', //
    'jardin', 'juge', 'liberal', 'liberale', 'ligne', 'mail', 'mairie', //
    'maison', 'medecin', 'medico', 'notaire', 'partage', 'plateau', //
    'presse', 'prive', 'qualite', 'salle', 'taxi', 'terrain', 'tutelaire', //
    'unique', 'ville', 'voisin', 'voisine', //
  };

  /// Titres de fonction que [_verbesDeNom] lit avec le nom qui les suit
  /// (« contacter tuteur vasseur perrot ») : la règle ne prend jamais la paire
  /// « titre + mot », le nom commence au mot d'après.
  static const Set<String> _titresDeFonction = {
    'tuteur', 'curateur', 'notaire', 'avocat', 'medecin', 'juge', //
  };

  /// Pour le test de critère INSEE de P2-835 : mots d'usage sans homonyme.
  static Set<String> get motsDeContacterSansHomonyme => _motsDeContacter;

  /// Pour le test de P2-835 : mots d'usage qui sont aussi des patronymes.
  static Set<String> get motsDeContacterHomonymes => _motsDeContacterHomonymes;

  /// Communes dont le nom tient en un mot, clés du référentiel public (capitales
  /// sans accent). Construit une fois, à la première lecture.
  static final Set<String> _communesUnMot = {
    for (final bloc in communesParDepartement.values)
      for (final nom in bloc.split('\n'))
        if (nom.isNotEmpty && !nom.contains(' ')) nom,
  };

  static final RegExp _voyelle = RegExp(r'[aeiouyàâäéèêëîïôöùûüÿœæ]');

  /// La paire derrière un verbe de [_verbesDeNom] n'est pas un nom : un mot
  /// sans voyelle (sigle : « bfc », « hdj »), un mot d'usage sans homonyme dans
  /// le fichier des noms, ou deux mots d'usage dont un homonyme.
  static bool _usageDerriereVerbe(String a, String b) {
    final pa = _plie(a), pb = _plie(b);
    if (_titresDeFonction.contains(pa)) return true;
    if (!_voyelle.hasMatch(a) || !_voyelle.hasMatch(b)) return true;
    if (_motsDeContacter.contains(pa) || _motsDeContacter.contains(pb)) {
      return true;
    }
    final usageA =
        _motsDeContacterHomonymes.contains(pa) || _motsDeContacter.contains(pa);
    final usageB =
        _motsDeContacterHomonymes.contains(pb) || _motsDeContacter.contains(pb);
    if (usageA && usageB) return true;
    // « belfort gare », « ornans bourg » : une commune suivie d'un mot de lieu
    // d'usage (la gare, le bourg, les bains) n'est pas un nom de personne. Le
    // mot de lieu doit être un mot d'usage connu : « perrot gare » reste masqué
    // si « perrot » n'est pas une commune.
    return usageB && _communesUnMot.contains(pa.toUpperCase());
  }

  /// Mots qui, dans l'une des deux places derrière un contexte de
  /// [_contextesDeNom], font de la paire un complément de dossier et non un nom
  /// (formes sans accent, comparées à `_plie`) : compléments courants (« dossier
  /// de soins infirmiers », « à la demande de famille proche »), mots d'usage
  /// d'un dossier (candidature, subvention, prise en charge), jours et mois,
  /// sigles d'organismes, étiquettes de formulaire suivies de leur donnée (« tel
  /// portable 06… », « code postal 25000 ») et qualificatifs de lieu (« besançon
  /// nord »). Sans eux, la règle masquerait chaque dossier d'un texte sans
  /// capitale (faux positifs mesurés par la sonde de #1109 : jusqu'à 90 % sur
  /// les sigles). Cette liste **ne retire rien** au masquage d'avant la règle :
  /// elle borne seulement ce que la règle ajoute, donc aucun patronyme du
  /// fichier INSEE n'est démasqué (décision 136) même quand le mot en est un
  /// (« mars », « tel », « patient »).
  static const Set<String> _motsDeDossier = {
    'soins', 'sortie', 'admission', 'suivi', 'transfert', 'liaison', //
    'medecine', 'chirurgie', 'psychiatrie', 'geriatrie', 'famille', //
    'synthese', 'consultation', 'hospitalisation', 'urgences', //
    // Mots d'usage d'un dossier.
    'candidature', 'stage', 'subvention', 'annuelle', 'financement', //
    'region', 'prise', 'charge', 'retraite', 'complementaire', 'complet', //
    'complete', 'retenue', 'anonyme', 'patient', 'service', 'juridique', //
    'social', 'sociale', 'departemental', 'departementale', 'conseil', //
    'cadre', 'superieur', 'superieure', 'referent', 'referente', //
    'coordinatrice', 'coordinateur', 'psychologue', 'infirmiere', //
    'infirmier', 'tutelles', 'mensuel', 'mensuelle', 'primaire', //
    'adulte', 'local', 'locale', 'prochain', 'prochaine', 'dernier', //
    'derniere', //
    // Jours et mois.
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', //
    'dimanche', 'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', //
    'juillet', 'aout', 'septembre', 'octobre', 'novembre', 'decembre', //
    'matin', 'soir', 'apres', 'midi', //
    // Sigles d'organismes.
    'mdph', 'caf', 'rsa', 'cpam', 'cmp', 'cmpp', 'spip', 'ars', 'ccas', //
    'esat', 'ime', 'sessad', 'udaf', 'pmi', 'aah', 'apa', 'cdapph', //
    // Étiquettes de formulaire.
    'tel', 'telephone', 'portable', 'fixe', 'code', 'postal', 'date', //
    'naissance', 'adresse', 'mail', 'email', 'courriel', 'nir', 'nom', //
    'prenom', 'numero', 'ville', 'rue', 'iban', 'rpps', 'finess', //
    // Qualificatifs de lieu.
    'nord', 'sud', 'est', 'ouest', 'centre', 'agglomeration', 'mairie', //
    'canton', 'thermes', //
  };

  /// Compléments courants d'un dossier, écartés **seulement** par la règle du
  /// mot seul (P2-799) : sans eux, « dossier de bilan » serait masqué. Liste à
  /// part de [_motsDeDossier] pour ne rien retirer à la règle à deux mots
  /// (« dossier de bilan dupont » garde ses deux masques). Formes sans accent.
  static const Set<String> _complementsSeuls = {
    'bilan', 'mesure', 'travail', 'annuel', 'accueil', 'formation', //
    'inscription', 'partenariat', 'projet', 'recours', 'reorientation', //
    'reunion', 'signalement', 'evaluation', 'presse', 'demande', //
    'orientation', 'qualite', 'securite', 'retard', 'controle', 'travaux', //
    'urgence', 'succes', 'rentree', //
  };

  /// Qualificatifs de lieu (formes sans accent) : « besançon nord » est un lieu
  /// et non un nom. « est » n'en fait pas partie ici : derrière un mot seul,
  /// c'est le verbe (« dossier de rousseau est incomplet »).
  static const Set<String> _lieuxQualifies = {
    'nord', 'sud', 'ouest', 'centre', 'agglomeration', 'mairie', 'canton', //
    'thermes', //
  };

  /// Le mot est-il écrit sans capitale dans [original], ou le texte entier
  /// est-il en capitales (la casse n'y distingue rien) ? Un mot à capitale dans
  /// un texte en casse de phrase (« Le dossier de URSSAF », « de PRADO ») est
  /// l'affaire de `NameDetector`, qui écarte exprès organismes et sigles.
  static bool _ecritSansCapitale(
      String original, RegExpMatch mot, CasseTexte casse) {
    if (casse == CasseTexte.capitales) return true;
    final v = original.substring(mot.start, mot.end);
    return v == v.toLowerCase();
  }

  /// Le mot seul d'indice [i] est-il le début d'un groupe plus long que la règle
  /// du mot seul ne doit pas couper ? Un prénom connu suivi d'un mot de nom
  /// (« tuteur julien chevrier » : le nom entier ou rien, décision 159) ou un
  /// qualificatif de lieu (« besançon nord », « gray canton »).
  static bool _devantNomOuLieu(List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    if (i + 1 >= mots.length || !contigu(i, i + 1)) return false;
    return _prenomOuvreLeNom(mots, i + 1, contigu) ||
        _lieuxQualifies.contains(_plie(mots[i + 1].group(0)!));
  }

  /// Prénoms du gazetteer qui sont aussi des mots courants (P2-124, corpus
  /// témoin `generate_corpus_faux_amis_prenoms.py`). Seuls, suivis d'un
  /// adjectif ou d'un participe, ils ne sont pas masqués. Formes sans
  /// accents, comme le gazetteer.
  static const Set<String> _fauxAmis = {
    'aimee', 'ambre', 'aurore', 'blanche', 'capucine', 'celeste', 'claire', //
    'constance', 'fleur', 'hortense', 'iris', 'marguerite', 'marine', //
    'noel', 'pierre', 'rose', 'victoire', 'violette', //
  };

  /// Lecture seule de [_fauxAmis], pour le signalement des homonymes écartés
  /// (P2-318, `NameDetector.homonymesEcartes`) : un faux ami de prénom écrit en
  /// minuscules (« iris sans particularité ») est un nom commun, pas un prénom.
  static Set<String> get fauxAmisDePrenoms => _fauxAmis;

  /// Terminaisons d'adjectif ou de participe qui ne finissent presque jamais
  /// un patronyme. « -al » n'y est pas (Duval, Laval), « -ale » si ; « -eux »
  /// non plus (Mérieux : mesure P2-124 sur le corpus adversarial).
  static final RegExp _suffixeQualificatif =
      RegExp(r'(?:ée|ées|é|és|ante?s?|ive|ives|ifs?|inte|intes|ale|ales|aux)$');

  /// Adjectifs courts de couleur ou d'état, sans terminaison reconnaissable.
  static const Set<String> _adjectifs = {
    'pâle', 'vif', 'vive', 'clair', 'claire', 'foncé', 'sombre', 'net', //
    'nette', 'sèche', 'sec', 'blanc', 'noir', 'rouge', 'vert', 'bleu', //
    'jaune', 'gris', 'grise', 'beige', 'fine', 'fin', 'pur', 'pure', //
  };

  static bool _qualificatif(String mot) =>
      _adjectifs.contains(mot) || _suffixeQualificatif.hasMatch(mot);

  /// Un mot seul derrière « dossier de » n'est écarté comme qualificatif que
  /// s'il est un adjectif de la liste ou un participe : la terminaison « -aux »,
  /// « -ive », « -ale » écartait des patronymes inventés (« tardivaux »,
  /// « seive », « kersale », P2-799). Un verbe conjugué ne l'écarte pas non
  /// plus : juste derrière « de », il n'y a pas de verbe, et « trouve » est un
  /// patronyme du fichier INSEE.
  static final RegExp _suffixeParticipe =
      RegExp(r'(?:ée|ées|é|és|ante?s?|inte|intes)$');

  static bool _motPleinSeul(String mot) =>
      mot.length > 1 &&
      !_outil(mot) &&
      !estMotNeutre(mot) &&
      !_civilites.contains(mot) &&
      !_adjectifs.contains(mot) &&
      !_suffixeParticipe.hasMatch(mot);

  static String _plie(String mot) =>
      mot.split('').map((c) => _accents[c] ?? c).join();

  /// Texte analysé, en minuscules. Les textes sans majuscule, en casse de
  /// phrase (P2-138, voir `casse.dart`) ou sans minuscule (P2-123 :
  /// « M. JULIEN CHEVRIER » fuyait à 35,6 %, mesure P2-121) sont les siens.
  ///
  /// P2-337 : en **casse ordinaire** aussi. Un mot à capitale hors début de
  /// phrase (« à Dijon », « au Centre hospitalier ») fait rendre `ordinaire` à
  /// `casseDuTexte` ; `NameDetector` cherche des noms à capitale et un nom écrit
  /// en minuscules restait entièrement en clair, sans avertissement (P2-334 :
  /// 100 % de fuite sur ces formes, règle 4). Dans ce cas seuls sont **gardés**
  /// les noms écrits entièrement en minuscules ([_enMinuscules]) : un nom
  /// qui porte une capitale reste à `NameDetector`, comme avant, sans doublon
  /// ni bornes concurrentes (le prototype de P2-334, qui gardait tout, faisait
  /// passer le F1 strict des noms du corpus flou adversarial de 72,3 à
  /// 61,2 %). Même longueur exigée : les positions valent pour l'original.
  static String? _base(String text) => switch (casseDuTexte(text)) {
        CasseTexte.ordinaire ||
        CasseTexte.minuscules ||
        CasseTexte.capitales =>
          enMinuscules(text),
      };

  static final RegExp _debutCivilite = RegExp(
      // « M.x » : le point suffit, sans blanc (P2-1146).
      r'^(\p{L}+)(?:\.[ \t\u00A0\u202F]*|[ \t\u00A0\u202F]+)',
      unicode: true);
  static final RegExp _motLettres = RegExp(r"\p{L}[\p{L}'’-]*", unicode: true);

  /// Capitale qui n'est pas collée à une apostrophe : une capitale après une
  /// élision (« jusqu'Atelier ») est celle du mot, pas celle du nom. Même
  /// lecture que `casseDuTexte` (P2-333) ; pour ce détecteur « jusqu'atelier »
  /// est un seul mot (l'apostrophe en fait partie), que le nom peut absorber.
  static final RegExp _capitaleDeNom =
      RegExp(r"(?<!['’])\p{Lu}", unicode: true);

  /// Ce qu'un nom écrit en minuscules garde en casse ordinaire (P2-337), ou
  /// `null` s'il est laissé à `NameDetector`.
  ///
  /// Une civilité ou un titre en tête (« Dr julien chevrier ») est écarté du
  /// test : il porte sa capitale dans un texte soigné, ce n'est pas lui qui
  /// ferait un nom capitalisé. Pour les mots du nom qui suivent :
  /// - aucune capitale : l'entité est gardée telle quelle ;
  /// - une capitale sur le **premier ou le deuxième** mot (« Julien chevrier »,
  ///   « julien Chevrier ») : laissé à `NameDetector`, rien n'est gardé ici
  ///   (pas de doublon, pas de bornes concurrentes). Garder « julien
  ///   Chevrier » entier (essai de P2-337) masquait « habite Saint-Martin »
  ///   (lu comme nom + prénom : 13 documents sur 400 du corpus QI
  ///   adversarial, commune cachée au score de ré-identification) et « Suivi :
  ///   51943 a. Rapport » (7 sur 31 200, corpus « mots neutres »). Le prénom
  ///   en minuscules suivi d'un patronyme capitalisé reste donc en clair,
  ///   comme sur `main` (`LIMITES.md` § 5.2.4) ;
  /// - une capitale plus loin (« sofia benali Établissement ») : le détecteur a
  ///   prolongé le nom sur un mot voisin ; l'entité est **tronquée** devant ce
  ///   mot, qui reste en clair. Rejeter l'entité entière laissait le nom en
  ///   clair, sans avertissement (mesure P2-332, groupe « témoin »).
  static DetectedEntity? _enMinuscules(DetectedEntity e) {
    final valeur = e.value;
    final debut = _debutCivilite.firstMatch(valeur);
    final depart = debut != null &&
            _civilitesCollees
                .union(_civilites)
                .contains(debut.group(1)!.toLowerCase())
        ? debut.end
        : 0;
    final mots = _motLettres.allMatches(valeur, depart).toList();
    for (var i = 0; i < mots.length; i++) {
      if (!_capitaleDeNom.hasMatch(mots[i].group(0)!)) continue;
      if (i < 2) return null;
      final fin = mots[i - 1].end;
      return DetectedEntity(
        type: e.type,
        start: e.start,
        end: e.start + fin,
        value: valeur.substring(0, fin),
        confidence: e.confidence,
      );
    }
    return e;
  }

  /// Le mot d'indice [i] suit-il l'un des [_contextesDeNom], mots contigus ?
  ///
  /// [elision] : accepte aussi un contexte dont le premier mot porte une
  /// élision (« l'entretien avec »). Réservé à la règle du mot seul : les règles
  /// à deux mots et « prénom + mot » restent exactement comme avant P2-799,
  /// sinon elles prenaient « nom + mot suivant » et cassaient le masque que
  /// la base posait sur le reste du nom ou sur l'établissement (sonde, décision
  /// 212 : « l'entretien avec ferrandou clinique mirabeau »).
  static bool _apresContexteDeNom(List<RegExpMatch> mots, int i,
      bool Function(int, int, {bool pointAdmis}) contigu,
      {bool elision = false, List<List<String>> contextes = _contextesDeNom}) {
    for (final contexte in contextes) {
      final n = contexte.length;
      if (i < n) continue;
      var ok = contigu(i - 1, i);
      for (var k = 0; ok && k < n; k++) {
        // P2-799 : le premier mot du contexte peut porter une élision
        // (« l'entretien avec », « d'entretien avec ») : `_mot` en fait un seul
        // jeton, et sans cela « suite à l'entretien avec kerlo » n'était pas
        // reconnu (7 / 397 documents en clair, dossiers en capitales).
        final lu = mots[i - n + k].group(0)!;
        ok = (lu == contexte[k] ||
                (elision &&
                    k == 0 &&
                    (lu.endsWith("'${contexte[k]}") ||
                        lu.endsWith('’${contexte[k]}')))) &&
            (k == 0 || contigu(i - n + k - 1, i - n + k));
      }
      if (ok) return true;
    }
    return false;
  }

  /// Le mot d'indice [j] est-il un prénom connu suivi, contigu, d'un mot de
  /// nom (ni mot outil ni civilité) ? C'est la condition de la règle « prénom +
  /// mot » de [detect] : elle lira ce couple à son tour (P2-675).
  static bool _prenomOuvreLeNom(List<RegExpMatch> mots, int j,
      bool Function(int, int, {bool pointAdmis}) contigu) {
    if (!_prenom(mots[j].group(0)!) || !contigu(j, j + 1)) return false;
    final suivant = mots[j + 1].group(0)!;
    return !_outil(suivant) && !_civilites.contains(suivant);
  }

  /// Salutations devant un prénom seul (P2-934) : « bonjour julien, » restait
  /// en clair, la règle « prénom + mot » exigeant un second mot.
  static const Set<String> _salutations = {
    'salut', 'bonjour', 'bonsoir', 'coucou', 'hello', 'cher', 'chère', //
    'merci',
  };

  /// « merci » et « cher » précèdent aussi un nom commun ou un adjectif
  /// (« merci pierre par pierre », « cher, rose et fragile ») : devant un mot
  /// outil, un faux ami de prénom n'y est pas lu comme un prénom (P2-946).
  static const Set<String> _salutationsAmbigues = {'merci', 'cher', 'chère'};

  /// Ce qui peut suivre un prénom adressé : une ponctuation ou la fin de ligne.
  /// Un mot qui suit relève de la règle « prénom + mot ».
  static final RegExp _finDAdresse =
      RegExp(r'[ \t\u00A0\u202F]*(?:[,;:.!?…\n\r]|$)');

  /// Entre la salutation et le prénom : des blancs, une virgule admise
  /// (« bonjour, julien. »).
  static final RegExp _apresSalutation = RegExp(r'^,?[ \t\u00A0\u202F]+$');

  /// Mot qui peut faire partie d'un nom derrière un contexte de [_contextesDeNom].
  static bool _motPlein(String mot) =>
      mot.length > 1 &&
      !_outil(mot) &&
      !estMotNeutre(mot) &&
      !_civilites.contains(mot) &&
      !_qualificatif(mot) &&
      !estVerbeConjugue(mot);

  /// P2-1241 : une même lecture n'est faite qu'une fois par appel à `redact`.
  /// La clé porte les deux réglages de l'instance ; chaque appel rend des
  /// entités neuves, la façade posant des notes sur leur identité.
  @override
  List<DetectedEntity> detect(String text) => [
        for (final e in memoire(
            'nomsMinuscules:${jsonEncode([
                  knownSurnames.toList(),
                  formesVerbales.toList(),
                  nomsDeListe.toList(),
                ])}',
            text,
            () => _avecSignature(text, _lus(text)),
            empreinte: (l) => [for (final e in l) '$e ${e.value}'].join(';')))
          // P2-1322.
          _avecTroisiemeMot(
              text,
              sansFonctionApresTabulation(DetectedEntity(
                type: e.type,
                start: e.start,
                end: e.end,
                value: e.value,
                confidence: e.confidence,
                tier: e.tier,
                provenance: e.provenance,
              ))),
      ];

  /// P2-1773 : particules devant un patronyme. « le » ouvre aussi un complément
  /// (« vu avec marie le matin ») : les mots courants n'y sont pas pris.
  static final RegExp _finitParUneParticule = RegExp(
      r'[ \t\u00A0\u202F](?:a[iï]t|el|al|ben|bin|ibn|da|di|van|von|del)$');

  /// Des espaces seulement : une tabulation ouvre la colonne voisine.
  static final RegExp _motQuiSuit = RegExp(
      r"[ \u00A0\u202F]+(\p{Ll}[\p{Ll}\p{M}'’-]*\p{Ll})"
      r'(?![\p{L}\p{M}\p{N}_@.-]*[\p{L}\p{N}_@])',
      unicode: true);

  /// « vu avec marie le lendemain » : compléments et métiers que la liste des
  /// mots courants ne porte pas (sans accent).
  static const Set<String> _complementsApresLe = {
    'lendemain', 'surlendemain', 'week-end', 'weekend', 'matin', 'midi', //
    'podologue', 'pedicure', 'geriatre', 'gerontologue', 'ergotherapeute',
    'psychomotricien', 'psychomotricienne', 'kinesitherapeute', 'kine',
    'orthophoniste', 'orthoptiste', 'dieteticien', 'psychiatre', 'neurologue',
    'cardiologue', 'pneumologue', 'nephrologue', 'urologue', 'dermatologue',
    'rhumatologue', 'gastro-enterologue', 'diabetologue', 'oncologue',
    'anesthesiste', 'stomatologue', 'ophtalmologue', 'addictologue',
    'brancardier', 'ambulancier', 'veilleur', 'remplacant', 'stagiaire',
    'interne', 'externe', 'aide-soignant', 'curateur', 'tuteur', 'mandataire',
    'cas', 'doc', 'kinesi', 'semainier', 'rdv', 'stp', 'svp', 'ide', 'asap',
  };

  /// Comme [_motQuiSuit], tabulation comprise.
  static final RegExp _motApresBlancs = RegExp(
      r"[ \t\u00A0\u202F]+(\p{Ll}[\p{Ll}\p{M}'’-]*\p{Ll})"
      r'(?![\p{L}\p{M}\p{N}_@.-]*[\p{L}\p{N}_@])',
      unicode: true);

  static final RegExp _blanc = RegExp(r'[ \t\u00A0\u202F]');

  static final RegExp _leNomQuiSuit = RegExp(
      r'[ \u00A0\u202F]+le[ \u00A0\u202F]+'
      r"(\p{Ll}[\p{Ll}\p{M}'’-]*\p{Ll})"
      r'(?![\p{L}\p{M}\p{N}_@.-]*[\p{L}\p{N}_@])',
      unicode: true);

  /// « vu avec mohamed ait ouarab » : le nom s'arrêtait sur la particule, et le
  /// patronyme restait lisible derrière un masque qui rassure. Le mot suivant
  /// n'est pris que s'il est peu courant et peut être un nom.
  DetectedEntity _avecTroisiemeMot(String text, DetectedEntity e) {
    if (e.type != EntityType.nom) return e;
    final RegExpMatch? m;
    if (_finitParUneParticule.hasMatch(e.value)) {
      m = _motQuiSuit.matchAsPrefix(text, e.end) as RegExpMatch?;
    } else if (!_blanc.hasMatch(e.value)) {
      // « marie le brirusset » : la lecture s'arrête au prénom.
      m = _leNomQuiSuit.matchAsPrefix(text, e.end) as RegExpMatch?;
    } else {
      return e;
    }
    if (m == null) return e;
    if (!_peutProlonger(m[1]!)) return e;
    // « karim ben julie zelgof » : « julie » ouvre une autre personne. La
    // prendre laisserait son patronyme seul, que le dossier n'apprend plus.
    final suivant = _motApresBlancs.matchAsPrefix(text, m.end) as RegExpMatch?;
    if (suivant != null && _peutProlonger(suivant[1]!)) return e;
    return DetectedEntity(
      type: e.type,
      start: e.start,
      end: m.end,
      value: text.substring(e.start, m.end),
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    );
  }

  // Pas de garde de verbe conjugué : « quorvaux » finit comme « vaux ». Les
  // verbes d'usage sont des mots courants, écartés par [_motPeuCourant].
  bool _peutProlonger(String mot) =>
      _motPeuCourant(mot) &&
      !_civilites.contains(mot) &&
      !mot.endsWith('ment') &&
      !const {'oui', 'non', 'ouais'}.contains(mot) &&
      !_complementsApresLe.contains(_plie(mot)) &&
      !_motsApresParticule.contains(_plie(mot)) &&
      !_motsDeContacter.contains(_plie(mot)) &&
      !_motsDeContacterHomonymes.contains(_plie(mot)) &&
      !_motsDeDossier.contains(_plie(mot)) &&
      !_complementsSeuls.contains(_plie(mot)) &&
      !_motDeLaPhrase(mot) &&
      !formesVerbales.contains(mot) &&
      !_suffixeParticipe.hasMatch(mot);

  /// P2-1508 : « Cordialement,⏎⏎prénom nom » en minuscules, en fin de message.
  static final RegExp _signatureApresCordialement = RegExp(
      r'(?<![^\n\r])[ \t\u00A0]*(?:(?:bien|très)[ \t\u00A0]+)?cordialement'
      r'[ \t\u00A0]*,?[ \t\u00A0]*\r?\n(?:[ \t\u00A0]*\r?\n)*'
      r"[ \t\u00A0]*(\p{Ll}+(?:['’-]\p{Ll}+)*)[ \t\u00A0]+"
      r"(\p{Ll}+(?:['’-]\p{Ll}+)*)\s*$",
      caseSensitive: true,
      unicode: true);

  /// P2-1779 : la même signature sous « merci », dans un message que sa ligne
  /// « Objet : » fait lire en casse ordinaire. Au plus une ligne la suit
  /// (« atelier, équipe de … »). « merci » est bien plus ordinaire que
  /// « cordialement » : les deux mots doivent pouvoir être un nom.
  static final RegExp _signatureApresMerci = RegExp(
      r'(?<![^\n\r])[ \t\u00A0]*merci[ \t\u00A0]*,?[ \t\u00A0]*\r?\n'
      r'(?:[ \t\u00A0]*\r?\n)*'
      r"[ \t\u00A0]*(\p{Ll}+(?:['’-]\p{Ll}+)*)[ \t\u00A0]+"
      r"(\p{Ll}+(?:['’-]\p{Ll}+)*)[ \t\u00A0]*"
      r'(?=(?:\r?\n[^\n\r]*)?\s*$)',
      caseSensitive: true,
      unicode: true);

  /// La casse de la formule est libre, celle de la signature non : la
  /// recherche se fait sur la ligne écrite en minuscules ou avec sa capitale.
  static final RegExp _formuleEnCapitale =
      RegExp(r'(?<![^\n\r])([ \t\u00A0]*)(Bien cordialement|Très cordialement|'
          r'Cordialement|Merci)');

  /// Ajoute à [lus] la signature en minuscules. Aucun des deux mots ne doit
  /// être courant, et le second doit pouvoir être un nom : « bonne journée »
  /// ou « affaire suivre » restent lisibles.
  List<DetectedEntity> _avecSignature(String text, List<DetectedEntity> lus) {
    // La fin du texte seule est relue : le motif est ancré au bout.
    final debut = max(0, text.length - 120);
    final queue = text.substring(debut).replaceAllMapped(
        _formuleEnCapitale, (m) => '${m[1]}${m[2]!.toLowerCase()}');
    final cordialement = _signatureApresCordialement.firstMatch(queue);
    final m = cordialement ?? _signatureApresMerci.firstMatch(queue);
    if (m == null) return lus;
    final premier = m.group(1)!, second = m.group(2)!;
    if (_souhait.contains(premier) ||
        cordialement == null && !_nomPossible(premier) ||
        ![premier, second].every(_motPeuCourant) ||
        !_nomPossible(second)) {
      return lus;
    }
    final fin = debut + queue.substring(0, m.end).trimRight().length;
    final commence = fin - second.length;
    final ouvre = queue.lastIndexOf(premier, commence - debut - 1) + debut;
    // Un prénom connu est déjà lu (« [prénom] nom ») : seul le reste encore
    // en clair s'ajoute. Si un des deux mots vient de la liste de
    // l'application, la reprise a pu lire l'un ou l'autre seul, en tête comme
    // en fin : chaque portion restée en clair s'ajoute (sonde de P2-1606).
    final parListe =
        nomsDeListe.contains(premier) || nomsDeListe.contains(second);
    final ajouts = <DetectedEntity>[];
    void ajoute(int de, int a) {
      while (de < a && text[de].trim().isEmpty) {
        de++;
      }
      while (a > de && text[a - 1].trim().isEmpty) {
        a--;
      }
      if (de >= a) return;
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: de,
        end: a,
        value: text.substring(de, a),
        confidence: 0.5,
      ));
    }

    var reste = ouvre;
    for (final e
        in parListe ? ([...lus]..sort((a, b) => a.start - b.start)) : lus) {
      if (e.start < fin && e.end > reste) {
        if (e.start > reste) {
          if (!parListe) return lus;
          ajoute(reste, e.start);
        }
        reste = e.end;
      }
    }
    ajoute(reste, fin);
    if (ajouts.isEmpty) return lus;
    return [...lus, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  /// « bon courage », « bon weekend » : un souhait, pas une signature. Ces
  /// mots sont au fichier des noms, `estMotCourant` ne les connaît donc pas.
  static const Set<String> _souhait = {'bon', 'bonne', 'belle', 'beau'};

  bool _motPeuCourant(String mot) {
    final plat = normName(mot).toLowerCase();
    return mot.length >= 3 &&
        !_outil(mot) &&
        !estMotNeutre(mot) &&
        !estMotCourant(plat) &&
        !motsOrdinairesAussiNoms.contains(plat);
  }

  List<DetectedEntity> _lus(String original) {
    final text = _base(original);
    if (text == null) return const [];
    final casse = casseDuTexte(original);
    final ordinaire = casse == CasseTexte.ordinaire;
    // Homonymes de mots courants que `NameDetector` écarte exprès et signale
    // (verbes, statuts, jours, mois, mots de rôle : décision 136) : calculés
    // une seule fois, et seulement si la règle du mot seul est tentée.
    Set<int>? ecartes;
    final mots = _mot.allMatches(text).toList();
    final trouves = <DetectedEntity>[];

    /// P2-676 : « me » suivi d'un seul mot (« visite de me vasseur ») est le
    /// titre de maître, jamais le pronom, quand le mot qui le précède ne
    /// laisse pas de place au pronom : « avec », « chez », « par », ou « de »
    /// derrière un nom de contact (« visite de », « dossier de »…). Pas
    /// après « de », « pour » ou « à » seuls (« de me dire », « pour me
    /// rendre ») ; le mot suivant n'est ni un verbe conjugué ni un mot outil.
    bool meSansPronom(int i, String suivant) {
      if (i == 0 ||
          suivant.length < 3 ||
          estVerbeConjugue(suivant) ||
          _infinitifsApresMe.contains(suivant)) {
        return false;
      }
      final avant = mots[i - 1].group(0)!;
      if (!_blancs.hasMatch(text.substring(mots[i - 1].end, mots[i].start))) {
        return false;
      }
      if (_avantMeSansPronom.contains(avant)) return true;
      return avant == 'de' &&
          i > 1 &&
          _contactAvantDe.contains(mots[i - 2].group(0)!) &&
          _blancs.hasMatch(text.substring(mots[i - 2].end, mots[i - 1].start));
    }

    /// Le mot d'indice [j] suit-il le mot [i] séparé seulement par des blancs
    /// (après un éventuel point d'abréviation si [pointAdmis]) ?
    bool contigu(int i, int j, {bool pointAdmis = false}) {
      if (j >= mots.length) return false;
      var entre = text.substring(mots[i].end, mots[j].start);
      if (pointAdmis && entre.startsWith('.')) entre = entre.substring(1);
      return _blancs.hasMatch(entre);
    }

    /// Un titre ambigu vaut civilité seulement s'il est suivi d'un indice de
    /// nom (P2-345). « me » (pronom : « il me dit ») exige un prénom connu
    /// puis un patronyme contigu qui n'est pas un mot outil (« me julien
    /// chevrier » oui, « il me marie demain » et « me claire de la visite »
    /// non) ; « prof » (« le prof principal ») exige un prénom connu, ou son
    /// point d'abréviation (« prof. chevrier »). Les autres civilités n'ont
    /// pas de garde. Un cas refusé retombe sur les règles d'avant (couple
    /// prénom + mot) : jamais moins masqué qu'avant.
    bool titreAdmis(int i) {
      final suivant = mots[i + 1].group(0)!;
      return switch (mots[i].group(0)!) {
        'me' => (_prenom(suivant) &&
                contigu(i + 1, i + 2) &&
                !_outil(mots[i + 2].group(0)!)) ||
            meSansPronom(i, suivant),
        'prof' =>
          text.substring(mots[i].end, mots[i + 1].start).startsWith('.') ||
              _prenom(suivant),
        _ => true,
      };
    }

    /// Le mot qui suit le prénom [i] est-il un « veux » ou « peux » lisible ?
    /// Écrit tout en minuscules, derrière un prénom qui ouvre sa ligne (jamais
    /// sous une civilité), et suivi d'un infinitif connu, d'une négation ou d'une ponctuation de fin de phrase.
    /// La fin du texte ou de la ligne sans ponctuation ne suffit pas : c'est la
    /// forme d'une signature.
    bool verbeCommeOnParle(int i) {
      final verbe = mots[i + 1];
      if (!_verbesCommeOnParle
          .contains(original.substring(verbe.start, verbe.end))) {
        return false;
      }
      // P2-1477 : le prénom ouvre sa ligne. « mme quorvaux sophie veux » ou
      // « melle sophie veux » passaient une garde sur le seul mot d'avant.
      var debut = mots[i].start;
      while (debut > 0 && text[debut - 1] != '\n') {
        debut--;
      }
      if (text.substring(debut, mots[i].start).trim().isNotEmpty) return false;
      // Une civilité seule sur la ligne du dessus.
      if (i > 0 && _civilites.contains(mots[i - 1].group(0))) return false;
      if (_finDePhrase.matchAsPrefix(text, verbe.end) != null) return true;
      if (!contigu(i + 1, i + 2)) return false;
      final apres = mots[i + 2].group(0)!;
      return _negationsApresVerbe.contains(apres) || _infinitif(apres);
    }

    /// Le mot [i] suit-il un champ (« : », « , ») ou un mot qui introduit
    /// une personne (« par », « avec »…), sur la même ligne ?
    bool apresIndice(int i) {
      if (i == 0) return false;
      final entre = text.substring(mots[i - 1].end, mots[i].start);
      if (entre.contains('\n')) return false;
      if (entre.contains(':') || entre.contains(',')) return true;
      return _blancs.hasMatch(entre) &&
          _indicesPersonne.contains(mots[i - 1].group(0)!);
    }

    void ajoute(int debut, int fin, double confiance, {bool civilite = false}) {
      // P2-927 : « c'est » reste lisible aux deux bords du masque. Derrière une
      // civilité, le masque est inchangé.
      if (!civilite) {
        if (_presentatifs.contains(mots[debut].group(0))) debut++;
        if (fin >= debut && _presentatifs.contains(mots[fin].group(0))) fin--;
        if (fin < debut) return;
      }
      trouves.add(DetectedEntity(
        type: EntityType.nom,
        start: mots[debut].start,
        end: mots[fin].end,
        value: original.substring(mots[debut].start, mots[fin].end),
        confidence: confiance,
      ));
    }

    /// Dernier mot du nom qui s'ouvre au mot [tete], derrière une civilité.
    int finDuNom(int tete) {
      var fin = tete;
      if (_prenom(mots[fin].group(0)!)) {
        for (var k = 0; k < 2; k++) {
          if (!contigu(fin, fin + 1)) break;
          final suivant = mots[fin + 1].group(0)!;
          if (_motDeLaPhrase(suivant)) break;
          if (!_outil(suivant)) {
            fin++;
            continue;
          }
          // Particule (« jean de la fontaine », P2-139) : gardée si un mot
          // non outil la suit, deux particules au plus.
          var j = fin + 1;
          var particules = 0;
          while (j < mots.length &&
              particules < 2 &&
              _particules.contains(mots[j].group(0)!) &&
              contigu(j - 1, j)) {
            j++;
            particules++;
          }
          if (particules == 0 ||
              j >= mots.length ||
              !contigu(j - 1, j) ||
              _outil(mots[j].group(0)!) ||
              // « de la part du service » n'est pas une particule.
              mots[j].group(0)! == 'part') {
            break;
          }
          fin = j;
          break; // un seul groupe de particules
        }
      }
      return fin;
    }

    final etablisAvant = <String>{};
    var i = 0;
    while (i < mots.length) {
      final mot = mots[i].group(0)!;
      // En casse ordinaire (P2-337), « m » collé à un chiffre (« 3M », « 5m »)
      // n'est pas la civilité de monsieur : « Syndrome 3M proposée » masquait
      // « proposée » (mesure des maladies rares, 0 -> 1 sur 300). Les autres
      // casses gardent leur comportement d'avant.
      final colleAChiffre = ordinaire &&
          mots[i].start > 0 &&
          RegExp(r'\d').hasMatch(text[mots[i].start - 1]);
      // La lecture d'avant, puis celle derrière une particule (P2-1145) : le
      // masque va jusqu'à la plus longue des deux, jamais moins loin qu'avant.
      int? direct, parParticule;
      if (!colleAChiffre && _civilites.contains(mot)) {
        if (contigu(i, i + 1, pointAdmis: _abregees.contains(mot)) &&
            !_outil(mots[i + 1].group(0)!) &&
            !((mot == 'madame' || mot == 'monsieur') &&
                _estCeQue.matchAsPrefix(original, mots[i + 1].start) != null) &&
            titreAdmis(i)) {
          direct = finDuNom(i + 1);
          // P2-1335 : seul le mot lui-même est laissé ; « pr » et le mot en
          // minuscules dans le texte d'origine, sans point d'abréviation.
          if (direct == i + 1 &&
              original.substring(mots[i].start, mots[i].end) == 'pr' &&
              _blancs
                  .hasMatch(text.substring(mots[i].end, mots[i + 1].start)) &&
              _apresPrPour.contains(
                  original.substring(mots[i + 1].start, mots[i + 1].end))) {
            direct = null;
          }
        }
        final k = _nomDerriereParticule(text, mots, i, contigu);
        if (k != null) {
          var bout = finDuNom(k);
          // « mme de marie brelin perrot » : la lecture « prénom nom » d'avant
          // apprenait « brelin ». Un masque plus long n'apprendrait que le
          // dernier mot, et « brelin rappelle » partirait en clair (sonde de
          // #1744) : le masque s'arrête au premier nom.
          if (bout > k + 1 && _prenom(mots[k].group(0)!)) {
            final composeAvecNom = _prenom(mots[k + 1].group(0)!) &&
                !_outil(mots[k + 2].group(0)!) &&
                !_prenom(mots[k + 2].group(0)!);
            bout = composeAvecNom ? k + 2 : k + 1;
          }
          // « mme de marie brelin rappelle » : le verbe n'est pas du nom, et
          // serait ensuite repris comme patronyme.
          while (bout > k && estVerbeConjugue(mots[bout].group(0)!)) {
            bout--;
          }
          parParticule = bout;
        }
      }
      if (direct != null || parParticule != null) {
        var fin = direct ?? parParticule!;
        if (parParticule != null && parParticule > fin) {
          // « ben » ou « van », établis par la lecture d'avant, restent repris.
          if (direct != null) {
            final avant = original.substring(
                mots[_genre.contains(mot) ? i : i + 1].start, mots[direct].end);
            if (patronymeEtabli(avant, 0.7) case final p?) etablisAvant.add(p);
          }
          fin = parParticule;
        }
        // P2-343 (décision du 30 novembre, point 24) : la civilité de genre est
        // masquée avec le nom, comme avec `NameDetector` ; un titre (« dr »,
        // « me », « mgr », « prof ») reste en clair, hors du masque. Avant
        // (P2-145) : l'inverse. « m. antoine lacombe » et « M. Antoine
        // Lacombe » gardent la même identité : `_nameSegments` écarte la
        // civilité de tête.
        ajoute(_genre.contains(mot) ? i : i + 1, fin, 0.7, civilite: true);
        i = fin + 1;
        continue;
      }
      // Initiale et patronyme après un champ ou un indice (« présent : t.
      // lefèvre », « suivi par j. martin ») (P2-139). Pas en tête de ligne :
      // « a. vérifier » est une énumération.
      if (mot.length == 1 &&
          i + 1 < mots.length &&
          contigu(i, i + 1, pointAdmis: true) &&
          text.substring(mots[i].end, mots[i + 1].start).startsWith('.') &&
          !_outil(mots[i + 1].group(0)!) &&
          apresIndice(i)) {
        ajoute(i, i + 1, 0.5);
        i += 2;
        continue;
      }
      // Ordre « nom prénom » après un indice (« dossier suivi par perrot
      // olivier ») (P2-139). Pas avec un faux ami : « humeur claire » après
      // « transmission : » (123 faux positifs au premier essai).
      if (!_prenom(mot) &&
          !_outil(mot) &&
          mot.length > 1 &&
          i + 1 < mots.length &&
          contigu(i, i + 1) &&
          _prenom(mots[i + 1].group(0)!) &&
          !_fauxAmis.contains(_plie(mots[i + 1].group(0)!)) &&
          apresIndice(i)) {
        // P2-675 : derrière « dossier de », « à la demande de » ou « entretien
        // avec », un mot de nom qui suit le prénom fait partie du même nom
        // (« avec tuteur julien chevrier ») : il est masqué avec, jamais laissé
        // en clair. Ailleurs, comportement d'avant.
        final nomComplet = i + 2 < mots.length &&
            _prenomOuvreLeNom(mots, i + 1, contigu) &&
            _motPlein(mots[i + 2].group(0)!) &&
            _apresContexteDeNom(mots, i, contigu);
        ajoute(i, nomComplet ? i + 2 : i + 1, 0.5);
        i += nomComplet ? 3 : 2;
        continue;
      }
      if (i > 0 &&
          _prenom(mot) &&
          _salutations.contains(mots[i - 1].group(0)) &&
          _apresSalutation
              .hasMatch(text.substring(mots[i - 1].end, mots[i].start)) &&
          (_finDAdresse.matchAsPrefix(text, mots[i].end) != null ||
              (contigu(i, i + 1) &&
                  _outil(mots[i + 1].group(0)!) &&
                  !(_salutationsAmbigues.contains(mots[i - 1].group(0)) &&
                      _fauxAmis.contains(_plie(mot)))))) {
        ajoute(i, i, 0.5);
        i++;
        continue;
      }
      if (_prenom(mot) &&
          contigu(i, i + 1) &&
          !_outil(mots[i + 1].group(0)!) &&
          !_civilites.contains(mots[i + 1].group(0)!)) {
        final suivant = mots[i + 1].group(0)!;
        // Verbe conjugué (« sophie rappelle ») : seul le prénom est masqué, le
        // verbe reste lisible (P2-240). Pas de test de faux ami : le sujet
        // d'un verbe est une personne (« rose pousse » : « rose » seul).
        if (estVerbeConjugue(suivant) ||
            _motDeLaPhrase(suivant) ||
            verbeCommeOnParle(i)) {
          ajoute(i, i, 0.5);
          i += 2;
          continue;
        }
        if (!_qualificatif(suivant)) {
          // Forme verbale fournie par l'application (P2-251) : seul le prénom
          // est masqué. Après le test d'adjectif ou de participe, pour que
          // « rose pâle », « blanche agitée » gardent leur traitement de faux
          // ami (le lexique contient les participes).
          ajoute(i, formesVerbales.contains(suivant) ? i : i + 1, 0.5);
          i += 2;
          continue;
        }
        // Prénom suivi d'un adjectif ou d'un participe (« rose pâle »,
        // « blanche agitée ») : pas un patronyme. Un faux ami (« rose ») est
        // alors un mot courant ; un autre prénom (« julien agité ») reste
        // masqué, seul.
        if (!_fauxAmis.contains(_plie(mot))) ajoute(i, i, 0.5);
        i += 2;
        continue;
      }
      // P2-675 : deux mots pleins derrière « dossier de », « à la demande de »
      // ou « entretien avec » sont un nom, même si aucun n'est connu. Aucun mot
      // outil, mot neutre, qualificatif ni verbe conjugué : « dossier de sortie
      // est signé », « dossier de la patiente » ne donnent rien. Un seul mot
      // (« dossier de presse ») n'est jamais masqué : rien ne le distingue d'un
      // nom commun. Jamais en casse ordinaire : une capitale hors début de
      // phrase désigne déjà les noms, et « Le dossier de soins infirmiers »
      // y serait masqué à tort. Faux positifs assumés (principe 0), bornés par
      // [_motsDeDossier] sur les deux mots.
      //
      // Le nom entier ou rien (sonde de #1109, décision 159) : si le second mot
      // est un prénom connu suivi d'un mot de nom, c'est lui qui ouvre le nom
      // (« tuteur julien chevrier », « petit jean martin ») ; la règle ne prend
      // pas la paire, ne saute rien, et le couple prénom + patronyme est lu au
      // mot suivant, comme avant la règle. Sinon le premier mot et le prénom
      // masqués avec le patronyme en clair.
      if (!ordinaire &&
          i + 1 < mots.length &&
          contigu(i, i + 1) &&
          _apresContexteDeNom(mots, i, contigu) &&
          _motPlein(mot) &&
          !_motsDeDossier.contains(_plie(mot)) &&
          _motPlein(mots[i + 1].group(0)!) &&
          !_motsDeDossier.contains(_plie(mots[i + 1].group(0)!)) &&
          !_prenomOuvreLeNom(mots, i + 1, contigu)) {
        ajoute(i, i + 1, 0.5);
        i += 2;
        continue;
      }
      // P2-835 : deux mots pleins derrière « contacter » sont un nom, même si
      // aucun n'est connu (« contacter vasseur perrot »). Mêmes gardes que la
      // règle de « dossier de » (jamais en casse ordinaire, jamais un mot de
      // [_motsDeDossier], jamais un prénom qui ouvre le nom), plus
      // [_usageDerriereVerbe]. Le nom entier ou rien : un prénom connu (ou un
      // patronyme fourni) qui suit la paire en fait partie (« contacter vasseur
      // perrot sophie »), sinon la règle le laissait en clair là où la base
      // masquait « perrot sophie » (sonde de #1333, 46 régressions en
      // capitales) ; un nom qui s'ouvre par un prénom plus long est pris
      // jusqu'à son dernier mot.
      if (!ordinaire &&
          i + 1 < mots.length &&
          contigu(i, i + 1) &&
          _apresContexteDeNom(mots, i, contigu, contextes: _verbesDeNom) &&
          _motPlein(mot) &&
          !_motsDeDossier.contains(_plie(mot)) &&
          _motPlein(mots[i + 1].group(0)!) &&
          !_motsDeDossier.contains(_plie(mots[i + 1].group(0)!)) &&
          !_prenomOuvreLeNom(mots, i + 1, contigu) &&
          !_usageDerriereVerbe(mot, mots[i + 1].group(0)!)) {
        var fin = i + 1;
        if (i + 2 < mots.length && contigu(i + 1, i + 2)) {
          final suite = mots[i + 2].group(0)!;
          if (_motPlein(suite) &&
              !_motsDeDossier.contains(_plie(suite)) &&
              (_prenom(suite) || knownSurnames.contains(suite))) {
            fin = i + 2;
            // En capitales, `NameDetector` lit aussi « nom prénom + mot »
            // et, plus long d'un mot, l'emporterait sur ce masque en laissant
            // le premier nom en clair : le mot qui suit le prénom est pris.
            if (i + 3 < mots.length &&
                contigu(i + 2, i + 3) &&
                ((_prenomOuvreLeNom(mots, i + 2, contigu) &&
                        _motPlein(mots[i + 3].group(0)!)) ||
                    casse == CasseTexte.capitales)) {
              fin = i + 3;
            }
          }
        }
        ajoute(i, fin, 0.5);
        i = fin + 1;
        continue;
      }
      // P2-799 : un seul mot plein derrière « dossier de », « à la demande de »
      // ou « entretien avec » est un nom, même inconnu (« dossier de rousseau.
      // bilan fait. » : mesure de P2-793, 60 / 60 en clair en minuscules et en
      // capitales). Même garde que la règle à deux mots : jamais en casse
      // ordinaire, jamais un mot de [_motsDeDossier], jamais un prénom qui
      // ouvre un nom plus long (le nom entier ou rien). Faux positifs assumés
      // (principe 0) : un complément de dossier absent de la liste fermée
      // (« dossier de presse » y est). Aucun mot du fichier INSEE n'est
      // démasqué : la règle n'ajoute que des masques.
      if (!ordinaire &&
          _apresContexteDeNom(mots, i, contigu, elision: true) &&
          _motPleinSeul(mot) &&
          !_motsDeDossier.contains(_plie(mot)) &&
          !_complementsSeuls.contains(_plie(mot)) &&
          !_prenomOuvreLeNom(mots, i, contigu) &&
          !_devantNomOuLieu(mots, i, contigu) &&
          _ecritSansCapitale(original, mots[i], casse) &&
          !(ecartes ??= {
            for (final h in NameDetector.homonymesEcartes(original)) h.start
          })
              .contains(mots[i].start)) {
        ajoute(i, i, 0.5);
        i++;
        continue;
      }
      i++;
    }

    // P2-1146 : « mr x », « m.x », « mme «x» ». Passe à part, qui ne fait
    // qu'ajouter : la lecture ci-dessus, dont dépendent les mots déjà masqués,
    // reste telle quelle.
    for (var i = 0; i + 1 < mots.length; i++) {
      final k = _nomColle(original, text, mots, i);
      if (k == null) continue;
      final debut = k.entreSignes ? k.nom : i;
      var fin = finDuNom(k.nom);
      // « «quorvaux sophie» » : le prénom écrit après le nom.
      if (k.entreSignes &&
          fin == k.nom &&
          contigu(fin, fin + 1) &&
          _prenom(mots[fin + 1].group(0)!)) {
        fin++;
      }
      while (fin > k.nom && estVerbeConjugue(mots[fin].group(0)!)) {
        fin--;
      }
      if (trouves
          .any((e) => e.start <= mots[debut].start && e.end >= mots[fin].end)) {
        continue;
      }
      ajoute(debut, fin, 0.7, civilite: true);
    }

    // P2-1154 : « sa fille yvette », « son frère, simone ». Passe à part, qui
    // ne fait qu'ajouter ; le prénom seul n'établit aucun patronyme.
    for (var i = 1; i + 1 < mots.length; i++) {
      final j = _prenomDeProche(text, mots, i);
      if (j == null) continue;
      if (trouves
          .any((e) => e.start <= mots[j].start && e.end >= mots[j].end)) {
        continue;
      }
      ajoute(j, j, 0.5);
    }

    // P2-1254 : « sa fille quorvaux », « son fils tassvaux ». Le patronyme est
    // établi : il est repris seul, ici et au dossier.
    for (var i = 1; i + 1 < mots.length; i++) {
      final j = _nomDeProche(text, mots, i);
      // Écrit sans capitale seulement : « SON MARI BEL HOMME » est lu par les
      // règles des capitales, qui gardent ces mots lisibles.
      if (j == null ||
          original.substring(mots[j].start, mots[j].end) != mots[j].group(0)) {
        continue;
      }
      if (trouves.any((e) => e.start < mots[j].end && e.end > mots[j].start)) {
        continue;
      }
      ajoute(j, j, 0.7, civilite: true);
    }

    // P2-1766 : « Mme zelgof julie » dans un texte à capitales. La lecture
    // derrière la civilité s'arrête au patronyme, et la règle du mot seul ne
    // vaut pas en casse ordinaire : le prénom restait en clair. Confiance 0.5 :
    // il n'établit aucun patronyme.
    for (var i = 0; i + 2 < mots.length; i++) {
      final civilite = mots[i].group(0)!;
      if (!(_civilites.contains(civilite) || civilite == 'mr') ||
          civilite == 'me' ||
          civilite == 'prof' ||
          !contigu(i, i + 1, pointAdmis: _abregees.contains(civilite)) ||
          !contigu(i + 1, i + 2) ||
          (civilite == 'm' && _chiffreAvant(text, mots[i].start))) {
        continue;
      }
      final nom = mots[i + 1].group(0)!;
      final prenom = mots[i + 2].group(0)!;
      if (_outil(nom) ||
          _prenom(nom) ||
          estVerbeConjugue(nom) ||
          !_prenom(prenom) ||
          _fauxAmis.contains(_plie(prenom)) ||
          estMotCourant(_plie(prenom)) ||
          original.substring(mots[i + 2].start, mots[i + 2].end) != prenom ||
          trouves.any(
              (e) => e.start < mots[i + 2].end && e.end > mots[i + 2].start)) {
        continue;
      }
      ajoute(i + 2, i + 2, 0.5, civilite: true);
    }

    // P2-1166 : « mme du x », « mme de la x », et le second nom de « mme de
    // marie x y ». Passe à part, qui ne fait qu'ajouter : la lecture ci-dessus
    // et les patronymes qu'elle établit restent tels quels.
    for (var i = 0; i + 2 < mots.length; i++) {
      final civilite = mots[i].group(0)!;
      if (!(_civilites.contains(civilite) || civilite == 'mr') ||
          civilite == 'me' ||
          civilite == 'prof' ||
          !contigu(i, i + 1, pointAdmis: _abregees.contains(civilite)) ||
          (civilite == 'm' && _chiffreAvant(text, mots[i].start))) {
        continue;
      }
      bool couvert(int k) =>
          trouves.any((e) => e.start <= mots[k].start && e.end >= mots[k].end);
      // « informer mme du décès », « prévenir à mr du report » : la suite est
      // l'objet de l'information, laissée comme avant.
      var v = i - 1;
      if (v > 0 && mots[v].group(0) == 'à') v--;
      final informe = v >= 0 && _verbeDAnnonce.hasMatch(mots[v].group(0)!);
      final k = informe ? null : _nomDerriereDu(mots, i + 1, contigu);
      if (k != null) {
        if (!couvert(k)) ajoute(i, k, 0.7, civilite: true);
        continue;
      }
      // Un seul mot, confiance 0.5 : il n'établit aucun patronyme, le premier
      // nom reste celui qui est repris seul (sonde de #1744).
      if (mots[i + 1].group(0) == 'de' &&
          i + 4 < mots.length &&
          contigu(i + 1, i + 2) &&
          contigu(i + 2, i + 3) &&
          contigu(i + 3, i + 4) &&
          _prenom(mots[i + 2].group(0)!) &&
          !_prenom(mots[i + 3].group(0)!) &&
          couvert(i + 3) &&
          !couvert(i + 4) &&
          _nomPossible(mots[i + 4].group(0)!)) {
        ajoute(i + 4, i + 4, 0.5);
      }
    }
    // P2-1172 : « née x », « épouse x », « veuve x ». Passe à part, qui ne
    // fait qu'ajouter ; le nom est établi et repris seul, ici et au dossier.
    // Pas dans un texte tout en capitales : « VEUVE APPAREILLÉE » y est lu par
    // des règles qui gardent ces mots lisibles.
    for (var i = 0; casse != CasseTexte.capitales && i + 1 < mots.length; i++) {
      final n = _nomAnnonce(mots, i, contigu);
      if (n == null) continue;
      if (trouves.any(
          (e) => e.start <= mots[n.debut].start && e.end >= mots[n.fin].end)) {
        continue;
      }
      ajoute(n.debut, n.fin, 0.7, civilite: true);
    }
    // P2-1173 : « la famille x », « LES ÉPOUX X », hors casse ordinaire. Passe à part, qui ne fait qu'ajouter.
    for (var i = 0; !ordinaire && i + 1 < mots.length; i++) {
      final n = _nomDeLaFamille(mots, i, contigu);
      if (n == null) continue;
      if (trouves.any(
          (e) => e.start <= mots[n.debut].start && e.end >= mots[n.fin].end)) {
        continue;
      }
      ajoute(n.debut, n.fin, 0.7, civilite: true);
    }
    // P2-1231 : « la salariée x », « LE CLIENT X ». Passe à part, qui ne fait
    // qu'ajouter, hors casse ordinaire : celle-ci est lue par
    // `MetierPatronymeDetector`.
    for (var i = 0; !ordinaire && i + 1 < mots.length; i++) {
      final n = _nomDerriereRole(mots, i, contigu);
      if (n == null) continue;
      if (trouves.any(
          (e) => e.start <= mots[n.debut].start && e.end >= mots[n.fin].end)) {
        continue;
      }
      ajoute(n.debut, n.fin, 0.7, civilite: true);
    }
    trouves.sort((a, b) => a.start - b.start);

    // Seconde passe (P2-144) : patronymes établis ci-dessus ou par le
    // dossier, repris seuls.
    final connus = <String>{
      ...knownSurnames,
      ...etablisAvant,
      for (final e in trouves)
        if (patronymeEtabli(e.value, e.confidence) case final p?) p,
    };
    if (connus.isEmpty) {
      return _retenus(_avecPrenomsSeuls(original, mots, trouves), ordinaire);
    }
    final pris = [for (final e in trouves) (e.start, e.end)];
    for (var k = 0; k < mots.length; k++) {
      final mot = mots[k].group(0)!;
      if (!connus.contains(mot)) continue;
      final s = mots[k].start, e = mots[k].end;
      if (pris.any((p) => p.$1 < e && p.$2 > s)) continue;
      trouves.add(DetectedEntity(
        type: EntityType.nom,
        start: s,
        end: e,
        value: original.substring(s, e),
        confidence: 0.6,
      ));
    }
    trouves.sort((a, b) => a.start - b.start);
    return _retenus(_avecPrenomsSeuls(original, mots, trouves), ordinaire);
  }

  /// P2-1167 : « elle réclame colette depuis ce matin » : un prénom écrit seul
  /// dans un texte sans aucune majuscule. Voies A et B de
  /// `agent/specs/P2-1155.md` § 4, à [_seuilPrenomSeul] naissances : un prénom
  /// sans homographe est masqué où qu'il soit ; un prénom qui est aussi un mot
  /// courant ou une commune, seulement derrière un verbe ou un mot de liaison.
  /// Confiance 0,55 : le dossier n'en apprend rien, sans quoi « rose » pris une
  /// fois serait masqué dans toutes les pièces.
  static List<DetectedEntity> _avecPrenomsSeuls(
      String original, List<RegExpMatch> mots, List<DetectedEntity> trouves) {
    if (_uneMajuscule.hasMatch(original)) return trouves;
    final ajouts = <DetectedEntity>[];
    var i = 0;
    for (var k = 0; k < mots.length; k++) {
      var mot = mots[k].group(0)!;
      var debut = mots[k].start;
      final fin = mots[k].end;
      // « d'amandine », « qu'amandine ».
      final elide = _prenomElide.firstMatch(mot);
      if (elide != null) {
        debut += elide.group(1)!.length;
        mot = mot.substring(elide.group(1)!.length);
      }
      if (mot.length < 3 || _colleAAutreChose(original, mots[k])) continue;
      final plat = _sansAccentPrenom(mot);
      if (_jamaisSeul.contains(plat) ||
          _motsOutils.contains(mot) ||
          estMotNeutre(mot) ||
          estVerbeConjugue(mot) ||
          _civilites.contains(mot) ||
          // « eva » est une échelle, « marié » un statut.
          _prenomsSigles.contains(mot) ||
          mot == 'marié' ||
          mot == 'mariée') {
        continue;
      }
      if (_prenomsSeulsConnus.effectifs.effectif(normName(mot)) <
          _seuilPrenomSeul) {
        continue;
      }
      if ((_motsEtPrenoms.contains(plat) ||
              _nomsDeCommunes.contains(normName(mot).replaceAll('-', ' '))) &&
          !_derriereVerbeOuLiaison(original, mots, k)) {
        continue;
      }
      while (i < trouves.length && trouves[i].end <= debut) {
        i++;
      }
      if (i < trouves.length && trouves[i].start < fin) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: original.substring(debut, fin),
        confidence: 0.55,
      ));
    }
    if (ajouts.isEmpty) return trouves;
    return [...trouves, ...ajouts]..sort((a, b) => a.start - b.start);
  }

  static const int _seuilPrenomSeul = 1000;

  static final PrenomsInsee _prenomsSeulsConnus = PrenomsInsee.integre();

  static final RegExp _uneMajuscule = RegExp(r'\p{Lu}', unicode: true);

  static final RegExp _prenomElide = RegExp(r"^((?:d|qu)['’])(?=.)");

  /// Adresse de courriel, identifiant, chemin ou nombre collé au mot.
  static final RegExp _signeColle = RegExp(r'[\p{N}@_./\\:#=]', unicode: true);

  static bool _colleAAutreChose(String text, RegExpMatch m) =>
      (m.start > 0 && _signeColle.hasMatch(text[m.start - 1])) ||
      (m.end < text.length &&
              _signeColle.hasMatch(text[m.end]) &&
              // Un point de fin de phrase n'est pas un collage.
              !(text[m.end] == '.' || text[m.end] == ':') ||
          (m.end + 1 < text.length &&
              (text[m.end] == '.' || text[m.end] == ':') &&
              text[m.end + 1].trim().isNotEmpty));

  static const String _mois = 'janvier fevrier mars avril mai juin juillet '
      'aout septembre octobre novembre decembre';

  /// Jamais lus seuls : mois, jours, fêtes, pays et mots de la langue qui sont
  /// aussi des prénoms rares. Liste écrite avant tout essai. Sans accent.
  static final Set<String> _jamaisSeul = ('$_mois lundi mardi mercredi jeudi '
          'vendredi samedi dimanche noel paques toussaint ascension '
          'pentecote epiphanie ramadan aid france europe asie inde chine '
          'afrique israel elle lui eux moi toi soi ces ses mes tes nos vos '
          'mon ton son une des les aux pas plus tres bien mal tout toute rien '
          'oui non merci bonjour bonsoir salut madame monsieur maman papa '
          'bebe dame homme femme fille fils pere mere frere soeur tante oncle '
          // « ben oui », « l'iban », « je félicite » : relevés par les tests.
          'ben iban felicite '
          // « à saint louis », « la sainte anne », « aide manuelle » (« aide »
          // se lit comme un verbe) : sonde de P2-1167.
          'saint sainte manuelle vitale')
      .split(' ')
      .toSet();

  /// Prénoms qui sont aussi des mots : fleurs, fruits, pierres, couleurs,
  /// adjectifs et noms communs. Lus seulement derrière un verbe ou un mot de
  /// liaison. Liste écrite avant tout essai. Sans accent.
  static final Set<String> _motsEtPrenoms = ('rose violette iris jasmin lys '
          'marguerite capucine anemone laurier olivier olive prune pomme '
          'cerise clementine mandarine fleur flore myrtille framboise '
          'mirabelle pierre perle opale jade ambre rubis emeraude corail '
          'blanche blanc brune brun claire clair douce doux sage aime aimee '
          'bon bonne beau belle franc franche ferme fort forte grand grande '
          'petit petite juste libre noble pure parfait precieuse modeste '
          'constant constante clement clemence prudent prudence fidele desire '
          'desiree fortune heureux celeste royal marie ange aube aurore reine '
          'roi prince princesse duc comte baron lune soleil etoile ciel mer '
          'marine ocean oceane paix joie victoire gloire esperance espoir '
          'charite foi grace amour ami amie colombe merlin martin loup lion '
          'harmonie melodie garance vanille cannelle jour nuit matin soir '
          'midi vie eau air terre gai aide charlotte '
          'max eden sam alarme urbain '
          // Mots du soin et du bureau relevés par la sonde de P2-1167.
          'vital manuel barbe serine constance conception '
          'placide gracieuse franco')
      .split(' ')
      .toSet();

  static final Set<String> _nomsDeCommunes = {
    for (final liste in communesParDepartement.values) ...liste.split('\n'),
  };

  /// Mots de liaison derrière lesquels un homographe désigne une personne.
  static const Set<String> _liaisonsDePersonne = {
    'à', 'a', 'avec', 'chez', 'pour', 'sans', 'contre', //
    'vers', 'voir', 'vu', 'vue', 'appeler', 'rappeler', 'prévenir', //
    'informer', 'accompagner', 'aider', 'lever', 'coucher', 'doucher',
  };

  static bool _derriereVerbeOuLiaison(
      String text, List<RegExpMatch> mots, int k) {
    if (mots[k].group(0)!.startsWith('d')) {
      if (_prenomElide.hasMatch(mots[k].group(0)!)) return true;
    }
    if (k == 0 ||
        !_blancs.hasMatch(text.substring(mots[k - 1].end, mots[k].start))) {
      return false;
    }
    final avant = mots[k - 1].group(0)!;
    return _liaisonsDePersonne.contains(avant) || estVerbeConjugue(avant);
  }

  static String _sansAccentPrenom(String mot) => normName(mot).toLowerCase();

  /// En casse ordinaire, seuls les noms écrits sans capitale (P2-337), voir
  /// [_enMinuscules] ; sinon tout. Le patronyme repris seul est jugé comme les
  /// autres : « verdier » repris seul reste à ce détecteur, « Verdier » à
  /// `NameDetector`.
  static List<DetectedEntity> _retenus(
          List<DetectedEntity> trouves, bool ordinaire) =>
      ordinaire
          ? [
              for (final e in trouves)
                if (_enMinuscules(e) case final gardee?) gardee
            ]
          : trouves;
}
