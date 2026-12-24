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
