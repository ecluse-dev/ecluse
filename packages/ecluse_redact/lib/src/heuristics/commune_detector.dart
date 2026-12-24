import 'package:ecluse_core/ecluse_core.dart';

import 'communes_par_departement.dart';

/// Commune française (P2-1024), pour le masquage étendu seulement.
///
/// Chercher tout mot à majuscule qui est une commune masquerait « Change »,
/// « Aucun » ou « Grand » (simulation de `agent/specs/P2-1019.md`). Une commune
/// n'est donc lue qu'**après une préposition de lieu ou un code postal** :
/// le rappel est partiel par construction (« Secteur Ornans » reste en clair).
/// Détecteur pur : il ne lit que le texte et la liste embarquée du référentiel.
final class CommuneDetector {
  const CommuneDetector();

  /// Clés du référentiel : capitales sans accent, ponctuation en espace,
  /// « ST » lu « SAINT », article initial retiré.
  static final Set<String> _communes = {
    for (final bloc in communesParDepartement.values)
      for (final cle in bloc.split('\n'))
        if (cle.isNotEmpty) cle,
  };

  static const String _e = r'[ \t\u00A0\u202F]';

  /// Préposition de lieu ou code postal, puis des blancs (ou l'élision).
  static final RegExp _annonce = RegExp(
      '(?:(?<![\\p{L}\\p{N}_])(?:(?:[àÀaA]|[Dd]e|[Vv]ers|[Ss]ur|[Dd]epuis|'
      '[Pp]rès$_e+de|[Cc]ommune$_e+de|[Mm]airie$_e+de|À|DE|VERS|SUR|DEPUIS|'
      'PRÈS$_e+DE|COMMUNE$_e+DE|MAIRIE$_e+DE)$_e+|(?<![\\p{L}])[Dd][\'’])'
      '|(?<![\\p{L}\\p{N}_.,])\\d{5}$_e+)',
      unicode: true);

  /// « a » sans accent n'annonce un lieu qu'en tête d'intitulé : ailleurs
  /// c'est le verbe (« il a Grand faim »).
  static final RegExp _verbeAvoir =
      RegExp(r'^a[ \t\u00A0\u202F]', unicode: true);

  static final RegExp _article =
      RegExp('(?:(?:Le|La|Les|LE|LA|LES)$_e+|L[\'’])', unicode: true);

  /// Un mot de nom de commune : majuscule initiale.
  static final RegExp _mot = RegExp(r'\p{Lu}\p{L}*', unicode: true);

  /// La suite d'un nom composé : trait d'union, apostrophe ou blanc, des mots
  /// de liaison en minuscules, puis un mot à majuscule.
  static final RegExp _suite = RegExp(
      '(?:[\\-\'’]|$_e+)'
      '(?:(?:sur|sous|les|lès|lez|en|de|des|du|la|le|aux|au|et|d|l|à|SUR|SOUS|'
      'LES|LÈS|LEZ|EN|DE|DES|DU|LA|LE|AUX|AU|ET|D|L|À)'
      '(?:[\\-\'’]|$_e+))*'
      '\\p{Lu}\\p{L}*',
      unicode: true);

