import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'communes_par_departement.dart';
import 'french_first_names.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';
import 'verbes_conjugues.dart';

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

  /// Civilités de genre : masquées avec la mention (P2-343 ; hors de la mention
  /// avant, P2-145).
  static const Set<String> _genre = {
    'm', 'mme', 'mlle', 'monsieur', 'madame', 'mademoiselle', //
  };

  // P2-1151 : « Mme refuse la toilette », « Le docteur absent ce matin ».

  static const String _espace = r'[ \t\u00A0\u202F]';

  /// Civilité écrite avec sa capitale, au bout du texte qui précède le mot, ou
  /// en tête de l'entité. « M » sans point, « MME », « LE DOCTEUR », « dr » et
  /// les minuscules n'y sont pas : le mot y reste masqué.
  static final RegExp _civiliteCapitalisee = RegExp(
      r'(?<![\p{L}\p{M}])(?:(?:Mme|Mlle|Monsieur|Madame|Mademoiselle|Docteur|'
      r'Professeur)\.?|M\.|(?:Le|La)'
      '$_espace'
      r'+(?:docteur|professeur))'
      '$_espace+\$',
      unicode: true);

  static final RegExp _motEnMinuscules = RegExp(r'\p{Ll}+$', unicode: true);

  /// Verbes des notes absents de [verbesConjuguesCourants].
  static const Set<String> _verbesDesNotes = {'chute', 'déambule', 'somnole'};

  /// Ce qui suit un verbe ou un état et pas, sauf exception, un nom. Ni « est »,
  /// « a » ou « va » (le mot est alors un sujet), ni « et » ou « ou ».
  static const Set<String> _suitesDeMotCourant = {
    'le', 'la', 'les', 'un', 'une', 'des', 'du', 'de', 'au', 'aux', 'à', //
    'ce', 'cet', 'cette', 'ces', 'sa', 'son', 'ses', 'leur', 'leurs',
    'en', 'dans', 'sur', 'sous', 'chez', 'vers', 'avec', 'sans', 'pour',
    'depuis', 'pendant', 'avant', 'après',
    'pas', 'plus', 'très', 'trop', 'bien', 'mal', 'peu', 'beaucoup', 'encore',
    'toujours', 'jamais', 'rien', 'aussi', 'seul', 'seule',
    'tout', 'toute', 'tous', 'toutes', 'hier', 'demain', "aujourd'hui",
    'aujourd’hui',
  };

  /// Derrière un état ou un métier, ces mots ouvrent un nom de lieu ou de
  /// famille (« M. absent du verger ») : le mot reste masqué.
  static const Set<String> _suitesDeNom = {
    'de', 'du', 'des', 'le', 'la', 'les', //
  };

  static final RegExp _finDeProposition =
      RegExp('$_espace' r'*(?:[.;:!?…)»\r\n]|$)');

  /// Virgule puis mot : « Mme triste, julie » peut être « NOM, prénom ».
  static final RegExp _virgule =
      RegExp('$_espace*,$_espace' r'*([\p{L}\p{M}]*)', unicode: true);

  static final RegExp _motSuivant = RegExp(
      '$_espace'
      r"+(?:([ld])['’]|([\p{L}\p{M}]+(?:['’]hui)?))"
      '(?:$_espace*'
      r'([\p{L}\p{M}]+))?',
      unicode: true);

  /// Un âge, une adresse ou « née » ensuite : la ligne désigne une personne,
  /// même après une virgule ou un retour à la ligne.
  static final RegExp _ficheDePersonne = RegExp(
      r'[ \t\u00A0\u202F]*,?\s*(?:\p{N}|n[ée]e?(?![\p{L}]))',
      unicode: true);

  static bool _suiteDeVerbeOuDEtat(String texte, int fin, String mot) {
    if (_ficheDePersonne.matchAsPrefix(texte, fin) != null) return false;
    if (_finDeProposition.matchAsPrefix(texte, fin) != null) return true;
    final virgule = _virgule.matchAsPrefix(texte, fin);
    if (virgule != null) return !_prenom(virgule.group(1)!.toLowerCase());
    final m = _motSuivant.matchAsPrefix(texte, fin);
    if (m == null) return false;
    final elision = m.group(1);
    final suite = elision == null ? m.group(2)! : '${elision}e';
    if (!_suitesDeMotCourant.contains(suite)) return false;
    // « Mme tousse de Dole » : une capitale derrière la suite, c'est un lieu ou
    // un nom, le mot qui précède peut en être un aussi.
    final apres = m.group(3);
    if (apres != null && apres[0] != apres[0].toLowerCase()) return false;
    final verbe =
        verbesConjuguesCourants.contains(mot) || _verbesDesNotes.contains(mot);
    return verbe || apres == null || !_suitesDeNom.contains(suite);
  }

  /// Minuscules sans accents ni diacritiques : « AGITE » et « agité » sont le
  /// même mot quand il s'agit de ne pas rendre un nom.
  static String _plieCourant(String texte) {
    var plie =
        texte.toLowerCase().replaceAll(RegExp(r'\p{M}', unicode: true), '');
    for (final (accents, lettre) in _accentsPlies) {
      plie = plie.replaceAll(accents, lettre);
    }
    return plie;
  }

  static final List<(RegExp, String)> _accentsPlies = [
    (RegExp('[éèêë]'), 'e'), (RegExp('[àâä]'), 'a'), (RegExp('[îï]'), 'i'), //
    (RegExp('[ôö]'), 'o'), (RegExp('[ùûü]'), 'u'), (RegExp('ç'), 'c'),
  ];

  /// Fin de phrase devant une position. Le point d'une civilité (« M. Absent »)
  /// n'en est pas une.
  static final RegExp _teteDePhrase = RegExp(
      r'(?:^|[\r\n]|(?<!(?<![\p{L}])(?:M|Mr|Dr|Pr|Mme|Mlle|St))\.|[!?…])'
      '$_espace'
      r'*(?:[-–—•*«"(]'
      '$_espace'
      r'*)?$',
      unicode: true);

  /// [mot] est-il écrit dans [texte] avec une capitale, hors tête de phrase
  /// (« Les Triste », « Paul Le Confus », « Nom : ABSENT ») ?
  static bool _ecritAvecCapitale(String texte, String mot) {
    for (final m in RegExp('(?<![\\p{L}])$mot(?![\\p{L}])',
            caseSensitive: false, unicode: true)
        .allMatches(texte)) {
      final initiale = texte[m.start];
      if (initiale != initiale.toLowerCase() &&
          !_enTeteDePhrase(texte, m.start)) {
        return true;
      }
    }
    return false;
  }

  /// Les mots de la règle que [texte] écrit comme des noms (capitale hors tête
  /// de phrase, ou tout en capitales), pliés : « Nom : ABSENT » n'est pas masqué,
  /// mais « Vu M. absent » doit le rester dans la pièce suivante d'un dossier.
  static Set<String> motsEcritsCommeNoms(String texte) {
    final mots = <String>{};
    for (final m in _motAvecCapitale.allMatches(texte)) {
      final ecrit = m.group(0)!;
      final mot = ecrit.toLowerCase();
      if (!NameDetector.estMotCourantApresCivilite(mot) ||
          NameDetector.estAussiPatronyme(mot) ||
          mots.contains(_plieCourant(mot))) {
        continue;
      }
      if ((ecrit.length > 1 && ecrit == ecrit.toUpperCase()) ||
          !_enTeteDePhrase(texte, m.start)) {
        mots.add(_plieCourant(mot));
      }
    }
    return mots;
  }

  static final RegExp _motAvecCapitale =
      RegExp(r'(?<![\p{L}\p{M}])\p{Lu}[\p{L}\p{M}]*', unicode: true);

  static bool _enTeteDePhrase(String texte, int position) {
    final debut = position > 12 ? position - 12 : 0;
    final tete = _teteDePhrase.firstMatch(texte.substring(debut, position));
    // Au bord de la fenêtre, « ^ » ne dit pas le début du texte.
    return tete != null && !(debut > 0 && tete.start == 0 && tete.end == 0);
  }

  /// [entites] sans les mots courants pris pour des noms derrière une civilité.
  ///
  /// La règle retire du masquage, sur le résultat final. Un mot n'est rendu que
  /// s'il est de la liste, n'est ni un patronyme INSEE ni un prénom, est écrit
  /// en minuscules derrière une civilité capitalisée, suivi comme un verbe ou un
  /// état, et **n'est masqué nulle part ailleurs** : ni dans ce texte (une autre
  /// entité, ou une de ses mentions qui ne remplit pas ces conditions), ni dans
  /// ce que le dossier a déjà masqué ([masquesDuDossier]).
  static List<DetectedEntity> sansMotsCourants(String texte,
      List<DetectedEntity> entites, Iterable<String> masquesDuDossier) {
    final rendables = <DetectedEntity, String>{};
    for (final e in entites) {
      if (e.type != EntityType.nom) continue;
      final valeur = texte.substring(e.start, e.end);
      final mot = _motEnMinuscules.firstMatch(valeur)?.group(0);
      if (mot == null ||
          !NameDetector.estMotCourantApresCivilite(mot) ||
          NameDetector.estAussiPatronyme(mot) ||
          _prenom(mot)) {
        continue;
      }
      final motDebut = e.end - mot.length;
      final avant =
          texte.substring(motDebut > 40 ? motDebut - 40 : 0, motDebut);
      final civilite = _civiliteCapitalisee.firstMatch(avant);
      // L'entité ne porte rien d'autre que la civilité et le mot.
      if (civilite == null ||
          e.start < motDebut - (avant.length - civilite.start) ||
          !_suiteDeVerbeOuDEtat(texte, e.end, mot)) {
        continue;
      }
      rendables[e] = _plieCourant(mot);
    }
    if (rendables.isEmpty) return entites;
    final ailleurs = _plieCourant([
      for (final e in entites)
        if (!rendables.containsKey(e)) e.value,
      ...masquesDuDossier,
    ].join('\n'));
    final gardes = <String>{
      for (final mot in rendables.values.toSet())
        if (RegExp('(?<![\\p{L}])$mot(?![\\p{L}])', unicode: true)
            .hasMatch(ailleurs))
          mot
    };
    // Une seule lecture du texte par mot, quel que soit son nombre de mentions.
    final mots = {
      for (final e in rendables.keys)
        _motEnMinuscules.firstMatch(e.value)!.group(0)!,
    };
    for (final mot in mots) {
      if (_ecritAvecCapitale(texte, mot)) gardes.add(_plieCourant(mot));
    }
    return [
      for (final e in entites)
        if (!rendables.containsKey(e) || gardes.contains(rendables[e])) e,
    ];
  }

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

  static final RegExp _debutCivilite =
      RegExp(r'^(\p{L}+)\.?[ \t\u00A0\u202F]+', unicode: true);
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
    final depart =
        debut != null && _civilites.contains(debut.group(1)!.toLowerCase())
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

  @override
  List<DetectedEntity> detect(String original) {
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
            titreAdmis(i)) {
          direct = finDuNom(i + 1);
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
        if (estVerbeConjugue(suivant) || _motDeLaPhrase(suivant)) {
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

    // Seconde passe (P2-144) : patronymes établis ci-dessus ou par le
    // dossier, repris seuls.
    final connus = <String>{
      ...knownSurnames,
      ...etablisAvant,
      for (final e in trouves)
        if (patronymeEtabli(e.value, e.confidence) case final p?) p,
    };
    if (connus.isEmpty) return _retenus(trouves, ordinaire);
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
    return _retenus(trouves, ordinaire);
  }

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
