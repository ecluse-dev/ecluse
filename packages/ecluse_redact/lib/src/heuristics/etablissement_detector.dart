import 'package:ecluse_core/ecluse_core.dart';

import 'arret_devant_civilite.dart';
import 'communes_par_departement.dart';
import 'etablissement_keywords.dart';
import 'french_first_names.dart';
import 'metier_patronyme_detector.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';
import 'prenom_insee_detector.dart';
import 'tableau_csv.dart';
import 'vocabulaire_courant.dart';

/// Détecteur heuristique de noms d'établissements — **v0 de
/// démonstration**.
///
/// Motif : un mot-clé caractéristique du secteur médico-social (`Foyer`,
/// `Résidence`, `IME`, `ITEP`, `ESAT`, `EHPAD`, `MAS`, `FAM`, `Centre`,
/// `CH`, `SSIAD`, `Clinique`, `Hôpital`, `Lycée`) suivi d'un nom propre. Un
/// établissement nommé participe au pouvoir d'identification d'une
/// personne (« le directeur de l'EHPAD Les Tilleuls ») au même titre
/// qu'un nom de personne — voir la philosophie du README racine sur le
/// faisceau d'indices. Confiance modérée (0.7) : le mot-clé est un indice
/// fort, mais le nom propre qui suit n'est pas validé (pas d'annuaire des
/// établissements embarqué).
///
/// Le nom qui suit le mot-clé est capté par une **règle de frontière**,
/// pas par un plafond numérique de mots (voir le corpus de mesure du
/// 31/07 : un plafond `{0,3}` tronque les noms légitimes longs et ne
/// protège pas contre l'absorption d'un mot sans rapport — les deux
/// défauts sont les deux faces du même plafond arbitraire). Le nom
/// s'étend tant que le token suivant est un mot en casse de titre ou en
/// capitales, ou un connecteur d'une liste fermée (`de`, `du`, `des`,
/// `le`, `la`, `les`, `d'`, `l'`, `sur`, `en`, `aux`, `au`) — le connecteur
/// n'est jamais absorbé seul : s'il n'est suivi d'aucun mot valide, il
/// n'est pas non plus capté (« Centre Hospitalier de garde » s'arrête à
/// `Hospitalier`, pas de connecteur qui traîne). Il s'arrête à la première
/// ponctuation, au premier saut de ligne, ou au premier mot en minuscule
/// hors liste de connecteurs.
///
/// **Mots génériques (P2-301).** Un type écrit en toutes lettres (« Résidence »,
/// « Foyer », « Centre »…) suivi *seulement* de mots de [motsGeneriques]
/// (« Résidence Autonomie », « Foyer D'accueil Médicalisé », « Centre
/// Social ») désigne une catégorie, pas un établissement : il n'est pas
/// masqué. Sans cette garde, 2 063 documents sur 200 000 phrases du soin sans
/// personne portaient ce masquage (P2-295). La garde ne vaut ni pour un sigle
/// (« CH Services » reste masqué), ni pour un nom entre guillemets, ni dès
/// qu'un mot hors liste figure dans le nom (« Résidence Autonomie Horizon »
/// est masqué en entier). **Limite assumée** : la liste ne connaît que ce
/// qu'elle contient ; un établissement réellement nommé « Résidence
/// Autonomie » ne serait pas masqué (voir `LIMITES.md`, 5.2).
///
/// **Texte abîmé (P2-328, décision du 29 novembre, point 4).** La comparaison
/// se fait sans accents et avec la confusion d'OCR « 1 » lu pour « l » :
/// « Medicalise » et « Médica1isé » sont le même mot générique que
/// « Médicalisé ». Sans cela, un texte relu par OCR ou saisi sans accents
/// voyait son foyer d'accueil masqué à tort (6 sur 2 880 documents abîmés,
/// P2-326). La liste ne s'élargit pas : une forme n'est reconnue que si sa
/// forme normalisée est exactement celle d'un mot de [motsGeneriques].
final class EtablissementDetector implements EntityDetector {
  /// [lectureAjoutee] faux (défaut) : la lecture de `main`, octet pour octet
  /// (même motif, mêmes filtres). Vrai : la lecture de P2-462 (insécables,
  /// mot outil devant le sigle, garde des voies, mots qui ne sont pas des
  /// lieux). `Ecluse.redact` en fait l'UNION avec la lecture de `main`
  /// (additive par construction, reprise 3/5 de #824) : la seconde instance ne
  /// retire jamais un caractère que la première ou un autre détecteur masque.
  const EtablissementDetector({this.lectureAjoutee = false});

  /// Voir le constructeur.
  final bool lectureAjoutee;

  /// Mots génériques (en minuscules) qui, seuls derrière un type en toutes
  /// lettres, ne forment pas un nom d'établissement. Liste fermée et
  /// extensible : y ajouter un mot revient à parier qu'aucun établissement ne
  /// porte ce seul mot comme nom (P2-295, question 2). Les deux écritures de
  /// l'apostrophe sont présentes.
  static const Set<String> motsGeneriques = {
    'autonomie',
    "d'accueil",
    'd’accueil',
    'médicalisé',
    'médicalisée',
    'services',
    'social',
    'agricole',
  };

  /// Formes normalisées de [motsGeneriques] (voir [_normalise]), calculées une
  /// fois : la liste publique reste celle des formes accentuées.
  static final Set<String> _motsGeneriquesNormalises =
      motsGeneriques.map(_normalise).toSet();

  static const String _accentuees = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœ';
  static const String _sansAccent = 'aaaaaaceeeeiiiinooooouuuuyyo';

  /// Minuscules, sans accents, « 1 » lu « l » (confusion d'OCR). Ne change ni
  /// l'apostrophe ni la longueur utile : « d'accuei1 » devient « d'accueil ».
  /// « œ » devient « o » (et non « oe ») : aucun mot de la liste n'en contient,
  /// la forme n'a donc aucun effet sur la liste actuelle.
  static String _normalise(String mot) {
    final b = StringBuffer();
    for (final c in mot.toLowerCase().split('')) {
      final i = _accentuees.indexOf(c);
      if (i >= 0) {
        b.write(_sansAccent[i]);
      } else if (c == '1') {
        b.write('l');
      } else {
        b.write(c);
      }
    }
    return b.toString();
  }

  @override
  EntityType get type => EntityType.etablissement;

  static const _keywords = etablissementKeywords;

  /// Tous les mots-clés lus par l'une ou l'autre lecture, dans l'ordre de
  /// priorité (les types de P2-454 en dernier : un mot-clé déjà connu garde la
  /// main à la même position). Une seule liste, lue par [_patternMain],
  /// [_pattern] et [_typeEtMotsGeneriques] : avant P2-482 elle était recopiée
  /// à trois endroits (#824, #826, #828).
  static final List<String> _tousLesMotsCles = [
    ..._keywords,
    ...etablissementKeywordsMinuscules,
    ...etablissementTypesDuSoin,
  ];

  /// Liste fermée de connecteurs — jamais absorbés seuls, uniquement
  /// lorsqu'ils sont suivis d'un mot valide (voir [_segment]).
  static const String _connector =
      "(?:de|du|des|le|la|les|sur|en|aux|au|d['’]|l['’])";

  static const String _word = "[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿ'’\\-]*";

  /// Un connecteur optionnel obligatoirement suivi d'un mot. Si un
  /// connecteur est présent mais qu'aucun mot valide ne suit (mot en
  /// minuscule, ponctuation, saut de ligne, fin de texte), tout le
  /// segment échoue — pas seulement la partie connecteur — et la
  /// répétition dans [_pattern] s'arrête avant, sans l'absorber.
  static const String _segment = '(?:$_connector[ \\t]+)?$_word';