  /// Communes qui sont aussi des mots courants (P2-1046, sonde de #1593) :
  /// « Passer à Table », « AIDE A LA MARCHE » ne sont pas des lieux. Liste
  /// fermée, faite à la main à partir de l'intersection du référentiel et d'un
  /// vocabulaire de travail ; elle n'est pas complète. Ces communes ne sont
  /// lues que derrière un code postal, « commune de » ou « mairie de ».
  static final Set<String> _motsCourants = ('AIGLE AIGUILLES AIRE ANGLES '
          'ANGOISSE APPELLE ATTAQUES AUCUN AVOINE BAINS BARRE BILLE BLANC BOIS '
          'BONNE BONNES BORNE BOULON BOURG BOUTEILLE BRANCHES BRAS BRUYERE BUIS '
          'CAMPAGNE CASSES CAUSE CELLE CELLES CERISE CHAISE CHAMBRE CHAMPS '
          'CHANGE CHAPEAU CHAPELLE CHARGE CHATEAU CHAUME CHAUX CHEMIN CHENE '
          'CHOISIES COLONNE COMTE CONFORT CONTRE COQUILLE CORPS COTE COULEUVRE '
          'COURANT COURS COURTES CRECHE CROIX CUVE DEGRE DEMIE DON DOUX DOUZE '
          'DRAP ECHELLE ECOLE EPARGNES EPINE ERR FAUCON FAUX FETE FILLE FINS '
          'FONTAINE FORCE FORGE FOSSE FOUGERE FOUR FRAIS GARDE GRAND GRANGE '
          'GRAS GRAVE HOPITAL HOUX ISSUS JARDIN LANCE LANGE LENT LEVES LEVIER '
          'LIES LIGNE LIME LINGE LOGE LOGES LONG LOUE LOURDE LUE LYS MACHINE '
          'MAIRE MANOIR MARCHE MARCHES MARQUES MENE MERE MONNAIE MONT MONTE '
          'MOUCHE MOUSSE MOUTON MOYEN MURE MURET NOUE NOYER OIE ONGLES PAILLE '
          'PARC PARCE PARENT PAS PASSAGE PEINTURES PERE PIERRE PIN PINCE PLACE '
          'PLACES PLAINE PLAN PLANCHE PLEURS POISSON PONT PORT PORTES POSES '
          'PRES PRINCE PUBLIER PUITS PURE QUARTIER RANG RAVES REUNION RICHE ROC '
          'ROCHE ROCHER ROUGE ROUTES RUE SACHE SAINS SALLE SALLES SALON SELLES '
          'SENS SERPENT SEUIL SIGNES SIMPLE SON SOUDE SURE TABLE TACHE TALON '
          'TAMPON TASSE THIS TIERCE TILLEUL TITRE TOMBE TOUCHE TOUCHES TOUR '
          'TOURNE TRAIT UNION VAL VALLEE VANNE VERGER VERS VERT VEUVE VIEUX VIF '
          'VILLE VILLES VOISINES VUE')
      .split(' ')
      .toSet();

  static final RegExp _communeOuMairie =
      RegExp('^(?:commune|mairie)', caseSensitive: false, unicode: true);

  /// Un nombre de cinq chiffres ainsi annoncé est une référence, pas un code
  /// postal. Ne sert que pour les communes de [_motsCourants].
  static final RegExp _reference = RegExp(
      r'(?:n[°º]|\b(?:no|num[eé]ro|r[eé]f(?:[eé]rence)?\.?|facture|commande|'
      r'lot|dossier|total|bon|ticket|code|article|compte|contrat|matricule|'
      r'archive|r[eé]ception|envoi))[ \t\u00A0\u202F]*[:#]?[ \t\u00A0\u202F]*$',
      caseSensitive: false,
      unicode: true);

  /// Ce qui peut suivre « 25300 Charge » dans une adresse : rien d'autre qu'une
  /// ponctuation, une fin de ligne ou « Cedex ».
  static final RegExp _finAdresse = RegExp(
      r'[ \t\u00A0\u202F]*(?:$|[\r\n,.;)\]|/]|cedex\b)',
      caseSensitive: false,
      unicode: true);

  /// Un mot courant est-il ici un lieu ? Derrière « commune de » ou « mairie
  /// de », oui ; derrière cinq chiffres, seulement s'ils font un code postal.
  static bool _motCourantSitue(String text, Match annonce, int fin) {
    final mots = annonce.group(0)!;
    if (_communeOuMairie.hasMatch(mots)) return true;
    if (!_codePostal.hasMatch(mots)) return false;
    final avant = annonce.start > 20 ? annonce.start - 20 : 0;
    return !_reference.hasMatch(text.substring(avant, annonce.start)) &&
        _finAdresse.matchAsPrefix(text, fin) != null;
  }

  /// Mois, jours et fêtes, qui sont aussi des communes (« au mois de Mars »).
  static const Set<String> _calendrier = {
    'JANVIER', 'FEVRIER', 'MARS', 'AVRIL', 'MAI', 'JUIN', 'JUILLET', 'AOUT', //
    'SEPTEMBRE', 'OCTOBRE', 'NOVEMBRE', 'DECEMBRE', 'LUNDI', 'MARDI',
    'MERCREDI', 'JEUDI', 'VENDREDI', 'SAMEDI', 'DIMANCHE', 'NOEL', 'PAQUES',
    'TOUSSAINT',
  };

  static const Map<String, String> _sansAccent = {
    'À': 'A', 'Â': 'A', 'Ä': 'A', 'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E', //
    'Î': 'I', 'Ï': 'I', 'Ô': 'O', 'Ö': 'O', 'Ù': 'U', 'Û': 'U', 'Ü': 'U',
    'Ç': 'C', 'Ÿ': 'Y', 'Ñ': 'N', 'Œ': 'OE', 'Æ': 'AE',
  };

