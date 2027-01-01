import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';
import 'vocabulaire_courant.dart';

/// Patronyme seul devant un âge ou une chambre (P2-1727) : « Quorvaux, 82 ans,
/// chute cette nuit. » restait en clair 200 fois sur 200
/// (`agent/specs/P2-1717.md`) : ni civilité, ni prénom, ni métier.
///
/// Quatre formes seulement : « X, 82 ans », « X (82 ans) », « X (ch. 12) »,
/// « X 82a ». Le même indice suit aussi des choses (« Besançon, 82 ans de
/// jumelage », « Scanner (ch. 12) ») : le mot n'est lu que s'il n'est ni une
/// commune, ni un sigle, ni un mot d'établissement, de temps ou du vocabulaire
/// courant, et s'il n'a pas de déterminant devant lui. Un patronyme homonyme
/// d'un de ces mots reste en clair, comme avant.
///
/// Confiance 0,5 : un mot pris à tort n'est ni repris ni appris par le dossier.
final class NomDevantAgeDetector implements EntityDetector {
  const NomDevantAgeDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _h = r'[ \t\u00A0\u202F]';

  static const String _mot = '[A-ZÀ-ÖØ-Þ](?:[a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]+)'
      "(?:[-'’][A-ZÀ-ÖØ-Þ]?(?:[a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]+))*";

  /// « 82 ans d'histoire » compte des années d'une chose ; « 12a rue » est une
  /// adresse.
  static const String _suite = '(?=(?:'
      '$_h*,$_h*[0-9]{1,3}$_h*ans(?![\\wÀ-ÿ])(?!$_h+(?:de$_h|d[\'’]))'
      '|$_h*\\($_h*[0-9]{1,3}$_h*ans$_h*\\)'
      '|$_h*\\($_h*[Cc]h\\.?$_h*[0-9]{1,4}[A-Za-z]?$_h*\\)'
      '|$_h+[0-9]{2,3}a(?![\\wÀ-ÿ])(?!,?$_h*(?:bis|rue|avenue|bd|boulevard|'
      'chemin|impasse|place|route|allée)(?![\\wÀ-ÿ]))'
      '))';

  static final RegExp _motif = RegExp(
    "(?<![\\wÀ-ÿ'’.@_/-])"
    "((?:(?:Le|La|De|Du|Van|El|Ben|LE|LA|DE|DU|VAN|EL|BEN)$_h+|[DL]['’])?"
    '($_mot))$_suite',
    unicode: true,
  );

  /// « la Radio (ch. 12) » : un nom commun porte un déterminant, un patronyme
  /// écrit seul n'en a pas.
  static final RegExp _determinantDevant = RegExp(
    r'(?:(?<![\wÀ-ÿ])(?:[Ll][ea]s?|[Uu]ne?|[Dd]es|[Dd]u|[Aa]ux?|[Cc]ette|'
    r'[Cc]es?|[Ss]on|[Ss]a|[Ss]es|[Nn]otre|[Vv]otre|[Ll]eur)[ \t\u00A0\u202F]+|'
    r"(?<![\wÀ-ÿ])[LlDd]['’])$",
  );

  @override
  List<DetectedEntity> detect(String text) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    return [
      for (final m in _motif.allMatches(text))
        if (_estUnNom(m.group(2)!) &&
            !_determinantDevant.hasMatch(
                text.substring(m.start < 12 ? 0 : m.start - 12, m.start)))
          DetectedEntity(
            type: EntityType.nom,
            start: m.start,
            end: m.end,
            value: m.group(1)!,
            confidence: 0.5,
          ),
    ];
  }

  /// Choses et repères qui portent un âge ou une chambre, absents des autres
  /// listes. Forme sans accent. Un patronyme homonyme reste en clair.
  static const Set<String> _choses = {
    // Saisons et fêtes.
    'printemps', 'automne', 'hiver', 'ete', 'noel', 'paques', 'pentecote',
    'toussaint', 'ascension', 'carnaval',
    // Lieux d'un établissement.
    'annexe', 'dortoir', 'studio', 'buanderie', 'garderie', 'mairie', 'aile',
    'infirmerie', 'chaufferie', 'sanitaires', 'vestiaire', 'veranda',
    // Objets d'une chambre.
    'ascenseur', 'sonnette', 'volet', 'plomberie', 'devis',
    // Étiquettes.
    'total', 'taille', 'identifiant', 'matricule',
  };

  static bool _estUnNom(String mot) {
    var cle = mot.toLowerCase();
    const avec = 'àâäéèêëîïôöùûüÿç';
    const sans = 'aaaeeeeiioouuuyc';
    for (var i = 0; i < avec.length; i++) {
      cle = cle.replaceAll(avec[i], sans[i]);
    }
    return !_choses.contains(cle) &&
        !estMotCourant(cle, aussiEs: true) &&
        !vocabulaireCourant.contains(cle) &&
        !MetierPatronymeDetector.estOrdinaireDerriereRole(mot.toLowerCase()) &&
        MetierPatronymeDetector.peutEtreUnNom(mot);
  }
}