  // Frontière de mot à gauche : évite qu'un mot-clé court (« CH ») ne matche
  // comme sous-chaîne d'un mot plus long (ex. « SANDWICH ») — les mots-clés
  // plus longs étaient déjà protégés de fait par l'espace obligatoire qui
  // suit, mais pas côté gauche. Écrite `(?<![\wÀ-ÿ])` et non `\b` : `\b` ne
  // connaît pas les lettres accentuées, « CH » était trouvé au milieu de
  // « BUËCH » et « VAL BUË » restait en clair (P2-207).
  //
  // `[ \t]` plutôt que `\s` entre le mot-clé et le nom, et entre chaque
  // segment du nom : un nom d'établissement ne traverse jamais un saut de
  // ligne dans un document réel — `\s` matcherait aussi le saut de ligne
  // et fusionnerait deux entités sans rapport (bug corrigé précédemment).
  /// Lecture de `main` (avant P2-462), **inchangée** : c'est la lecture par
  /// défaut de toutes les instances, y compris celles que `NameDetector`,
  /// `AdresseDetector` et `MinusculesRecapitaliseDetector` construisent.
  static final RegExp _patternMain = RegExp(
    r'(?<![\wÀ-ÿ])'
    // Les types de P2-454 en dernier : un mot-clé déjà connu garde la main à
    // la même position.
    '(?:${_tousLesMotsCles.join('|')})'
    // Nom entre guillemets (« Les Tilleuls », "Les Tilleuls") ou nu.
    '[ \\t]+(?:["«“][ \\t]?$_segment(?:[ \\t]+$_segment)*[ \\t]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Lecture ajoutée par P2-462 ([lectureAjoutee]). L'espace insécable
  /// (U+00A0) et l'insécable fine (U+202F) sont tolérées entre un SIGLE du soin
  /// et son nom, et à l'intérieur des guillemets français (« Les Tilleuls »).
  /// Après un mot-clé qui n'est pas un sigle (« Centre », « Clinique »,
  /// « Foyer »…), elles ne sont admises que HORS d'un nom de voie (P2-487) :
  /// dans « 12 rue du Centre⍽Hospitalier » le mot-clé est un nom de voie, la
  /// garde [_commenceDansUneVoie] écarte la lecture et l'adresse garde la main
  /// (sonde de #824, Q1 à Q10). Le blanc entre les segments du nom ne change
  /// pas.
  static final RegExp _pattern = RegExp(
    r'(?<![\wÀ-ÿ])'
    '(?:${_tousLesMotsCles.join('|')})'
    '[ \\t\u00A0\u202F]+'
    '(?:["«“][ \\t\u00A0\u202F]?$_segment(?:[ \\t]+$_segment)*'
    '[ \\t\u00A0\u202F]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Formes lues de [etablissementTypesNommes] et
  /// [etablissementTypesNommesTitre] (P2-482) : minuscules, initiale capitale,
  /// titre, apostrophe droite et typographique. Les plus longues d'abord (la
  /// première alternative qui convient l'emporte).
  static final List<String> _typesNommes = (() {
    final formes = <String>{};
    for (final t in etablissementTypesNommes) {
      for (final f in [t, t[0].toUpperCase() + t.substring(1)]) {
        formes
          ..add(f)
          ..add(f.replaceAll("'", '’'));
      }
    }
    for (final t in etablissementTypesNommesTitre) {
      formes
        ..add(t)
        ..add(t.replaceAll("'", '’'));
    }
    // P2-557 : minuscules SEULES, sans la forme à initiale capitale (les
    // capitales de « Hôpital », « Lycée », « Centre » sont déjà des mots-clés
    // et les autres restent hors périmètre de cette règle).
    formes.addAll(_typesEnMinuscules);
    return formes.toList()..sort((a, b) => b.length - a.length);
  })();

  /// Types écrits en minuscules dans une phrase (« il est allé au lycée
  /// Brindille », « à l'hôpital Saint Joseph »), P2-557. Mesure P2-556 : sur
  /// `main`, 231 caractères de nom sur 254 restaient en clair derrière ces
  /// types, sauf « foyer ». Ils ne sont lus que suivis d'un nom propre
  /// capitalisé (« le lycée fermera » reste en clair) et jamais seuls devant
  /// un mot générique ou d'usage (« le centre Ville », « l'école Primaire »).
  /// Formes avec et sans accents : un texte saisi sans accents ou relu par
  /// OCR s'écrit « lycee », « ecole ». Règle qui AJOUTE du masquage : elle
  /// n'agit que là où aucune autre entité n'a déjà lu le type.
  static const List<String> _typesEnMinuscules = [
    'hôpital', 'hopital', 'lycée', 'lycee', 'crèche', 'creche', //
    'école', 'ecole', 'centre', 'collège', 'college', 'institut', //
    // P2-585 : « à l'établissement Les Tilleuls » restait en clair sur `main`.
    'établissement', 'etablissement',
  ];

  /// Mots (formes normalisées) qui, seuls derrière un type de
  /// [_typesEnMinuscules], désignent une catégorie ou un usage et non un
  /// établissement. Liste FERMÉE, écrite d'après le sens commun, sans nom
  /// propre : elle ne généralise pas (mesure « hors liste » dans la PR).
  static const Set<String> _motsDeCategorie = {
    'ville', 'primaire', 'maternelle', 'elementaire', 'public', 'publique',
    'prive', 'privee', 'medical', 'medicale', 'commercial', 'commerciale', //
    'professionnel', 'professionnelle', 'hospitalier', 'hospitaliere',
    'technique', 'general', 'generale', 'specialise', 'specialisee',
    'universitaire', 'regional', 'regionale', 'departemental',
    'departementale', 'municipal', 'municipale', 'communal', 'communale',
    'national', 'nationale', 'culturel', 'culturelle', 'sportif', 'sportive',
    'polyvalent', 'polyvalente', 'agricole', 'social', 'sociale',
    'hier', 'demain', 'je', 'il', 'elle', 'on', 'nous', 'vous', 'ils', 'elles',
  };

  /// « Centre hospitalier de Vesoul » (P2-906, fiche A de P2-882) : C
  /// majuscule, h minuscule, la graphie courante, que ni le mot-clé « Centre »
  /// (il exige un nom capitalisé juste après) ni « centre hospitalier » (tout
  /// en minuscules) ne lisaient. La forme exige « de », « du », « des » ou
  /// « d’ » puis un mot capitalisé : « Centre hospitalier de jour » et un nom
  /// sans « de » (« Centre hospitalier Louis Pasteur ») ne sont pas lus. Lit
  /// aussi « centre hospitalier universitaire de X ».
  static final RegExp _patternCentreHospitalier = RegExp(
    r'(?<![\wÀ-ÿ])[Cc]entre[ \t\u00A0\u202F]+hospitalier'
    r'(?:[ \t\u00A0\u202F]+[Uu]niversitaire)?[ \t\u00A0\u202F]+'
    r"(?:(?:de[ \t]+la|de[ \t]+l['’]|des|de|du|d['’])[ \t]*)"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Mots (formes normalisées) qui, derrière « Centre hospitalier de », disent
  /// une fonction, un service ou une direction et non un lieu. Liste fermée,
  /// sans nom de lieu ni de personne ; elle complète [_estNomPropre].
  static const Set<String> _fonctionsDeCentre = {
    'jour', 'nuit', 'reference', 'proximite', 'secteur', 'rattachement', //
    'recours', 'territoire', 'garde', 'sante', 'soins', 'direction',
    'etablissement', 'service',
  };

  /// Vrai si [mot] peut nommer le lieu d'un centre hospitalier : une commune
  /// du référentiel, même homonyme d'un mot courant (« Lure »), ou un mot que
  /// [_estNomPropre] retient et qui n'est pas une fonction.
  static bool _nommeUnCentre(String mot) {
    final cle = _normalise(mot);
    if (_fonctionsDeCentre.contains(cle)) return false;
    return _communesUnMot.contains(mot.toLowerCase()) || _estNomPropre(mot);
  }

  /// Lectures de [_patternCentreHospitalier] qui n'ajoutent rien à [deja] et ne
  /// commencent pas dans un nom de voie (l'adresse garde la main). Règle qui
  /// AJOUTE du masquage. Ne lit que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _centresHospitaliers(
      String text, List<DetectedEntity> deja) sync* {
    for (final match in _patternCentreHospitalier.allMatches(text)) {
      if (deja.any((e) => e.start < match.end && match.start < e.end)) {
        continue;
      }
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(1)!.split(RegExp('[ \\t]+'));
      if (!mots.any((m) => m[0] != m[0].toLowerCase() && _nommeUnCentre(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Qualificatifs qui, entre un type et « de / du / des », disent d'un lieu
  /// de soin, de vie ou d'école (P2-1860). Liste fermée, sans nom propre :
  /// « le cabinet de Zelgof » n'en porte pas et reste à la lecture des noms.
  static const String _qualificatifDeLieu = r'(?:(?:de|d[’'
      r"'])[ \u00A0\u202F]*)?(?:intercommunale?|ophtalmologique|dentaire|"
      r'mutualiste|tutélaire|hospitali(?:er|ère)|maternelle|élémentaire|'
      r'primaire|médico[- ]social|médicalisée?|médicale?|spécialisée?|'
      r'psychiatrique|gériatrique|départementale?|régionale?|communale?|'
      r'privée?|publique|social|santé|mentale|proximité)';

  /// « clinique ophtalmologique de la Lanterne », « établissement de santé
  /// mentale du Vallon » (P2-1860, règle R2 de P2-1836 : 200 sur 200 en clair).
  /// Un qualificatif est exigé, sauf pour « pharmacie du / de la / des ».
  static final RegExp _patternTypeQualifieComplement = RegExp(
    r'(?<![\wÀ-ÿ])(?:'
    r'(?:(?:[Cc]entre|[Mm]aison|[Ff]oyer|[Ll]aboratoire|[Cc]linique|'
    r'[Pp]olyclinique|[Rr]ésidence|[Hh]ôpital|[Éé]tablissement|'
    r'[Aa]ssociation|[Gg]roupe|[Éé]cole|[Cc]abinet|[Pp]harmacie|[Ii]nstitut)'
    '(?:[ \u00A0\u202F]+$_qualificatifDeLieu){1,3}'
    r'[ \u00A0\u202F]+'
    r'(?:de[ \u00A0\u202F]+la[ \u00A0\u202F]+|de[ \u00A0\u202F]+l[’'
    r"'][ \u00A0\u202F]*|(?:de|du|des)[ \u00A0\u202F]+|d[’']))"
    r'|[Pp]harmacie[ \u00A0\u202F]+(?:de[ \u00A0\u202F]+la|du|des)'
    r'[ \u00A0\u202F]+)'
    '($_word(?:[ \u00A0\u202F]+$_word){0,3})',
  );

  /// Mots à majuscule qui, derrière le complément, ne désignent aucun lieu
  /// (formes normalisées) : « l’association tutélaire des Familles ».
  static const Set<String> _complementsSansNom = {
    'sante', 'famille', 'familles', 'sport', 'ville', 'commune',
    'departement', 'region', 'etat', 'vie', 'jour', 'nuit', 'quartier',
    'secteur', 'village', 'canton', 'chirurgie', 'medecine', 'maternite',
    'urgences', //
  };

  static final RegExp _motACapitaleSuivant = RegExp(
      r'[ \t\u00A0\u202F\r\n(\-–’'
      r"']+(\p{Lu}\p{L}*)",
      unicode: true);

  /// Lectures de [_patternTypeQualifieComplement]. Rien n'est lu si le nom est
  /// un prénom ou s'il est suivi d'un autre mot à majuscule : la personne reste
  /// à la lecture des noms, qui l'apprend ; en prendre la moitié l'en
  /// empêcherait. Règle qui AJOUTE du masquage. Ne lit que la forme, jamais
  /// n'imprime la valeur.
  static Iterable<DetectedEntity> _typesQualifiesAComplement(
      String text) sync* {
    for (final match in _patternTypeQualifieComplement.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final nom = match.group(1)!;
      final mots = RegExp('[^ \u00A0\u202F]+').allMatches(nom).toList();
      final cles = [for (final m in mots) _normalise(m.group(0)!)];
      final tete = cles.first;
      if (_civilites.contains(tete) ||
          _complementsSansNom.contains(tete) ||
          _motsDeCategorie.contains(tete) ||
          _motsGeneriquesNormalises.contains(tete) ||
          _qualificatifsGeneriques.contains(tete) ||
          _qualificatifsDeService.contains(tete) ||
          _qualificatifsDeType.contains(tete) ||
          _categoriesCitees.contains(tete) ||
          _adjectifOuSpecialite.hasMatch(tete) ||
          _tetesQuiNeNommentPas.contains(tete) ||
          _nonNomsApresArticle.contains(tete) ||
          _jourOuQualificatif.contains(tete) ||
          _motDeRole(tete)) {
        continue;
      }
      // Un seul mot (deux après « Saint »), et aucun autre mot à majuscule
      // derrière, sauf une civilité : « de Kiné Zelgof » absorbé empêcherait
      // le dossier d'apprendre « Zelgof » (sonde de #2557).
      final n =
          mots.length > 1 && const {'saint', 'sainte'}.contains(tete) ? 2 : 1;
      if (n == 1 && frenchFirstNames.contains(tete)) continue;
      final fin = match.end - nom.length + mots[n - 1].end;
      final suivant = _motACapitaleSuivant.matchAsPrefix(text, fin)?.group(1);
      if (suivant != null && !_civilites.contains(_normalise(suivant))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: fin,
        value: text.substring(match.start, fin),
        confidence: 0.7,
      );
    }
  }

  /// Types qu'aucune liste ne lisait (P2-926, mesure P2-922 : 36 / 36 en
  /// clair), suivis d'un nom À ARTICLE : « Centre médico-psychologique des
  /// Sapins », « Association Les Tilleuls », « unité La Roselière ». Sans
  /// article, rien n'est lu (« service Qualité », « Association Loi 1901 »).
  static final RegExp _patternTypesAArticle = RegExp(
    r'(?<![\wÀ-ÿ])'
    r'([Cc]entre[ \t\u00A0\u202F]+[Mm][eé]dico[- ][Pp]sychologique'
    r'|[Aa]ssociation|SARL|[Pp]harmacie|[Uu]nité|[Ss]ervice)'
    r'[ \t\u00A0\u202F]+'
    r'((?:[Ll]es|[Ll]a|[Ll]e|[Dd]es|[Dd]e[ \t]+la)[ \t\u00A0\u202F]+'
    r"|(?:[Dd]e[ \t]+)?[Ll]['’])"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Noms d'arbres, de fleurs et de lieux naturels (formes normalisées, au
  /// singulier). Liste fermée : derrière « service des » ou « unité de la »,
  /// un nom à majuscule est le plus souvent une fonction (« service des
  /// Admissions ») ; seuls ces mots y sont lus. Coût assumé et chiffré : un
  /// autre nom reste en clair sous cette forme.
  static const Set<String> _nomsDeNature = {
    'acacia', 'alisier', 'amandier', 'aubepine', 'bleuet', 'bouleau', //
    'bruyere', 'capucine', 'cedre', 'cerisier', 'charme', 'chataignier',
    'chene', 'clairiere', 'colline', 'coquelicot', 'cypres', 'eglantine',
    'erable', 'frene', 'genet', 'glycine', 'hetre', 'hirondelle', 'iris',
    'jonquille', 'lavande', 'lilas', 'magnolia', 'marronnier', 'meleze',
    'mimosa', 'muguet', 'myosotis', 'noisetier', 'noyer', 'olivier',
    'orchidee', 'oree', 'orme', 'peuplier', 'pin', 'platane', 'pommier',
    'prairie', 'primevere', 'roseaux', 'roseliere', 'roseraie', 'sapin',
    'saule', 'sorbier', 'source', 'tilleul', 'tournesol', 'tulipe',
    'verger', 'violette', //
  };

  static bool _motDeNature(String cle) =>
      _nomsDeNature.contains(cle) ||
      (cle.endsWith('s') &&
          _nomsDeNature.contains(cle.substring(0, cle.length - 1)));

  /// Gens, instances et moments (formes normalisées) qui suivent un article
  /// sans nommer un lieu (« Service Les Équipes », « unité Le Matin »). Liste
  /// fermée, sans nom de lieu ni de personne.
  static const Set<String> _nonNomsApresArticle = {
    'direction', 'conseil', 'coordination', 'equipe', 'equipes', 'service', //
    'secteur', 'famille', 'familles', 'resident', 'residents', 'patient',
    'patients', 'usager', 'usagers', 'ville', 'commune', 'demande', 'dossier',
    'reunion', 'visite', 'courrier', 'semaine', 'matin', 'soir', 'midi',
    'nuit', 'jour', 'mois', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi',
    'samedi', 'dimanche', //
  };

  /// Lectures de [_patternTypesAArticle]. Au moins un mot capitalisé qui peut
  /// nommer un lieu ([_nommeUnCentre]), ni civilité en tête ni mot de
  /// catégorie. Derrière « unité » et « service » avec « de » (« des », « de
  /// la », « de l’ »), seuls les noms de [_nomsDeNature]. Règle qui AJOUTE du
  /// masquage. Ne lit que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _typesAArticle(String text) sync* {
    for (final match in _patternTypesAArticle.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(3)!.split(RegExp('[ \\t]+'));
      if (_civilites.contains(_normalise(mots.first))) continue;
      final type = _normalise(match.group(1)!);
      final avecDe = match.group(2)!.toLowerCase().startsWith('d');
      if (avecDe &&
          (type == 'unite' || type == 'service') &&
          !_motDeNature(_normalise(mots.first))) {
        continue;
      }
      if (!mots.any((m) =>
          m[0] != m[0].toLowerCase() &&
          !_motsDeCategorie.contains(_normalise(m)) &&
          !_tetesQuiNeNommentPas.contains(_normalise(m)) &&
          !_nonNomsApresArticle.contains(_normalise(m)) &&
          (_motDeNature(_normalise(m)) || _nommeUnCentre(m)))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// P2-1788 (mesure P2-1663 : 36 noms sur 36 en clair) : « Institut », « FJT »
  /// et « Centre hospitalier » suivis d'**un seul** mot à capitale. Jamais à
  /// travers une tabulation ni devant un second mot à capitale (« Institut
  /// Marie Curie » reste au détecteur de noms).
  static final RegExp _patternTypeSuiviDUnSeulNom = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Ii]nstitut|FJT|[Cc]entre[ \u00A0\u202F]+hospitalier)'
    r'[ \u00A0\u202F]+'
    r"([A-ZÀ-ÖØ-ÞŒ][a-zà-öø-ÿœ]+(?:['’-][A-ZÀ-ÖØ-ÞŒ]?[a-zà-öø-ÿœ]+)*)"
    r'(?![\wÀ-ÿ])'
    r'(?![ \u00A0\u202F]+[A-ZÀ-ÖØ-ÞŒ])'
    // Une étiquette : « Effectif : 12 », « Capacité 20 », « Tél. ».
    r'(?![ \u00A0\u202F]*(?::|=|\t|n[°º]|\d{1,4}(?!\d)))',
  );

  /// Têtes (formes normalisées) qui ne nomment pas : étiquettes, mois,
  /// situation ou fonction que le vocabulaire courant ne porte pas.
  static const Set<String> _pasUnNomApresInstitut = {
    'ne', 'nee', 'tel', 'temoin', 'ferme', 'fermee', 'mars', 'avril', 'mai', //
    'juin', 'juillet', 'aout', 'nord', 'sud', 'est', 'ouest', 'central',
    'national', 'francais', 'superieur', 'thermal', 'parking', 'accueil',
    'secretariat', 'intercommunal', 'retour',
    // Sonde de #2469 : étiquettes avalées avec le type.
    'nom', 'prenom', 'patient', 'agent', 'medecin', 'occupant',
    'remarques', 'evaluation', 'compte', 'bilan',
    // Politesse, adverbes, mots d'usage et services.
    'merci', 'cordialement', 'bonjour', 'propose', 'attention', 'depuis',
    'avant', 'pendant', 'selon', 'toutefois', 'voisin', 'demande',
    'maternite', 'radiologie', 'pediatrie', 'admissions',
    'imagerie', 'reanimation', 'medico-educatif', 'medico-professionnel',
    'medico',
  };

  static final RegExp _adjectifDInstitut =
      RegExp(r'(?:iques?|aires?|icale?s?|ionale?s?|erale?s?)$');

  /// Lectures de [_patternTypeSuiviDUnSeulNom]. Règle qui AJOUTE du masquage.
  static Iterable<DetectedEntity> _typeSuiviDUnSeulNom(String text) sync* {
    for (final match in _patternTypeSuiviDUnSeulNom.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final tete = match.group(1)!;
      final cle = _normalise(tete);
      if (_pasUnNomApresInstitut.contains(cle) ||
          PrenomInseeDetector.etiquettesDeDonnee.contains(tete.toLowerCase()) ||
          _adjectifDInstitut.hasMatch(cle) ||
          _etiquettesDeFormulaire.contains(cle) ||
          _civilites.contains(cle) ||
          _motsDeCategorie.contains(cle) ||
          _jourOuQualificatif.contains(cle) ||
          _qualificatifsGeneriques.contains(cle) ||
          _fonctionsDeCentre.contains(cle) ||
          estMotNeutre(tete.toLowerCase()) ||
          vocabulaireCourant.contains(cle)) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Blanc entre deux mots d'un « Centre hospitalier » coupé par la mise en
  /// page (P2-923) : une seule fin de ligne, jamais un paragraphe vide.
  static const String _blancOuCoupure =
      r'(?:[ \t\u00A0\u202F]+(?:\r?\n[ \t\u00A0\u202F]*)?'
      r'|\r?\n[ \t\u00A0\u202F]*)';

  /// Suite de P2-906 (P2-923) : les mêmes mots, mais coupés par une fin de
  /// ligne, suivis de « régional », « intercommunal » ou « spécialisé », ou du
  /// nom sans « de » (« Centre hospitalier Louis Pasteur »).
  static final RegExp _patternCentreHospitalierSuite = RegExp(
    '(?<![\\wÀ-ÿ])[Cc]entre$_blancOuCoupure'
    'hospitalier'
    '(?:$_blancOuCoupure(?:[Rr]égional(?:$_blancOuCoupure[Uu]niversitaire)?'
    '|[Uu]niversitaire|[Ii]ntercommunal|[Ss]pécialisé))?'
    '$_blancOuCoupure'
    "((?:(?:de[ \\t]+la|de[ \\t]+l['’]|des|de|du|d['’])"
    '(?:$_blancOuCoupure)?)?)'
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Lectures de [_patternCentreHospitalierSuite]. Avec « de », mêmes filtres
  /// que [_centresHospitaliers]. Sans « de », ce qui suit est souvent une
  /// rubrique (« Service », « Bulletin ») : seuls sont lus une commune du
  /// référentiel, ou un prénom connu suivi d'un mot capitalisé (« Louis
  /// Pasteur »). Un nom seul hors référentiel reste en clair (coût chiffré
  /// dans P2-923). Règle qui AJOUTE du masquage (l'appelant réunit). Ne lit
  /// que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _centresHospitaliersSuite(String text) sync* {
    for (final match in _patternCentreHospitalierSuite.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(2)!.split(RegExp('[ \\t]+'));
      if (match.group(1)!.isEmpty) {
        if (!_nommeSansDe(mots)) continue;
      } else if (!mots.any((m) =>
          m[0] != m[0].toLowerCase() &&
          !_civilites.contains(_normalise(m)) &&
          !_motsDeCategorie.contains(_normalise(m)) &&
          _nommeUnCentre(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Vrai si [mots], lus sans « de » après « Centre hospitalier », ouvrent sur
  /// une commune ou sur « Prénom Nom ».
  static bool _nommeSansDe(List<String> mots) {
    final tete = mots.first;
    final cle = _normalise(tete);
    if (_tetesQuiNeNommentPas.contains(cle) ||
        _motsDeCategorie.contains(cle) ||
        _fonctionsDeCentre.contains(cle) ||
        _motsDUsageApresSigle.contains(cle) ||
        _qualificatifsGeneriques.contains(cle) ||
        estMotNeutre(tete.toLowerCase())) {
      return false;
    }
    if (_communesUnMot.contains(tete.toLowerCase())) return true;
    return mots.length > 1 &&
        frenchFirstNames.contains(cle) &&
        mots[1][0] != mots[1][0].toLowerCase();
  }

  /// Établissements ordinaires qu'aucune liste ne lisait (P2-918, mesure
  /// P2-910) : « maison de santé de X », « résidence autonomie X », « CCAS de
  /// X », « C.H. de X », « Ehpad de X ». Seule la résidence autonomie est lue
  /// sans « de » : les autres formes sans « de » restent en clair.
  static final RegExp _patternOrdinaires = RegExp(
    r'(?<![\wÀ-ÿ])'
    r'(?:(?:[Mm]aison[ \t\u00A0\u202F]+de[ \t\u00A0\u202F]+santé'
    r'(?:[ \t\u00A0\u202F]+pluri(?:disciplinaire|professionnelle))?'
    r'|CCAS|C\.H\.|[Ee]hpad)'
    r'[ \t\u00A0\u202F]+'
    r"(?:(?:de[ \t]+la|de[ \t]+l['’]|des|de|du|d['’])[ \t]*)"
    r'|[Rr]ésidence[- \u00A0\u202F]autonomie[ \t\u00A0\u202F]+'
    r"(?:(?:de[ \t]+la|de[ \t]+l['’]|des|de|du|d['’])[ \t]*)?)"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Lectures de [_patternOrdinaires] dont le nom peut être un lieu : mêmes
  /// filtres que « Centre hospitalier de » ([_nommeUnCentre]), ni civilité en
  /// tête ni mot de catégorie. Règle qui AJOUTE du masquage (l'appelant réunit,
  /// il ne retire rien). Ne lit que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _ordinaires(String text) sync* {
    for (final match in _patternOrdinaires.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(1)!.split(RegExp('[ \\t]+'));
      if (_civilites.contains(_normalise(mots.first))) continue;
      if (!mots.any((m) =>
          m[0] != m[0].toLowerCase() &&
          !_motsDeCategorie.contains(_normalise(m)) &&
          _nommeUnCentre(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Les mêmes types, suivis d'un article au lieu de « de » (P2-936) :
  /// « Ehpad Les X », « CCAS La X », « C.H. L’X ». L'article fait partie du
  /// nom, écrit avec ou sans majuscule ; le mot qui le suit en porte une.
  static final RegExp _patternOrdinairesArticle = RegExp(
    r'(?<![\wÀ-ÿ])'
    r'(?:[Mm]aison[ \t\u00A0\u202F]+de[ \t\u00A0\u202F]+santé'
    r'(?:[ \t\u00A0\u202F]+pluri(?:disciplinaire|professionnelle))?'
    r'|CCAS|C\.H\.|[Ee]hpad'
    r'|[Rr]ésidence[- \u00A0\u202F]autonomie)'
    r'[ \t\u00A0\u202F]+'
    r"(?:(?:[Ll]es|[Ll]a|[Ll]e)[ \t\u00A0\u202F]+|[Ll]['’])"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Mots (formes normalisées, au singulier) qui, derrière l'article, désignent
  /// les gens, une instance, un moment ou un document : « Ehpad La Direction »,
  /// « CCAS Les Familles ». Liste fermée, sans nom de lieu ni de personne. Coût
  /// assumé : un établissement nommé d'un seul de ces mots reste en clair.
  static const Set<String> _motsDeRoleApresArticle = {
    'direction', 'directeur', 'directrice', 'president', 'presidente', //
    'conseil', 'bureau', 'commission', 'comite', 'coordination', 'equipe',
    'service', 'secteur', 'secretariat', 'accueil', 'cadre', 'medecin',
    'infirmier', 'infirmiere', 'psychologue', 'soignant', 'agent', 'referent',
    'referente', 'personnel', 'resident', 'residente', 'famille',
    'patient', 'patiente', 'usager', 'proche', 'aidant', 'aidante', //
    'ville', 'commune', 'mairie', 'departement', 'region', 'etat', //
    'demande', 'dossier', 'bilan', 'projet', 'reunion', 'visite', 'courrier',
    'admission', 'sortie', 'aide', 'soin', 'repas', 'animation', //
    'semaine', 'matin', 'soir', 'midi', 'nuit', 'jour', 'mois', 'lundi',
    'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  };

  static bool _motDeRole(String cle) =>
      _motsDeRoleApresArticle.contains(cle) ||
      (cle.endsWith('s') &&
          _motsDeRoleApresArticle.contains(cle.substring(0, cle.length - 1)));

  /// Lectures de [_patternOrdinairesArticle] : mêmes filtres que
  /// [_ordinaires] (ni civilité en tête, au moins un mot capitalisé qui peut
  /// nommer un lieu), pour que « Ehpad La Direction » ou « CCAS Le Mardi »
  /// restent lisibles. Règle qui AJOUTE du masquage. Ne lit que la forme,
  /// jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _ordinairesArticle(String text) sync* {
    for (final match in _patternOrdinairesArticle.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(1)!.split(RegExp('[ \\t]+'));
      final tete = _normalise(mots.first);
      if (_civilites.contains(tete) || tete == 'dre') continue;
      if (!mots.any((m) =>
          m[0] != m[0].toLowerCase() &&
          !_motsDeCategorie.contains(_normalise(m)) &&
          !_tetesQuiNeNommentPas.contains(_normalise(m)) &&
          !_motDeRole(_normalise(m)) &&
          _nommeUnCentre(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// « centre social Les Tilleuls », « maison de quartier La Ruche » (P2-1859,
  /// règle R1 de P2-1836 : 171 sur 200 en clair en tout ou partie). Un
  /// qualificatif de la liste fermée est exigé : « la maison Le Gall » est le
  /// domicile d'une personne, et son nom doit rester à la lecture des noms. Le
  /// nom s'ouvre par un article **à majuscule** suivi d'un mot à majuscule :
  /// « le centre social. La famille » n'est pas lu.
  static final RegExp _patternTypeQualifieArticle = RegExp(
    r'(?<![\wÀ-ÿ])(?:[Cc]entre|[Mm]aison)'
    r'(?:[ \t\u00A0\u202F]+(?:social|socio[- ]?culturel|culturel|médico-social'
    r'|de[ \t]+(?:jour|loisirs|quartier|santé|vie|retraite)'
    r"|d['’](?:accueil|hébergement|enfants|animation)"
    r"|des[ \t]+adolescents|de[ \t]+l['’]enfance)){1,2}"
    r'[ \t\u00A0\u202F]+'
    r"(?:(?:Les|La|Le)[ \t\u00A0\u202F]+|L['’])"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Étiquettes de formulaire que les listes de métiers et de données ne
  /// portent pas : « … La Ruche Nom : Zelgof », « … La Ruche Date de naissance ».
  static const Set<String> _etiquettesApresLeNom = {
    'nom', 'prenom', 'tel', 'date', 'contact', 'mail', //
  };

  /// « Né le : », « Personne de confiance : », « N° CAF : » : un mot à
  /// majuscule, au plus cinq mots en minuscules ou sigles, puis deux-points.
  static final RegExp _etiquetteADeuxPoints = RegExp(
    r"\p{Lu}[\p{L}\p{M}'’().°-]*"
    r"(?:[ \u00A0\u202F]+(?:\p{Ll}[\p{L}'’().°-]*|\p{Lu}{2,}\.?)){0,5}"
    r'[ \u00A0\u202F]*:',
    unicode: true,
  );

  /// Vrai si [mot], collé derrière le nom de l'établissement, ouvre autre chose
  /// que lui : une civilité, un prénom, un métier, un rôle ou une étiquette.
  static bool _finitLeNom(String mot) {
    final cle = _normalise(mot);
    return _civilites.contains(cle) ||
        frenchFirstNames.contains(cle) ||
        _etiquettesApresLeNom.contains(cle) ||
        PrenomInseeDetector.etiquettesDeDonnee.contains(mot.toLowerCase()) ||
        NameDetector.estMotDeRole(mot) ||
        MetierPatronymeDetector.estMetier(mot);
  }

  /// Lectures de [_patternTypeQualifieArticle]. Le nom s'arrête devant une
  /// tabulation ou un mot de [_finitLeNom] : « … Les Tilleuls Tuteur Zelgof »
  /// garde le nom de la personne à la lecture des noms, qui l'apprend. Règle
  /// qui AJOUTE du masquage. Ne lit que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _typesQualifiesAArticle(String text) sync* {
    for (final match in _patternTypeQualifieArticle.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final nom = match.group(1)!;
      final mots = RegExp('[^ \t]+').allMatches(nom).toList();
      final tete = _normalise(mots.first.group(0)!);
      if (_civilites.contains(tete) ||
          _nonNomsApresArticle.contains(tete) ||
          _motDeRole(tete) ||
          _tetesQuiNeNommentPas.contains(tete) ||
          _jourOuQualificatif.contains(tete)) {
        continue;
      }
      var fin = match.end;
      for (var i = 1; i < mots.length; i++) {
        final entre = nom.substring(mots[i - 1].end, mots[i].start);
        if (!entre.contains('\t') &&
            !_finitLeNom(mots[i].group(0)!) &&
            _etiquetteADeuxPoints.matchAsPrefix(
                    text, match.end - nom.length + mots[i].start) ==
                null) {
          continue;
        }
        fin = match.end - nom.length + mots[i - 1].end;
        break;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: fin,
        value: text.substring(match.start, fin),
        confidence: 0.7,
      );
    }
  }

  /// Sigles en capitales des deux listes partagées, plus « CCAS », écrits
  /// avec des points (« C.H.U. », « E.H.P.A.D » : le dernier point est
  /// facultatif). Les plus longs d'abord.
  static final List<String> _siglesAPoints = [
    for (final s
        in {..._keywords, ...etablissementTypesDuSoin, 'CCAS'}
            .where((s) => RegExp(r'^[A-Z]{2,}$').hasMatch(s))
            .toList()
          ..sort((a, b) => b.length - a.length))
      '${s.split('').join(r'\.')}\\.?',
  ];

  /// Sigle à points suivi d'un nom, avec ou sans « de » ou article, et
  /// « hosto de X » (P2-937) : les deux laissaient le nom en clair. « hosto »
  /// exige « de » : seul, il est suivi de n'importe quoi.
  static final RegExp _patternSiglesAPoints = RegExp(
    r'(?<![\wÀ-ÿ.])'
    '(?:(?:${_siglesAPoints.join('|')})'
    r'[ \t\u00A0\u202F]+'
    r"(?:(?:de[ \t]+la|de[ \t]+l['’]|des|de|du|d['’]"
    r"|[Ll]es|[Ll]a|[Ll]e|[Ll]['’])[ \t]*(?=[A-ZÀ-ÖØ-ÞŒ]))?"
    r'|[Hh]osto[ \t\u00A0\u202F]+'
    r"(?:de[ \t]+la|de[ \t]+l['’]|des|de|du|d['’])[ \t]*)"
    '($_word(?:[ \\t]+$_segment)*)',
  );

  /// Lectures de [_patternSiglesAPoints] : mêmes filtres que
  /// [_ordinairesArticle]. Le dernier point d'un sigle pouvant finir une
  /// phrase, un article ou un mot d'ouverture (« E.H.P.A.D. Les repas »,
  /// « C.H.U. Retour ») ne nomme rien. Règle qui AJOUTE du masquage. Ne lit
  /// que la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _siglesEcritsAPoints(String text) sync* {
    for (final match in _patternSiglesAPoints.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final mots = match.group(1)!.split(RegExp('[ \\t]+'));
      final tete = _normalise(mots.first);
      if (_civilites.contains(tete) || tete == 'dre') continue;
      if (!mots.any((m) {
        // « L'accueil ferme » : sans l'article collé, plus de majuscule.
        final nu = m.replaceFirst(RegExp("^[LlDd]['’]"), '');
        if (nu.isEmpty || nu[0] == nu[0].toLowerCase()) return false;
        final cle = _normalise(nu);
        return !_articlesDeTete.contains(cle) &&
            !_motsDeCategorie.contains(cle) &&
            !_tetesQuiNeNommentPas.contains(cle) &&
            !_ouverturesApresSigle.contains(cle) &&
            !_motDeRole(cle) &&
            _nommeUnCentre(nu);
      })) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Mots (formes normalisées) qui ouvrent la phrase suivante après le dernier
  /// point d'un sigle. Liste fermée, sans nom de lieu ni de personne.
  static const Set<String> _ouverturesApresSigle = {
    'retour', 'merci', 'prevoir', 'prevu', 'prevue', 'rappel', 'bonjour', //
    'cordialement', 'bien', 'depuis', 'ensuite', 'nous', 'vous', 'il', 'elle',
  };

  /// Nom entre guillemets derrière l'un de ces types (P2-950) : « Ehpad « Les
  /// X » », « CCAS "X" », « unité “La X” ». La paire doit se fermer sur la même
  /// ligne : un guillemet orphelin ne fait rien lire.
  static final RegExp _patternEntreGuillemets = RegExp(
    r'(?<![\wÀ-ÿ])'
    r'(?:[Ee]hpad|EHPAD|CCAS|C\.H\.|C\.H|[Aa]ssociation|[Uu]nité|[Pp]harmacie)'
    r'[ \t\u00A0\u202F]+'
    r'(?:«([^«»"“”\r\n]{1,60})»'
    r'|"([^«»"“”\r\n]{1,60})"'
    r'|“([^«»"“”\r\n]{1,60})”)',
  );

  /// Mots (formes normalisées) d'un document ou d'un texte cité après un type,
  /// qui ne nomment pas un établissement (« Loi 1901 », « Livret d’accueil »).
  /// Liste fermée, sans nom de lieu ni de personne ; elle complète
  /// [_motsDUsageApresSigle] et [_motsDeRoleApresArticle].
  static const Set<String> _motsDeDocument = {
    'loi', 'note', 'projet', 'reglement', 'livret', 'charte', 'protocole', //
    'convention', 'contrat', 'registre', 'fiche', 'annexe', 'guide',
    'interieur', 'annuel', 'rendu', 'accueil', 'benevoles',
  };

  /// Catégories d'unité, d'association ou de pharmacie (formes normalisées) :
  /// « unité « Protégée » », « association « Agréée » ». Liste fermée, sans
  /// nom propre.
  static const Set<String> _categoriesCitees = {
    'alzheimer', 'protegee', 'protege', 'fermee', 'ouverte', 'geriatrie', //
    'psychiatrie', 'temporaire', 'renforcee', 'hospitaliere',
    'mobile', 'agreee', 'conventionnee', 'classique', 'securisee',
  };

  /// Vrai si le contenu entre guillemets peut nommer un établissement : il
  /// commence par une majuscule (ou un article puis une majuscule) et porte au
  /// moins un mot capitalisé qui n'est ni un article, ni une catégorie, ni un
  /// rôle, ni un moment, ni un document. Des guillemets désignent le plus
  /// souvent un nom : dans le doute on masque.
  static bool _nomCite(String contenu) {
    final mots = contenu
        .trim()
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    if (mots.isEmpty) return false;
    final tete = mots.first;
    final suivant = mots.length > 1 ? mots[1] : '';
    // « de garde », « à domicile » : une locution, pas un nom.
    if (tete[0] == tete[0].toLowerCase() &&
        !(const {'le', 'la', 'les'}.contains(tete) &&
            suivant.isNotEmpty &&
            suivant[0] != suivant[0].toLowerCase()) &&
        !RegExp("^l['’][A-ZÀ-ÖØ-ÞŒ]").hasMatch(tete)) {
      return false;
    }
    if (_civilites.contains(_normalise(tete))) return true;
    for (final m in mots) {
      final nu = m.replaceFirst(RegExp("^[LlDd]['’]"), '');
      if (nu.isEmpty || nu[0] == nu[0].toLowerCase()) continue;
      final cle = _normalise(nu);
      if (_ambigusLieuOuPersonne.contains(cle) || _motDeNature(cle)) {
        return true;
      }
      if (_articlesDeTete.contains(cle) ||
          _motsDeCategorie.contains(cle) ||
          _categoriesCitees.contains(cle) ||
          _motsDeDocument.contains(cle) ||
          _motsGeneriquesNormalises.contains(cle) ||
          _jourOuQualificatif.contains(cle) ||
          _qualificatifsDeType.contains(cle) ||
          _qualificatifsGeneriques.contains(cle) ||
          _motsDUsageApresSigle.contains(cle) ||
          _nonNomsApresArticle.contains(cle) ||
          _motDeRole(cle) ||
          !RegExp(r'\p{L}', unicode: true).hasMatch(nu) ||
          (mots.length == 1 &&
              nu == m &&
              !cle.contains('-') &&
              cle.length > 4 &&
              _finAdjectif.hasMatch(cle))) {
        continue;
      }
      return true;
    }
    return false;
  }

  /// Lectures de [_patternEntreGuillemets] : le type et le nom cité, guillemets
  /// compris. Règle qui AJOUTE du masquage (l'appelant réunit). Ne lit que la
  /// forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _entreGuillemets(String text) sync* {
    for (final match in _patternEntreGuillemets.allMatches(text)) {
      if (_commenceDansUneVoie(text, match)) continue;
      final contenu = match.group(1) ?? match.group(2) ?? match.group(3)!;
      if (!_nomCite(contenu)) continue;
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Type sans sigle suivi d'un nom propre capitalisé (P2-482) : « le foyer Les
  /// Tilleuls », « la clinique des Cerisiers », « Maison d'Accueil Spécialisée
  /// Les Hirondelles ». Même forme de nom que [_pattern].
  static final RegExp _patternTypesNommes = RegExp(
    r'(?<![\wÀ-ÿ])'
    '(?:${_typesNommes.join('|')})'
    '[ \\t]+(?:["«“][ \\t]?$_segment(?:[ \\t]+$_segment)*[ \\t]?["»”]'
    '|$_segment(?:[ \\t]+$_segment)*)',
  );

  /// Qualificatifs d'un lieu de vie ou de soin (formes normalisées) qui, seuls
  /// derrière un type sans sigle, ne nomment pas un établissement (« foyer
  /// Fiscal », « résidence Principale », « clinique Vétérinaire »). Liste
  /// fermée, sans nom de lieu ni prénom (P2-482).
  static const Set<String> _qualificatifsDeType = {
    'fiscal', 'fiscale', 'principal', 'principale', 'secondaire',
    'veterinaire', 'familial', 'familiale', 'social', 'sociale', //
  };

  /// Étiquettes de formulaire, civilités et mots d'ouverture de phrase
  /// (formes normalisées) : en tête de ce qui suit « établissement », ils ne
  /// commencent pas un nom (« établissement Adresse 12 rue… », « l'établissement
  /// Depuis lundi »). Liste fermée, sans nom propre (P2-585, reprise 1).
  static const Set<String> _tetesQuiNeNommentPas = {
    'adresse', 'adresses', 'tel', 'telephone', 'mobile', 'fax', 'courriel',
    'mail', 'email', 'nir', 'finess', 'siret', 'siren', 'rpps', 'adeli', //
    'ville', 'commune', 'code', 'cp', 'date', 'nee', 'ne', 'contact', 'nom',
    'prenom', 'responsable', 'directeur', 'directrice', 'adjoint', 'adjointe',
    'numero', 'site', 'lieu', 'pays', 'departement', 'region', 'type',
    'statut', 'reference', 'iban', 'bic', 'naissance', 'age', 'sexe', //
    'mme', 'm', 'mr', 'mlle', 'dr', 'pr', 'madame', 'monsieur', 'docteur',
    'professeur', 'mademoiselle', 'recevant', 'accueillant', //
    'depuis', 'selon', 'il', 'elle', 'ils', 'elles', 'on', 'nous', 'vous',
    'je', 'tu', 'ce', 'cet', 'cette', 'ces', 'mon', 'ma', 'mes', 'son', 'sa',
    'ses', 'notre', 'votre', 'leur', 'leurs', 'dans', 'pour', 'par', 'avec',
    'sans', 'sous', 'sur', 'chez', 'apres', 'avant', 'pendant', 'lors',
    'ensuite', 'puis', 'donc', 'mais', 'car', 'or', 'ni', 'si', 'quand',
    'comme', 'ou', 'et', 'ainsi', 'aussi', 'alors', 'enfin', 'ici', 'voici',
    'afin', 'suite', 'lorsque', 'tout', 'tous', 'toute', 'toutes', 'chaque',
    'plusieurs', 'certains', 'aucun', 'aucune', //
  };

  /// Articles : ouvrent un nom à plusieurs mots (« Les Tilleuls ») mais ne sont
  /// pas un nom seuls (« l'établissement Le directeur… »).
  static const Set<String> _articlesDeTete = {
    'le',
    'la',
    'les',
    'l',
    'un',
    'une',
    'des',
    'du',
    'de',
    'd',
  };

  /// Terminaisons d'adjectifs d'usage (« Scolaire », « Bancaire », « Thermal »,
  /// « Pénitentiaire », « Sanitaire »). Un mot ainsi terminé, dernier du nom,
  /// décrit l'établissement et ne le nomme pas. Coût assumé : un nom propre
  /// en -al ou -aire derrière « établissement » reste en clair (liste dans
  /// LIMITES.md par la tâche de documentation).
  static final RegExp _finAdjectif = RegExp('(?:aires?|al|ales?|iques?|'
      'if|ive|ifs|ives|oires?|ien|ienne|iens|iennes|eux|euse)\$');

  /// Terminaisons de participes et d'adjectifs (« Concerné », « Existant »,
  /// « Précédent », « Actuel »), lues SEULEMENT quand le nom n'a qu'un mot : à
  /// la fin d'un nom à plusieurs mots (« Les Quatre Vents ») elles ne disent
  /// rien. Coût assumé : un nom propre seul en -é, -ant, -ent ou -el reste en
  /// clair derrière « établissement ».
  static final RegExp _finParticipe =
      RegExp('(?:é|ée|és|ées|ant|ants|ent|ents|el|els)\$');

  /// Mots d'usage seuls, sans terminaison parlante (liste fermée).
  static const Set<String> _motsDUsageSeuls = {
    'pilote',
    'voisin',
    'ouvert',
    'ouverte',
    'ferme',
    'fermee',
    'public',
    'prive',
    'privee',
    'mere',
    'pere',
    'frere',
    'soeur',
    'ancien',
    'ancienne',
    'nouveau',
    'nouvelle',
    'principal',
    'principale',
    'concerne',
    'cible',
  };

  /// Vrai si ce qui suit « établissement » peut être un nom d'établissement
  /// (P2-585, reprise 1). Règle SOUSTRACTIVE sur l'ajout du type : elle ne
  /// fait qu'écarter des lectures, jamais en créer. Ne lit que la forme ;
  /// n'imprime jamais la valeur. Rejette : étiquette de formulaire, civilité
  /// ou mot de phrase en tête ; sigle en capitales (2 à 6 lettres) en tête ;
  /// article seul ; dernier mot adjectival ou d'usage. Un nom entre guillemets
  /// est toujours accepté.
  static bool _nomPlausibleApresEtablissement(String suite) {
    final s = suite.trim();
    if (s.isEmpty) return false;
    if ('"«“'.contains(s[0])) return true;
    final mots = s.split(RegExp('[ \\t]+')).where((m) => m.isNotEmpty).toList();
    // « d'Aubrac », « l'Orme » : le connecteur collé s'écarte pour la tête.
    final tete = _normalise(mots.first.split(RegExp("['’]")).last);
    final teteBrute = mots.first.split(RegExp("['’]")).last;
    if (_tetesQuiNeNommentPas.contains(tete)) return false;
    if (RegExp('^[A-ZÀ-ÖØ-Þ]{2,6}\$').hasMatch(teteBrute)) return false;
    if (mots.length == 1 && _articlesDeTete.contains(tete)) return false;
    final fin = _normalise(mots.last.split(RegExp('[-\'’]')).last);
    if (fin.length > 4 && _finAdjectif.hasMatch(fin)) return false;
    if (mots.length == 1 &&
        ((fin.length > 4 && _finParticipe.hasMatch(fin)) ||
            _motsDUsageSeuls.contains(fin))) {
      return false;
    }
    if (_motsDeCategorie.contains(fin) ||
        _jourOuQualificatif.contains(fin) ||
        _qualificatifsDeType.contains(fin) ||
        fin == 'adjoint' ||
        fin == 'adjointe') {
      return false;
    }
    return true;
  }

  /// Lectures de [_patternTypesNommes] qui n'ajoutent rien à [deja] : celles
  /// qui chevauchent une entité déjà lue, qui commencent dans un nom de voie
  /// (l'adresse garde la main) ou dont le « nom » n'est que des mots génériques
  /// ou d'usage (« foyer Fiscal »). Ne lit que la forme, jamais n'imprime la
  /// valeur.
  static Iterable<DetectedEntity> _typesSansSigle(
      String text, List<DetectedEntity> deja) sync* {
    for (final match in _patternTypesNommes.allMatches(text)) {
      if (deja.any((e) => e.start < match.end && match.start < e.end)) {
        continue;
      }
      if (_commenceDansUneVoie(text, match)) continue;
      final nom = match.group(0)!;
      var type = '';
      for (final t in _typesNommes) {
        if (nom.startsWith(t)) {
          type = t;
          break;
        }
      }
      final mots = nom
          .substring(type.length)
          .split(RegExp('[ \\t]+'))
          .where((m) => m.isNotEmpty)
          .map(_normalise);
      // P2-557 : derrière un des types en minuscules, un mot de catégorie
      // seul (« le centre Ville », « l'école Primaire ») ne nomme personne.
      // Réservé à ces types : « foyer Public » garde la lecture de `main`.
      if (_typesEnMinuscules.contains(type) &&
          mots.every((m) =>
              _motsDeCategorie.contains(m) ||
              _motsGeneriquesNormalises.contains(m) ||
              _jourOuQualificatif.contains(m))) {
        continue;
      }
      // P2-585 (reprise 1) : « établissement » est le mot le plus courant de
      // la liste ; sans nom propre derrière, il précède des mots d'usage, des
      // sigles, des étiquettes de formulaire. Filtre propre à ce type.
      if ((type == 'établissement' || type == 'etablissement') &&
          !_nomPlausibleApresEtablissement(nom.substring(type.length))) {
        continue;
      }
      if (mots.every((m) =>
          _motsGeneriquesNormalises.contains(m) ||
          _jourOuQualificatif.contains(m) ||
          _qualificatifsDeType.contains(m))) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: nom,
        confidence: 0.7,
      );
    }
  }

  /// Types écrits EN CAPITALES (« RÉSIDENCE CHEZ NOUS », « FOYER AVEC VOUS »),
  /// P2-537. Sur `main` ils restaient en clair quand le nom ne comptait que des
  /// mots d'usage (« chez », « avec », « nous », « vous », « soi ») : la
  /// recapitalisation de [MinusculesRecapitaliseDetector] laisse ces mots en
  /// minuscules, et le type en capitales n'est pas un mot-clé de la liste
  /// partagée. « Maison de retraite Chez Nous », elle, était masquée : même
  /// nom, autre casse. Liste fermée aux types qui ne sont pas des sigles.
  static const List<String> _typesEnCapitales = [
    'MAISON DE RETRAITE',
    'RÉSIDENCE',
    'RESIDENCE',
    'FOYER',
    'CLINIQUE',
  ];

  /// Mots outils, en capitales, qui ferment un nom d'établissement écrit en
  /// capitales (P2-537). Liste fermée, sans nom propre.
  static const Set<String> _finsDeNomCapitales = {
    'À', 'ET', 'OU', 'POUR', 'PAR', 'DANS', 'DEPUIS', 'AVANT', 'APRÈS', //
    'COMPTER', 'JUSQU', //
  };

  static final RegExp _patternTypesCapitales = RegExp(
    r'(?<![\wÀ-ÿ])'
    '(?:${_typesEnCapitales.join('|')})'
    '[ \\t]+$_segment(?:[ \\t]+$_segment)*',
  );

  /// Lectures de [_patternTypesCapitales] qui n'ajoutent rien à [deja] (elles
  /// chevauchent une entité déjà lue ou commencent dans un nom de voie) ou dont
  /// le « nom » n'est que des mots génériques (« FOYER FISCAL », « RÉSIDENCE
  /// PRINCIPALE »). Règle qui AJOUTE du masquage : ne retire rien. Ne lit que
  /// la forme, jamais n'imprime la valeur.
  static Iterable<DetectedEntity> _typesCapitales(
      String text, List<DetectedEntity> deja) sync* {
    for (final match in _patternTypesCapitales.allMatches(text)) {
      if (deja.any((e) => e.start < match.end && match.start < e.end)) {
        continue;
      }
      if (_commenceDansUneVoie(text, match)) continue;
      var nom = match.group(0)!;
      // En capitales, « À COMPTER DU 12/05 » ressemble à un nom : le nom
      // s'arrête devant un mot outil de la liste fermée [_finsDeNomCapitales]
      // (jamais en première place : « AVEC VOUS » est un nom).
      final debutMots = _typesEnCapitales
          .where(nom.startsWith)
          .fold<int>(0, (a, t) => t.length > a ? t.length : a);
      final coupe = RegExp('[ \\t]+').allMatches(nom).toList();
      for (var i = 1; i < coupe.length; i++) {
        final fin = i + 1 < coupe.length ? coupe[i + 1].start : nom.length;
        final mot = nom.substring(coupe[i].end, fin);
        if (coupe[i].start > debutMots && _finsDeNomCapitales.contains(mot)) {
          nom = nom.substring(0, coupe[i].start);
          break;
        }
      }
      var type = '';
      for (final t in _typesEnCapitales) {
        if (nom.startsWith(t) && t.length > type.length) type = t;
      }
      final mots = nom
          .substring(type.length)
          .split(RegExp('[ \\t]+'))
          .where((m) => m.isNotEmpty)
          .map(_normalise)
          .toList();
      bool generique(String m) =>
          _motsGeneriquesNormalises.contains(m) ||
          _jourOuQualificatif.contains(m) ||
          _qualificatifsDeType.contains(m) ||
          _qualificatifsGeneriques.contains(m);
      // Le premier mot qualifie le type (« FOYER FISCAL », « RÉSIDENCE
      // PRINCIPALE ») ou ouvre une personne (« RÉSIDENCE MME … ») : l'emploi
      // est générique, la suite n'est pas un nom d'établissement.
      if (mots.isEmpty ||
          generique(mots.first) ||
          _civilites.contains(mots.first.replaceAll('.', '')) ||
          mots.every(generique)) {
        continue;
      }
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.start + nom.length,
        value: nom,
        confidence: 0.7,
      );
    }
  }

  /// Vrai si [nom] (mot-clé compris) est un type en toutes lettres suivi
  /// seulement de mots génériques. Ne lit que la forme, jamais n'imprime la
  /// valeur.
  static bool _typeEtMotsGeneriques(String nom) {
    var motCle = '';
    for (final k in _tousLesMotsCles) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    if (motCle.isEmpty) return false;
    // Un sigle (« CH », « EHPAD », « IMPro ») n'est pas un type en toutes
    // lettres : il reste masqué quel que soit le mot qui suit.
    if (motCle == motCle.toUpperCase() || motCle == 'IMPro') return false;
    final mots = nom
        .substring(motCle.length)
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    return mots.isNotEmpty &&
        mots.every((m) => _motsGeneriquesNormalises.contains(_normalise(m)));
  }

  /// Blanc horizontal puis mot qui commence par une majuscule, juste avant la
  /// position (lu à rebours : jamais de copie du texte).
  static final RegExp _motCapitaliseAvant =
      RegExp(r"([A-ZÀ-ÖØ-ÞŒ][\wÀ-ÿ'’\-]*)[ \t\u00A0\u202F]+$");

  /// Mots outils qui ouvrent une phrase ou un syntagme (« Au CMP de Lure »,
  /// « Le CMP Vesoul », « Rendez-vous CMP Vesoul ») : un mot capitalisé de cette
  /// liste n'est pas un prénom ni un nom, la garde de P2-454 ne s'y applique
  /// pas (P2-462). Liste fermée, sans le moindre nom propre.
  static const Set<String> _motsOutils = {
    'au', 'aux', 'le', 'la', 'les', 'un', 'une', 'du', 'des', 'chez', 'vers', //
    'dans', 'sur', 'par', 'pour', 'depuis', 'après', 'avant', 'via', 'en', //
    'à', 'ce', 'cet', 'cette', 'notre', 'votre', 'rendez-vous', //
  };

  /// Vrai si [match] ouvre par l'un des types de P2-454 ET se lit derrière un
  /// mot capitalisé de la même ligne (« Mme Claire Martin CMP », « Léa SAVS
  /// Les Tilleuls »). Sur `main`, `NameDetector` lit alors le sigle comme un
  /// patronyme et masque « Claire Martin CMP » ; une entité d'établissement qui
  /// commencerait au sigle chevaucherait ce nom et, plus longue, le ferait
  /// disparaître (le prénom repasserait en clair). Règle additive : le sigle
  /// n'est pas lu ici, la sortie reste celle de `main`.
  static bool _typeDuSoinDerriereUnMot(String text, RegExpMatch match,
      {required bool lectureAjoutee}) {
    final nom = match.group(0)!;
    var estDuSoin = false;
    for (final k in etablissementTypesDuSoin) {
      if (nom.startsWith(k)) {
        estDuSoin = true;
        break;
      }
    }
    if (!estDuSoin) return false;
    // Un mot-clé déjà connu qui commence ici (« Hôpital » devant « de Jour
    // Vesoul ») garde sa lecture : seuls les nouveaux types sont gardés.
    for (final k in _keywords) {
      if (nom.startsWith(k) &&
          !etablissementTypesDuSoin.any((t) => t.startsWith(k) && t != k)) {
        return false;
      }
    }
    return _motCapitaliseDevant(text, match) != null &&
        (!lectureAjoutee || !_gardeLevee(text, match));
  }

  /// Mot capitalisé qui précède [match] sur la même ligne, ou `null`.
  static String? _motCapitaliseDevant(String text, RegExpMatch match) {
    final debut = match.start;
    final gauche = text.substring(debut - 40 < 0 ? 0 : debut - 40, debut);
    return _motCapitaliseAvant.firstMatch(gauche)?.group(1);
  }

  /// Vrai si la garde de P2-454 est levée parce que le mot capitalisé devant
  /// le sigle est un mot outil (P2-462).
  static bool _gardeLevee(String text, RegExpMatch match) {
    final mot = _motCapitaliseDevant(text, match);
    return mot != null && _motsOutils.contains(mot.toLowerCase());
  }

  /// Type du soin (sigle ou « Hôpital de jour ») qui ouvre [nom], le plus long
  /// d'abord, ou chaîne vide.
  static String _sigleDuSoin(String nom) {
    var sigle = '';
    for (final k in etablissementTypesDuSoin) {
      if (nom.startsWith(k) && k.length > sigle.length) {
        sigle = k;
      }
    }
    return sigle;
  }

  /// Voies : un établissement ne commence jamais DANS un nom de voie
  /// (« 12 rue du CMP⍽Vesoul » : l'adresse garde la main, sonde sur #824).
  static final RegExp _devantVoie = RegExp(
      '(?:rue|avenue|av|boulevard|bd|allée|allee|impasse|place|chemin|route|'
      'quai|cours|square|passage|chaussée|chaussee|ruelle|sentier|esplanade|'
      'voie|faubourg|rond-point|lotissement)\\.?[ \\t]+'
      '(?:(?:du|de la|de l[\'’]|des|de|d[\'’]|aux|au|le|la|les|l[\'’])[ \\t]*)?\$',
      caseSensitive: false);

  static bool _commenceDansUneVoie(String text, RegExpMatch match) {
    final debut = match.start;
    final gauche = text.substring(debut - 40 < 0 ? 0 : debut - 40, debut);
    return _devantVoie.hasMatch(gauche);
  }

  /// Vrai si [nom] ouvre par un mot-clé qui n'est pas un sigle, suivi d'une
  /// espace insécable (« Foyer⍽Les Tilleuls », P2-487). Seule forme ajoutée
  /// par P2-487 : elle ne passe que si elle ne commence pas dans une voie.
  /// Ne lit que la forme, jamais n'imprime la valeur.
  static bool _insecableApresMotCle(String nom) {
    var motCle = '';
    for (final k in [
      ..._keywords,
      ...etablissementKeywordsMinuscules,
      ...etablissementTypesDuSoin
    ]) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    if (motCle.isEmpty || nom.length <= motCle.length) return false;
    if (motCle == motCle.toUpperCase()) return false;
    final c = nom[motCle.length];
    return c == '\u00A0' || c == '\u202F';
  }

  /// Mots qui qualifient un lieu ou une chose sans le nommer (sans accent, en
  /// minuscules) : « Centre Ville », « Foyer Fiscal », « Résidence
  /// Principale », « Clinique Vétérinaire ». Derrière un mot-clé collé par une
  /// espace insécable, ils ne forment pas un nom d'établissement (P2-487,
  /// reprise 1/5, sonde sur #854). Liste fermée, sans nom de lieu ni de
  /// personne : y ajouter un mot revient à parier qu'aucun établissement ne
  /// porte ce seul mot comme nom.
  static const Set<String> _qualificatifsGeneriques = {
    'ville', 'commercial', 'commerciale', 'medical', 'medicale', 'hospitalier',
    'hospitaliere', 'principal', 'principale', 'secondaire', 'logement',
    'fiscal', 'fiscale', 'veterinaire', 'aere', 'aeree', 'professionnel',
    'professionnelle', 'public', 'publique', 'dentaire', 'social', 'sociale',
    'familial', 'familiale', 'municipal', 'municipale', 'regional',
    'regionale', 'national', 'nationale', 'scolaire', 'agricole', 'prive',
    'privee', 'associatif', 'associative', 'sportif', 'sportive', 'culturel',
    'culturelle', 'technique', 'collectif', 'collective', 'individuel',
    'individuelle',
    'medico-social', 'medico-sociale', 'medicalise', 'medicalisee', //
  };

  /// Mots qui, malgré leur place dans une liste d'usage, peuvent nommer un lieu
  /// ou une personne (communes « Mars », « Avril », prénom « Rose ») : ils
  /// gardent la lecture (dans le doute on masque, `LIMITES.md`).
  /// Civilités et titres (sans accent, sans point, en minuscules) : le nom
  /// qui les suit est une personne, jamais la suite du nom d'établissement
  /// (« Foyer⍽Fiscal de Mme Rose Lambert »).
  static const Set<String> _civilites = {
    'm', 'mr', 'mme', 'mlle', 'mmes', 'dr', 'pr', 'me', 'madame', 'monsieur',
    'mademoiselle', 'docteur', 'professeur', 'maitre', //
  };

  static const Set<String> _ambigusLieuOuPersonne = {'mars', 'avril', 'rose'};

  /// Vrai si [mot] (capitalisé) peut être le nom propre d'un établissement :
  /// ni un mot d'usage, un mois, un jour, une étiquette, un sigle
  /// d'administration, un qualificatif générique ou un mot neutre.
  static bool _estNomPropre(String mot) {
    final cle = _normalise(mot);
    if (mot.length == 1) return false;
    if (_ambigusLieuOuPersonne.contains(cle)) return true;
    if (_motsDUsageApresSigle.contains(cle) ||
        _etiquettesDeFormulaire.contains(cle) ||
        _jourOuQualificatif.contains(cle) ||
        _qualificatifsGeneriques.contains(cle) ||
        estMotNeutre(mot.toLowerCase()) ||
        estMotNeutre(cle)) {
      return false;
    }
    if (mot == mot.toUpperCase() &&
        (_siglesDAdministration.contains(mot) ||
            etablissementTypesDuSoin.contains(mot) ||
            RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]{2,4}$').hasMatch(mot))) {
      return false;
    }
    return !_adjectifOuSpecialite.hasMatch(cle);
  }

  /// P2-487, reprise 1/5 : pour « Mot-clé⍽Nom » (insécable après un mot-clé qui
  /// n'est pas un sigle), vrai si le nom contient au moins un mot capitalisé
  /// qui peut être un nom propre d'établissement ([_estNomPropre]). Sans lui,
  /// « Centre⍽Ville », « Foyer⍽Fiscal » ou « Clinique⍽Mercredi » sont des
  /// emplois génériques que `main` laissait en clair : on y revient. Ne lit
  /// que la forme, jamais n'imprime la valeur.
  static bool _nomPropreApresInsecable(String nom) {
    var motCle = '';
    for (final k in [
      ..._keywords,
      ...etablissementKeywordsMinuscules,
      ...etablissementTypesDuSoin
    ]) {
      if (nom.startsWith(k) && k.length > motCle.length) motCle = k;
    }
    final bruts = nom
        .substring(motCle.length)
        .replaceAll(RegExp('["«»“”]'), ' ')
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    // Le nom s'arrête à une civilité : ce qui suit est une personne.
    final fin = bruts.indexWhere(
        (m) => _civilites.contains(_normalise(m.replaceAll('.', ''))));
    final mots = (fin < 0 ? bruts : bruts.sublist(0, fin))
        .where((m) => m[0] != m[0].toLowerCase());
    return mots.any(_estNomPropre);
  }

  /// Vrai si [match] n'est lu que depuis P2-462 : sigle du soin derrière un mot
  /// outil (garde levée) ou sigle suivi d'un nom nu après une espace
  /// insécable. Sur `main` ces deux formes n'étaient pas masquées ; seules
  /// elles passent par [_nonLieuApresSigle] et par la garde des voies.
  static bool _lectureAjoutee(String text, RegExpMatch match) {
    final nom = match.group(0)!;
    final sigle = _sigleDuSoin(nom);
    if (sigle.isEmpty || nom.length <= sigle.length) return false;
    final c = nom[sigle.length];
    if (c == '\u00A0' || c == '\u202F') {
      // Nom entre guillemets : un nom entre guillemets est un nom (sonde #824,
      // la forme nue est seule en cause).
      final suite = nom
          .substring(sigle.length)
          .replaceFirst(RegExp('^[ \\t\u00A0\u202F]+'), '');
      return !(suite.startsWith('"') ||
          suite.startsWith('«') ||
          suite.startsWith('“'));
    }
    return _gardeLevee(text, match);
  }

  /// Jours, mois et qualificatifs communs à [_motsDUsageApresSigle] et à
  /// [_jourOuQualificatif] (formes normalisées). Avant P2-482 ils étaient
  /// recopiés dans les deux listes (#826, #828). « mars » et « avril » n'y sont
  /// pas : ce sont aussi des communes, et chaque liste les traite à sa façon.
  static const Set<String> _joursDeLaSemaine = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  };
  static const Set<String> _moisSansHomonyme = {
    'janvier', 'fevrier', 'juin', 'juillet', 'aout', 'septembre', 'octobre',
    'novembre', 'decembre', //
  };
  static const Set<String> _qualificatifsDeService = {
    'adulte', 'adultes', 'enfant', 'enfants', 'adolescent', 'adolescents',
    'specialise', 'specialisee', 'renforce', 'renforcee', 'polyvalent',
    'polyvalente', 'territorial', 'territoriale', 'departemental',
    'departementale', 'hivernal', 'ambulatoire', //
  };

  /// Étiquettes de formulaire connues (sans accent, en minuscules). Elles ne
  /// servent QU'À reconnaître un mot qui précède un nom propre (« Service
  /// Durand » : le nom reste masqué) ; une étiquette inconnue suivie de sa
  /// donnée est reconnue par la forme ([_donneeSuit]), pas par cette liste.
  static const Set<String> _etiquettesDeFormulaire = {
    'adresse', 'tel', 'telephone', 'fax', 'courriel', 'mail', 'email', 'mel',
    'portable', 'mobile', 'secretariat', 'date', 'ne', 'nee', 'nir', 'rpps',
    'finess', 'adeli', 'ipp', 'service', 'lit', 'chambre', 'contact',
    'standard', 'poste', 'ligne', 'horaires', 'accueil', 'bureau', 'etage',
    'salle', 'fixe', 'permanence', 'numero', 'entree', 'code', 'batiment',
    'aile', 'niveau', 'secteur', 'unite', 'pole', 'antenne', //
  };

  /// Jours, mois, qualificatifs, spécialités, mots d'usage et mots de liaison
  /// (sans accent, en minuscules). Liste fermée, sans nom de lieu : « Nord » et
  /// « Sud » n'y sont pas (dans le doute on masque, `LIMITES.md`). Un mot de
  /// cette liste qui est aussi une commune, un prénom (« Mars », « Avril ») ou
  /// qui n'est pas le dernier mot avant une donnée reste masqué : voir
  /// [_nonLieuApresSigle].
  static final Set<String> _motsDUsageApresSigle = {
    ..._joursDeLaSemaine,
    'lun', 'mer', 'jeu', 'ven', 'sam', 'dim', 'janv', 'fev', 'sept', 'oct',
    'nov', 'dec', 'paques', 'noel', 'prochain', 'prochaine', 'matin', 'soir',
    'midi', 'nuit', 'jour', 'semaine', 'mois', 'apres-midi', 'rose', //
    ..._moisSansHomonyme,
    'mars', 'avril', //
    ..._qualificatifsDeService,
    'ados', 'jeunes', 'jeune', 'enfance', 'rural', 'rurale', 'senior',
    'seniors', 'generaliste', 'universitaire',
    'intersectoriel', 'intersectorielle', 'perinatal', 'perinatale',
    'infanto-juvenile', 'locomoteur', 'alzheimer', 'autisme',
    'nutrition', 'insertion', 'accompagnement', 'equipe', 'bilan', 'courrier',
    'rapport', 'synthese', 'dossier', 'suivi', 'compte', 'objet', 'motif',
    'consultation', 'sortie', 'urgences', 'traitement', 'observation',
    'evolution', 'resultat', 'resultats', 'diagnostic', 'conclusion',
    'antecedents', 'allergies', 'atelier', 'ateliers', 'pneumologie',
    'cardiologie', 'neurologie', 'pediatrie', 'geriatrie', 'psychiatrie',
    'oncologie', 'rhumatologie', 'dermatologie', //
    ..._motsOutils.map(_normalise), 'de', //
  };

  /// Sigles d'administration et de soin, en capitales : jamais un lieu.
  static const Set<String> _siglesDAdministration = {
    'MDPH', 'ARS', 'CAF', 'CPAM', 'RQTH', 'PCH', 'AVC', 'RSA', 'IRM', 'APA',
    'AAH', 'ALD', 'AEEH', 'CDAPH', 'CMU', 'PMI', 'ASE', 'SAU', 'SMUR', 'IDE',
    'AES', 'AMP', 'PJJ', 'ASH', 'PAI', 'PPS', 'PAP', 'RGPD', 'CNIL', 'INSEE',
    'ECG', 'EEG', 'TDM', 'TCC', 'CCAS', 'CIAS', 'CLIC', 'MAIA', 'DAC', //
    'SAMU', 'MSA', 'URSSAF', 'HAS', 'CPTS', 'TSA', 'TDAH', 'RDV', 'GHT', 'DMP',
    'TCA', 'CRA', //
  };

  /// Adjectifs en « -ique » (psychiatrique, thérapeutique, clinique…) et
  /// spécialités en « -logie ». Ni « Dominique », « Véronique », « Frédérique »
  /// ni « Martinique », « Armorique » : ces terminaisons-là ne sont pas lues.
  static final RegExp _adjectifOuSpecialite =
      RegExp(r'(?:tiques?|atriques?|logiques?|peutiques?|logies?)$');

  /// Toutes les communes du référentiel en un seul mot (forme sans accent, en
  /// minuscules) : un mot qui en est une peut être un lieu, la lecture est
  /// gardée (« Rendez-vous SAVS Mars », « Le CMP Ligné »).
  static final Set<String> _communesUnMot = {
    for (final lot in communesParDepartement.values)
      for (final k in lot.split('\n'))
        if (k.isNotEmpty && !k.contains(' ')) k.toLowerCase(),
  };

  /// Mot qui peut désigner un lieu ou une personne : commune du référentiel ou
  /// prénom. Garde la lecture (dans le doute on masque).
  static bool _peutEtreUnLieuOuUnNom(String cle) =>
      _communesUnMot.contains(cle) || frenchFirstNames.contains(cle);

  /// Vrai si [mot] (sans espace) n'est pas un lieu, d'après les listes
  /// fermées, la forme « -ique/-logie » ou, hors ligne en capitales, la forme
  /// d'un sigle (2 à 4 capitales : « DURAND » n'en est pas un). Une donnée d'un caractère (« B », « 2 ») en
  /// est une aussi.
  static bool _estUnNonLieu(String mot, {required bool ligneEnCapitales}) {
    final cle = _normalise(mot);
    if (mot.length == 1) return true;
    if (_motsDUsageApresSigle.contains(cle) ||
        _etiquettesDeFormulaire.contains(cle)) {
      return true;
    }
    if (mot == mot.toUpperCase() &&
        (_siglesDAdministration.contains(mot) ||
            etablissementTypesDuSoin.contains(mot))) {
      return true;
    }
    // Forme d'un sigle : seulement dans une ligne qui n'est pas tout en
    // capitales (un patronyme en capitales n'est pas un sigle).
    if (!ligneEnCapitales &&
        mot == mot.toUpperCase() &&
        RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]{2,4}$').hasMatch(mot)) {
      return true;
    }
    return _adjectifOuSpecialite.hasMatch(cle);
  }

  /// Donnée en forme d'étiquette suivie de sa valeur : juste après [apres]
  /// (blancs et « : » ignorés) vient un courriel, un téléphone, une heure, ou
  /// un petit nombre isolé (« Étage 2 », « Code 1234 »). Un code postal (5
  /// chiffres) ou un numéro de voie suivi d'un mot n'en est pas une.
  static final RegExp _donnee =
      RegExp(r'^[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*(?:'
          r'[\w.+\-]+@'
          // Reprise 3/5 (sonde sur #824, 3e passage) : une donnée de toute
          // forme. Tout chiffre (date, nombre, identifiant, numéro de voie,
          // « 17 h »), un « + » (+33), une parenthèse ou un chevron ouvrant sur
          // une donnée, une adresse web.
          r'|\d'
          r'|\+\d'
          r'|[(<][ \t]*[+\w.\-]*[\d@]'
          r'|(?:https?:|www\.)'
          r')');

  static bool _donneeSuit(String text, int fin) {
    final f = fin + 40 > text.length ? text.length : fin + 40;
    return _donnee.hasMatch(text.substring(fin, f));
  }

  /// Pour une lecture ajoutée par P2-462 ([_lectureAjoutee]) : vrai si ce qui
  /// suit le sigle n'est pas un lieu et la lecture doit être abandonnée.
  /// Critère de forme (reprise 2/5, sonde sur #824) :
  ///  - le DERNIER mot capitalisé, suivi de sa donnée (téléphone, courriel,
  ///    heure, petit nombre) est une étiquette, quel qu'il soit
  ///    (« Horaires 9h-17h », « Bureau 3 », « Mél x@y ») ;
  ///  - un mot qui peut être une commune ou un prénom (« Mars », « Ligné »)
  ///    garde la lecture ;
  ///  - les autres mots doivent être des non-lieux ([_estUnNonLieu]) ; un mot
  ///    inconnu (patronyme, lieu) garde la lecture : « Service Durand » reste
  ///    masqué en entier. Une étiquette suivie d'un nom n'est donc pas relâchée.
  /// Ne lit que la forme, n'imprime rien.
  static bool _nonLieuApresSigle(String text, RegExpMatch match) {
    final nom = match.group(0)!;
    final sigle = _sigleDuSoin(nom);
    final mots = nom
        .substring(sigle.length)
        .split(RegExp('[ \\t\u00A0\u202F]+'))
        .where((m) => m.isNotEmpty && m[0] == m[0].toUpperCase())
        .where((m) => m[0] != m[0].toLowerCase())
        .toList();
    if (mots.isEmpty) return false;
    // Ligne lue dans une fenêtre bornée autour de la lecture (coût linéaire :
    // jamais de retour au début d'un texte d'une seule ligne).
    final lo = match.start > 200 ? match.start - 200 : 0;
    final hi = match.end + 200 < text.length ? match.end + 200 : text.length;
    final fenetre = text.substring(lo, hi);
    final dans = match.start - lo;
    final debutLigne = fenetre.lastIndexOf('\n', dans > 0 ? dans - 1 : 0);
    final finLigne = fenetre.indexOf('\n', match.end - lo);
    final ligne = fenetre.substring(
        debutLigne < 0 || dans == 0 ? 0 : debutLigne + 1,
        finLigne < 0 ? fenetre.length : finLigne);
    final ligneEnCapitales = ligne == ligne.toUpperCase();
    final donnee = _donneeSuit(text, match.end);
    for (var i = 0; i < mots.length; i++) {
      final mot = mots[i];
      final cle = _normalise(mot);
      if (i == mots.length - 1 && donnee && mot.length > 1) {
        // Dernier mot suivi de sa donnée : une étiquette, sauf un mot qui n'a
        // aucune forme d'étiquette (patronyme connu comme prénom).
        // Reprise 3/5 : une commune est un lieu AVANT d'être une étiquette
        // (« Le SAVS Vesoul 03 84… », « CMP Lure 9h » : la commune garde la
        // lecture). Une étiquette de la liste fermée reste une étiquette.
        final etiquette = _etiquettesDeFormulaire.contains(cle);
        if (!etiquette && _communesUnMot.contains(cle)) return false;
        if (!frenchFirstNames.contains(cle) || etiquette) {
          continue;
        }
      }
      if (!ligneEnCapitales && _siglesDAdministration.contains(mot)) continue;
      if (_peutEtreUnLieuOuUnNom(cle) &&
          !(_etiquettesDeFormulaire.contains(cle) &&
              mot == mot.toLowerCase())) {
        return false;
      }
      if (!_estUnNonLieu(mot, ligneEnCapitales: ligneEnCapitales)) return false;
    }
    return true;
  }

  /// Jours, mois et qualificatifs d'un service (formes normalisées par
  /// [_normalise]) : P2-463, sonde sur #813. Derrière un sigle du soin, ils ne
  /// nomment pas un établissement (« au CMP Lundi », « du SAMSAH Renforcé »).
  /// Liste fermée, sans nom de lieu ni point cardinal (« SAVS Nord » reste
  /// masqué : dans le doute on masque, `LIMITES.md`). « mars » et « avril »
  /// en sont absents : ce sont aussi des communes (07, 23, 42 ; 54), et
  /// « CMP Mars (07320) » nomme un lieu de domicile ; la sonde sur #828 a
  /// montré que les lire comme des mois les faisait sortir du masquage.
  /// Coût assumé : « CMP Mars prochain » reste masqué, comme avant P2-463.
  static final Set<String> _jourOuQualificatif = {
    ..._joursDeLaSemaine,
    ..._moisSansHomonyme,
    'mai',
    ..._qualificatifsDeService,
    'mobile', 'geriatrique', 'psychiatrique', 'pediatrique', 'therapeutique', //
  };

  /// Vrai si [nom] est un sigle de [etablissementTypesDuSoin] (en capitales)
  /// suivi SEULEMENT de jours, de mois ou de qualificatifs de
  /// [_jourOuQualificatif] (P2-463). Ne lit que la forme, jamais n'imprime la
  /// valeur. Règle SOUSTRACTIVE sur le seul ajout de P2-454 : avant #813 aucun
  /// de ces sigles n'était masqué, la lecture de `main` d'avant ne change pas.
  static bool _sigleDuSoinEtQualificatif(String nom) {
    var sigle = '';
    for (final k in etablissementTypesDuSoin) {
      if (k == k.toUpperCase() &&
          nom.startsWith(k) &&
          k.length > sigle.length &&
          nom.length > k.length &&
          (nom[k.length] == ' ' || nom[k.length] == '\t')) {
        sigle = k;
      }
    }
    if (sigle.isEmpty) return false;
    final mots = nom
        .substring(sigle.length)
        .split(RegExp(r'[ \t]+'))
        .where((m) => m.isNotEmpty)
        .toList();
    return mots.isNotEmpty &&
        mots.every((m) => _jourOuQualificatif.contains(_normalise(m)));
  }

  /// Un mot capitalisé, la suite d'un nom d'établissement (P2-536).
  static final RegExp _motSuivant = RegExp('^$_word');

  /// « et Doubs » après « Entre Loue » : la conjonction fait partie du nom.
  static final RegExp _etMot = RegExp('^[ \\t]+et[ \\t]+($_word)');

  /// Fin du nom prolongée (P2-536), ou [match].end si rien ne se prolonge.
  /// Deux formes, toutes deux en lecture ajoutée seulement :
  ///  - « Entre X » suivi de « et Y » (« Foyer Entre Loue et Doubs ») : le
  ///    motif s'arrêtait à « et », minuscule ;
  ///  - un mot capitalisé collé par une espace insécable (« Entre Nous⍽Autres »)
  ///    : le blanc entre les segments du nom restait l'espace ordinaire.
  /// Un nom entre guillemets est complet : jamais prolongé. Une civilité, un
  /// jour, un mois, une étiquette ou un qualificatif générique n'est pas la
  /// suite d'un nom (il reste à sa propre règle). Ne lit que la forme.
  static int _finProlongee(String text, RegExpMatch match) =>
      finProlongee(text, match.start, match.end);

  /// Mots d'usage qui, de part ou d'autre de « et » après « entre », font une
  /// durée, un nombre ou un groupe (« entre midi et deux », « entre hommes et
  /// femmes ») et non un nom de lieu (P2-544, mesure de faux positifs). Sert
  /// seulement à la lecture sur texte sans casse : en minuscules, rien ne
  /// distingue « Loue » de « midi » que cette liste.
  static const Set<String> _motsDUsageEntreEt = {
    'midi', 'minuit', 'matin', 'soir', 'noel', 'paques', 'toussaint', //
    'nuit', 'jour', 'jours', 'semaine', 'semaines', 'mois', 'an', 'ans',
    'hommes', 'femmes', 'enfants', 'adultes', 'parents', 'jeunes',
    'adolescents',
    'personnes', 'residents', 'patients', 'filles', 'garcons', 'anciens',
    'un', 'une', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit',
    'neuf', 'dix', 'onze', 'douze', 'quinze', 'vingt', 'trente', 'quarante',
    'cinquante', 'soixante', 'cent', 'mille', 'nouvel', 'premier', 'dernier',
  };

  /// Mots courants qui font une paire d'opposés ou un lieu commun (« entre
  /// ville et campagne », « entre chien et loup », « entre ciel et terre »),
  /// jamais la fin d'un nom d'établissement (reprise de #929 : 58 % de faux
  /// positifs nouveaux sur cette famille). Liste FERMÉE, écrite d'après la
  /// sonde et le sens commun : elle ne généralise pas, voir la mesure « hors
  /// liste » de `etablissement_minuscules_budget_fp_test.dart`.
  static const Set<String> _motsCourantsEntreEt = {
    'ville',
    'campagne',
    'ciel',
    'terre',
    'chien',
    'loup',
    'repas',
    'sieste',
    'mer',
    'montagne',
    'jour',
    'nuit',
    'matin',
    'soir',
    'hier',
    'demain',
    'bien',
    'mal',
    'vie',
    'mort',
    'amour',
    'haine',
    'paix',
    'guerre',
    'ami',
    'amis',
    'voisins',
    'collegues',
    'famille',
    'proches',
    'equipes',
    'internes',
    'externes',
    'personnels',
    'visiteurs',
    'salaries',
    'agents',
    'eleves',
    'etudiants',
    'benevoles',
    'usagers',
    'familles',
    'soignants',
    'cour',
    'jardin',
    'salon',
    'chambre',
    'cuisine',
    'couloir',
    'etage',
    'maison',
    'dehors',
    'dedans',
    'avant',
    'apres',
    'pendant',
    'depuis',
    'lits',
    'places',
    'lundi',
    'dimanche',
    'semaine',
    'week-end',
    'weekend',
  };

  /// Sigles d'administration et du soin que le texte sans casse écrit en
  /// minuscules (« entre caf et mdph ») : jamais un lieu. Les capitales de
  /// [_siglesDAdministration] et de [etablissementTypesDuSoin] y sont jointes.
  static final Set<String> _siglesEntreEt = {
    for (final k in _siglesDAdministration) k.toLowerCase(),
    for (final k in etablissementTypesDuSoin)
      if (k == k.toUpperCase()) k.toLowerCase(),
    'sessad',
    'itep',
    'cmpp',
    'cmp',
    'camsp',
    'ugecam',
    'carsat',
    'cnav',
    'samsah',
    'savs',
    'esat',
    'ime',
    'impro',
    'mecs',
    'fam',
    'mas',
    'foyer',
    'dreets',
    'ddets',
    'ddcs',
    'drees',
    'cnsa',
    'anap',
    'hdj',
    'cattp',
    'cram',
    'cpts',
    'dac',
    'sau',
    'uhcd',
    'ssr',
    'usld',
    'ehpad',
    'sad',
    'ssiad',
    'spasad',
    'cvs',
    'cse',
    'chsct',
    'cdi',
    'cdd',
    'dpo',
    'dsi',
  };

  /// Nombre écrit en lettres, simple ou composé (« seize », « dix-sept »,
  /// « quatre-vingt-douze », « vingt et un »), cardinal ou ordinal
  /// (« premier », « deuxième », « douzième »). Forme sans accent. Structurel :
  /// couvre tout nombre, pas seulement ceux de la sonde.
  static final RegExp _nombreEnLettres = RegExp(
      r'^(?:(?:zero|un|une|deux|trois|quatre|cinq|six|sept|huit|neuf|dix|'
      r'onze|douze|treize|quatorze|quinze|seize|vingts?|trente|quarante|'
      r'cinquante|soixante|cents?|milles?|et)(?:-|$))+$|'
      r'^(?:premiere?|seconde?|(?:[a-z]+-)*[a-z]*iemes?)$');

  /// Vrai si [cle] (sans accent) est un nom de nombre : forme cardinale
  /// ([_nombreEnLettres]) ou ordinal en « -ième ».
  static bool _estUnNombre(String cle) =>
      _nombreEnLettres.hasMatch(cle) && cle != 'et';

  /// Vrai si [cle] a la forme d'un sigle de lieu de soin ou d'administration :
  /// liste fermée, ou mot sans voyelle (« cmp », « cdph », « sdf »).
  static bool _estUnSigle(String cle) =>
      _siglesEntreEt.contains(cle) ||
      (cle.length >= 2 && cle.length <= 6 && !RegExp('[aeiouy]').hasMatch(cle));

  /// Vrai si le mot [m], de part ou d'autre de « et » après « entre » dans un
  /// texte sans casse, n'est pas un bout de nom de lieu : durée, nombre, sigle,
  /// groupe de personnes ou mot courant (P2-544, mesure de faux positifs).
  static bool _motDUsageEntreEt(String m) {
    final cle = _normalise(m);
    return _motsDUsageEntreEt.contains(cle) ||
        _motsCourantsEntreEt.contains(cle) ||
        _motsDUsageApresSigle.contains(cle) ||
        _estUnNombre(cle) ||
        _estUnSigle(cle);
  }

  static bool _bornesCommunes(String x, String y) =>
      _motDUsageEntreEt(x) || _motDUsageEntreEt(y);

  /// Types lus devant « entre X et Y » (P2-569) : « maison de retraite »,
  /// « institut » et « établissement ». Sur `main`, ni la liste de mots-clés
  /// (« Maison de retraite » n'y est qu'avec cette casse et un nom capitalisé),
  /// ni [_typesEnMinuscules] (« institut » n'a que les noms capitalisés) ne
  /// lisent « entre » (minuscule) : sonde de #929, 9 cas sur 9 en minuscules
  /// en clair, « ET DOUBS » en clair en capitales. « établissement » n'est un
  /// type nulle part : seul, il est un mot courant, il n'est lu qu'ici, suivi
  /// de la forme « entre X et Y ». Sans casse, comme en casse normale.
  static final RegExp _patternEntreEt = RegExp(
    r'(?<![\p{L}\p{N}_])'
    r'(?:maison[ \t\u00A0\u202F]+de[ \t\u00A0\u202F]+retraite|institut|'
    r'[ée]tablissement)'
    r'[ \t\u00A0\u202F]+entre[ \t\u00A0\u202F]+'
    r"([\p{L}][\p{L}\p{M}'’\-]*)"
    r'[ \t\u00A0\u202F]+et[ \t\u00A0\u202F]+'
    r"([\p{L}][\p{L}\p{M}'’\-]*)",
    caseSensitive: false,
    unicode: true,
  );

  /// Lectures de [_patternEntreEt] : le type et le nom entier, jusqu'au mot qui
  /// suit « et ». Règle qui AJOUTE du masquage (union finale de
  /// `Ecluse._avecEtablissementsAjoutes` : un caractère déjà masqué garde son
  /// entité). Mêmes gardes que la prolongation de « foyer entre X et Y »
  /// (P2-544, mode prudent) : durée, nombre, sigle, groupe ou mot courant d'un
  /// côté de « et » n'est pas un lieu ; une étiquette de formulaire, une
  /// civilité, un jour ou un mois non plus. Un nom de voie garde la main
  /// (« rue de l'Institut entre… »). Ne lit que la forme, jamais n'imprime la
  /// valeur.
  static Iterable<DetectedEntity> _typesEntreEt(String text) sync* {
    for (final match in _patternEntreEt.allMatches(text)) {
      final x = match.group(1)!;
      final y = match.group(2)!;
      if (_pasUneSuite(x) || _pasUneSuite(y)) continue;
      if (_bornesCommunes(x, y)) continue;
      if (_commenceDansUneVoie(text, match)) continue;
      yield DetectedEntity(
        type: EntityType.etablissement,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      );
    }
  }

  /// Ajoute [nouvelles] à [results] sans laisser de chevauchement : une entité
  /// déjà lue qui touche une nouvelle est absorbée dans l'empan réunion. Ne
  /// retire aucun caractère masqué.
  static void _ajouteEnReunissant(String text, List<DetectedEntity> results,
      Iterable<DetectedEntity> nouvelles) {
    for (final n in nouvelles) {
      var debut = n.start;
      var fin = n.end;
      results.removeWhere((r) {
        if (r.start >= n.end || r.end <= n.start) return false;
        if (r.start < debut) debut = r.start;
        if (r.end > fin) fin = r.end;
        return true;
      });
      results.add(DetectedEntity(
        type: EntityType.etablissement,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: n.confidence,
      ));
    }
  }

  /// Vrai si [mot] n'est pas la suite d'un nom d'établissement : civilité,
  /// mot d'usage après un sigle, étiquette de formulaire, jour, mois ou
  /// qualificatif générique (« entre Loue et Nom », « et Mars »). Ne lit que la
  /// forme.
  static bool _pasUneSuite(String mot) {
    final cle = _normalise(mot);
    return _civilites.contains(cle.replaceAll('.', '')) ||
        _motsDUsageApresSigle.contains(cle) ||
        _etiquettesDeFormulaire.contains(cle) ||
        _jourOuQualificatif.contains(cle) ||
        _qualificatifsGeneriques.contains(cle);
  }

  /// Même prolongation pour un nom déjà lu de [debut] à [fin] dans [text]
  /// (P2-544) : `MinusculesRecapitaliseDetector` la rejoue sur son texte
  /// d'ombre, où « foyer entre loue et doubs » se lit comme en casse normale.
  /// Ne fait qu'allonger la fin : jamais un caractère de moins masqué.
  static int finProlongee(String text, int debut, int fin0,
      {bool prudent = false}) {
    final nom = text.substring(debut, fin0);
    if (RegExp('["»”]\$').hasMatch(nom)) return fin0;
    var fin = fin0;
    var avantDernier = '';
    final mots = nom.split(RegExp('[ \\t\u00A0\u202F]+'));
    if (mots.length >= 2) avantDernier = mots[mots.length - 2];
    for (var tour = 0; tour < 4; tour++) {
      final reste = text.substring(fin);
      final et = avantDernier == 'Entre' ? _etMot.firstMatch(reste) : null;
      if (et != null &&
          !_pasUneSuite(et.group(1)!) &&
          !(prudent && _bornesCommunes(mots.last, et.group(1)!))) {
        fin += et.end;
        avantDernier = 'et';
        continue;
      }
      if (reste.isNotEmpty && (reste[0] == '\u00A0' || reste[0] == '\u202F')) {
        final m = _motSuivant.firstMatch(reste.substring(1));
        if (m == null || _pasUneSuite(m.group(0)!)) break;
        // Texte sans casse : « hier », « demain », un jour ou un mot d'usage
        // collé par l'insécable n'est pas la suite du nom (sonde de #929 :
        // « les cèdres⍽hier soir »).
        if (prudent && _motDUsageEntreEt(m.group(0)!)) break;
        fin += 1 + (m.group(0)!.length);
        avantDernier = '';
        continue;
      }
      break;
    }
    return fin;
  }

  /// « œ » et « Œ » sont hors de l'intervalle À-ÿ des motifs : « Vandœuvre »
  /// était coupé après « Vand » (P2-942). Élargir la classe des motifs
  /// changeait le verdict de leurs filtres et démasquait 137 textes composés
  /// sur 25 000. Le texte est donc RELU avec « é » et « É » à leur place (même
  /// longueur, mêmes positions) et cette lecture est réunie à la première, dans
  /// la seule passe ajoutée : règle qui ne fait qu'ajouter. « æ » et « Æ » sont
  /// déjà dans l'intervalle.
  List<DetectedEntity> _lecturesSansLettresLiees(String text) {
    if (!text.contains('œ') && !text.contains('Œ')) return const [];
    return detect(text.replaceAll('œ', 'é').replaceAll('Œ', 'É'));
  }

  @override
  List<DetectedEntity> detect(String text) {
    final results = <DetectedEntity>[];
    for (final match
        in (lectureAjoutee ? _pattern : _patternMain).allMatches(text)) {
      if (_typeEtMotsGeneriques(match.group(0)!)) continue;
      if (_sigleDuSoinEtQualificatif(match.group(0)!)) continue;
      if (_typeDuSoinDerriereUnMot(text, match,
          lectureAjoutee: lectureAjoutee)) {
        continue;
      }
      // P2-487 : insécable après un mot-clé hors sigle, jamais dans une voie
      // (l'adresse garde la main, comme sur `main`) et seulement devant un nom
      // propre d'établissement (reprise 1/5 : « Centre⍽Ville » reste en clair).
      if (lectureAjoutee &&
          _insecableApresMotCle(match.group(0)!) &&
          (_commenceDansUneVoie(text, match) ||
              !_nomPropreApresInsecable(match.group(0)!))) {
        continue;
      }
      // P2-462, reprise 1/5 : une lecture que `main` ne faisait pas et dont le
      // « lieu » n'en est pas un (étiquette, jour, qualificatif, sigle) n'est
      // pas masquée : l'emploi générique reste en clair.
      if (lectureAjoutee && _lectureAjoutee(text, match)) {
        if (_commenceDansUneVoie(text, match)) continue;
        if (_nonLieuApresSigle(text, match)) continue;
      }
      // P2-536 : un nom que le motif coupe trop tôt (« Entre Loue » + « et
      // Doubs », « Nous⍽Autres ») est prolongé jusqu'au bout. Règle qui
      // AJOUTE du masquage, réservée à la lecture ajoutée : la lecture de
      // `main` (utilisée par les autres détecteurs) ne change pas.
      final fin = lectureAjoutee ? _finProlongee(text, match) : match.end;
      results.add(
        DetectedEntity(
          type: EntityType.etablissement,
          start: match.start,
          end: fin,
          value: fin == match.end
              ? match.group(0)!
              : text.substring(match.start, fin),
          confidence: 0.7,
        ),
      );
    }
    if (lectureAjoutee) {
      results.addAll(_typesSansSigle(text, results));
      results.addAll(_centresHospitaliers(text, results));
      results.addAll(_typesCapitales(text, results));
      _ajouteEnReunissant(text, results, _typesAArticle(text).toList());
      _ajouteEnReunissant(text, results, _typeSuiviDUnSeulNom(text).toList());
      _ajouteEnReunissant(
          text, results, _centresHospitaliersSuite(text).toList());
      _ajouteEnReunissant(text, results, _ordinaires(text).toList());
      _ajouteEnReunissant(text, results, _ordinairesArticle(text).toList());
      _ajouteEnReunissant(
          text, results, _typesQualifiesAArticle(text).toList());
      _ajouteEnReunissant(text, results, _siglesEcritsAPoints(text).toList());
      _ajouteEnReunissant(text, results, _typesEntreEt(text).toList());
      _ajouteEnReunissant(text, results, _entreGuillemets(text).toList());
      _ajouteEnReunissant(
          text, results, _typesQualifiesAComplement(text).toList());
      _ajouteEnReunissant(text, results, _lecturesSansLettresLiees(text));
      results.sort((a, b) => a.start - b.start);
    }
    return arretDevantCivilite(
        text, [for (final e in results) arreteAvantLaSaisie(text, e)]);
  }

  /// Coupe [e] à la fin de sa ligne quand la suivante est une ligne de saisie
  /// ou un rang du même tableau (P2-1118, décision 304). [e] est en positions de
  /// [text] : la vue de détection recolle des lignes, la façade l'applique donc
  /// aussi après être revenue au texte d'origine.
  static DetectedEntity arreteAvantLaSaisie(String text, DetectedEntity e) {
    for (var i = e.value.indexOf('\n');
        i >= 0;
        i = e.value.indexOf('\n', i + 1)) {
      final saut = e.start + i;
      final debutDeLigne = text.lastIndexOf('\n', saut - 1) + 1;
      final ligne = text.substring(debutDeLigne, saut);
      // P2-1311 : « Tél. 03 … » sous un établissement est une étiquette.
      if (_ligneDeContact.matchAsPrefix(text, saut + 1) != null) {
        return _coupe(text, e, saut);
      }
      for (final sep in const [';', '\t', '|']) {
        final finSuivante = text.indexOf('\n', saut + 1);
        final suivante = text.substring(
            saut + 1, finSuivante < 0 ? text.length : finSuivante);
        // Un titre seul sur sa ligne (« EHPAD Les Tilleuls⏎Nom;… ») s'arrête
        // aussi devant une ligne de saisie (décision 304).
        if (!ouvreUneLigneDeSaisie(text, saut + 1, sep) &&
            !sontDeuxRangs(ligne, suivante, sep)) {
          continue;
        }
        return _coupe(text, e, saut);
      }
    }
    return e;
  }

  /// Étiquette « Tél », « Téléphone » ou « Fax » suivie de son numéro. « Tel »,
  /// « Port » et « Mail » n'y sont pas : ce sont des noms des fichiers de
  /// l'Insee, qui ne redeviennent pas lisibles sans décision du mainteneur.
  static final RegExp _ligneDeContact = RegExp(
    r'[ \t\u00A0\u202F]*(?:Tél|Téléphone|TÉL|TÉLÉPHONE|Fax|FAX)'
    r'[ \t\u00A0\u202F]*\.?[ \t\u00A0\u202F]*(?::|\(?(?:\+|0)\d)',
  );

  static DetectedEntity _coupe(String text, DetectedEntity e, int saut) {
    final valeur = text.substring(e.start, saut).trimRight();
    return DetectedEntity(
      type: e.type,
      start: e.start,
      end: e.start + valeur.length,
      value: valeur,
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    );
  }
}