  static final RegExp _nonCle = RegExp(r'[^A-Z0-9]+');

  /// La clé du référentiel pour le texte écrit [ecrit].
  static String _cle(String ecrit) {
    final b = StringBuffer();
    for (final c in ecrit.toUpperCase().split('')) {
      b.write(_sansAccent[c] ?? c);
    }
    final mots = [
      for (final m in b.toString().split(_nonCle))
        if (m.isNotEmpty)
          m == 'ST'
              ? 'SAINT'
              : m == 'STE'
                  ? 'SAINTE'
                  : m,
    ];
    if (mots.length > 1 &&
        const {'LE', 'LA', 'LES', 'L'}.contains(mots.first)) {
      mots.removeAt(0);
    }
    return mots.join(' ');
  }

  /// Au plus ce nombre de mots à majuscule dans un nom : les noms plus longs
  /// restent hors règle, et le coût par position reste borné.
  static const int _motsMax = 6;

  /// En capitales, la majuscule ne dit plus rien : « CRISE D'ANGOISSE »,
  /// « CHANGEMENT DE CHAMBRE », « N'A PAS » sont aussi des communes. Seules les
  /// annonces qui ne désignent guère qu'un lieu restent lues.
  static final RegExp _annonceSure = RegExp(
      '^(?:\\d{5}|(?:À|VERS|PRÈS$_e+DE|COMMUNE$_e+DE|MAIRIE$_e+DE)(?![\\p{L}]))',
      unicode: true);

  static final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);

  /// Aucune minuscule dans la ligne, à 30 caractères de part et d'autre : la
  /// fenêtre bornée garde un coût linéaire sur une très longue ligne.
  static bool _enCapitales(String text, int debut, int fin) {
    var a = debut, b = fin;
    while (a > 0 && debut - a < 30 && text[a - 1] != '\n') {
      a--;
    }
    while (b < text.length && b - fin < 30 && text[b] != '\n') {
      b++;
    }
    return !_minuscule.hasMatch(text.substring(a, b));
  }

  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[];
    var fin = 0;
    for (final annonce in _annonce.allMatches(text)) {
      final debut = annonce.end;
      if (debut < fin || _verbeAvoir.hasMatch(annonce.group(0)!)) continue;
      var i = _article.matchAsPrefix(text, debut)?.end ?? debut;
      final premier = _mot.matchAsPrefix(text, i);
      if (premier == null) continue;
      final bornes = <int>[premier.end];
      i = premier.end;
      while (bornes.length < _motsMax) {
        final m = _suite.matchAsPrefix(text, i);
        if (m == null) break;
        bornes.add(i = m.end);
      }
      // Le plus long nom connu l'emporte : « Saint-Vit » avant « Saint ».
      for (final borne in bornes.reversed) {
        final cle = _cle(text.substring(debut, borne));
        if (_calendrier.contains(cle) || !_communes.contains(cle)) continue;
        if (!_nomEntier(text, borne, annonce.group(0)!, cle)) break;
        if (_motsCourants.contains(cle) &&
            !_motCourantSitue(text, annonce, borne)) {
          break;
        }
        if (!_annonceSure.hasMatch(annonce.group(0)!) &&
            _enCapitales(text, annonce.start, borne)) {
          break;
        }
        sortie.add(DetectedEntity(
          type: EntityType.lieu,
          start: debut,
          end: borne,
          value: text.substring(debut, borne),
          confidence: 0.6,
        ));
        fin = borne;
        break;
      }
    }
    return sortie;
  }

  static final RegExp _colle = RegExp(r'[\p{N}_]|[\-.@]\p{L}', unicode: true);
  static final RegExp _capitaleSuit =
      RegExp('$_e+\\p{Lu}\\p{Ll}', unicode: true);
  static final RegExp _codePostal = RegExp(r'^\d');

  /// Faux quand le mot trouvé n'est que le début d'autre chose : collé à un
  /// trait d'union ou à un chiffre, ou, pour un seul mot sans code postal,
  /// suivi d'un autre mot à majuscule (« à Marie Dupont » : une personne).
  static bool _nomEntier(String text, int fin, String annonce, String cle) {
    if (_colle.matchAsPrefix(text, fin) != null) return false;
    if (_codePostal.hasMatch(annonce) || cle.contains(' ')) return true;
    return _capitaleSuit.matchAsPrefix(text, fin) == null;
  }
}
