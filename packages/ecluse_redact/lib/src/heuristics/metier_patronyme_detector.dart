import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'etablissement_keywords.dart';
import 'name_detector.dart';
import 'noms_communs_sujet.dart';

/// Patronyme à capitale derrière un métier, sans civilité (P2-901) :
/// « L'infirmière Marchetti a fait le pansement. » restait en clair (10 / 10,
/// `agent/specs/P2-891.md` § 4). `NameDetector` demande une civilité, un prénom
/// connu ou un patronyme déjà établi.
///
/// Pourquoi à part, et appelé **après** toutes les autres lectures : il ne doit
/// compléter que ce qui reste en clair, sans jamais évincer une entité plus
/// longue à la résolution des chevauchements.
///
/// Prudence : liste fermée de métiers (soin, social, droit, ressources
/// humaines), et un mot à capitale qui n'est ni un jour, un mois, un
/// qualificatif de poste, un service, un sigle, un mot d'établissement, un nom
/// commun ni une commune du référentiel. Un patronyme identique à l'un d'eux
/// reste en clair, comme avant : les communes en sont le coût principal (seul
/// moyen de rester sous 10 % de masquages à tort, fiche P2-901). Un texte tout
/// en capitales n'est pas lu.
final class MetierPatronymeDetector implements EntityDetector {
  const MetierPatronymeDetector();

  @override
  EntityType get type => EntityType.nom;

  static const _h = r'[ \t\u00A0\u202F]+';

  /// Métiers, forme en minuscules ; l'initiale peut être capitale, ou le mot
  /// entier.
  static const List<String> _metiers = [
    // Soin.
    'infirmier', 'infirmière', 'aide-soignante', 'aide-soignant',
    'auxiliaire de vie', 'médecin', 'psychologue', 'psychiatre',
    'kinésithérapeute', 'kiné', 'ergothérapeute', 'orthophoniste',
    'psychomotricienne', 'psychomotricien', 'diététicienne', 'diététicien',
    'pharmacienne', 'pharmacien', 'sage-femme', 'ambulancière', 'ambulancier',
    'brancardière', 'brancardier', 'cadre de santé', 'IDE', 'IDEC', 'ASH',
    // Social.
    'éducatrice', 'éducateur', 'assistante sociale', 'assistant social',
    'monitrice', 'moniteur', 'animatrice', 'animateur', 'mandataire',
    'tutrice', 'tuteur', 'curatrice', 'curateur',
    // Droit.
    'avocate', 'avocat', 'notaire', 'juge', 'greffière', 'greffier',
    // Ressources humaines et encadrement.
    'DRH', 'recruteuse', 'recruteur', 'secrétaire', 'directrice', 'directeur',
  ];

  /// Précisions de poste admises entre le métier et le nom.
  static const String _precision =
      r'(?:spécialisée|spécialisé|coordinatrice|coordinateur|coordonnatrice|'
      r'coordonnateur|référente|référent|libérale|libéral|technique|social|'
      r'sociale|de nuit|de santé)';

  static const String _majuscule = 'A-ZÀ-ÖØ-Þ';

  static final String _mot = '[$_majuscule]'
      '(?:[a-zà-öø-ÿ]+|[$_majuscule]{2,})'
      "(?:[-'’][$_majuscule]?(?:[a-zà-öø-ÿ]+|[$_majuscule]+))*";

  static String _motif(String metier) {
    final initiale = metier[0];
    return '(?:[$initiale${initiale.toUpperCase()}]'
        '${metier.substring(1).replaceAll(' ', _h)}|${metier.toUpperCase()})';
  }

  static final RegExp _apresMetier = RegExp(
    '(?<![\\wÀ-ÿ-])(?:${_metiers.map(_motif).join('|')})s?'
    '(?:$_h$_precision){0,2}$_h'
    "((?:(?:Le|La|De|Du|Van)$_h|[DL]['’])?($_mot))"
    '(?![\\wÀ-ÿ])',
  );

  /// Mots à capitale qui suivent un métier sans être un nom : temps, poste,
  /// lieu, sigles. Sans accent, en minuscules. Liste fermée écrite d'après la
  /// langue, pas d'après un corpus de mesure.
  /// Lu aussi par `NameDetector` derrière « Nom : » seul (P2-899).
  static const Set<String> pasUnNom = {
    // Temps.
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre', 'lundi', 'mardi',
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', 'matin', 'soir',
    'nuit', 'jour', 'week-end',
    // Qualificatifs de poste.
    'coordinatrice', 'coordinateur', 'coordonnatrice', 'coordonnateur',
    'referente', 'referent', 'traitant', 'traitante', 'generaliste',
    'specialiste', 'specialisee', 'specialise', 'liberale', 'liberal',
    'principale', 'principal', 'adjointe', 'adjoint', 'general', 'generale',
    'diplomee', 'diplome', 'stagiaire', 'interimaire', 'titulaire',
    'remplacante', 'remplacant', 'responsable', 'conseil', 'conseillere',
    'conseiller', 'regionale', 'regional', 'departementale', 'departemental',
    'judiciaire', 'familiale', 'familial', 'social', 'sociale', 'technique',
    'administrative', 'administratif', 'medicale', 'medical', 'soignante',
    'soignant', 'clinicienne', 'clinicien', 'scolaire', 'sportive', 'sportif',
    'prescripteur', 'prescriptrice', 'conventionne', 'hospitalier',
    'hospitaliere', 'consultant', 'consultante', 'expert', 'experte',
    'ressources', 'humaines', 'financiere', 'financier', 'qualite', 'garde',
    'astreinte', 'urgences', 'urgence', 'service', 'pole', 'unite', 'equipe',
    'etablissement', 'association', 'secteur', 'geriatrie', 'psychiatrie',
    // Domaines et documents d'un service.
    'accueil', 'achats', 'finances', 'paie', 'formation', 'planning', 'sante',
    'travail', 'justice', 'famille', 'enfance', 'territoire', 'territorial',
    'territoriale', 'communication', 'logistique', 'comptabilite', 'maison',
    'dossier', 'courrier', 'bilan', 'projet', 'parcours', 'atelier', 'reunion',
    // Sigles.
    'ssr', 'usld', 'uhr', 'uvp', 'pasa', 'cmp', 'cattp', 'hdj', 'ssiad',
    'samsah', 'savs', 'foyer', 'drh', 'rh', 'ide', 'idec', 'ash', 'chu',
    'chs', 'chi', 'usip', 'umd', 'uhsa',
    // Civilités et titres.
    'madame', 'monsieur', 'mademoiselle', 'docteur', 'professeur', 'maitre',
    'mme', 'mlle', 'dr', 'pr',
  };

  static String _cle(String mot) {
    const avec = 'àâäéèêëîïôöùûüÿç';
    const sans = 'aaaeeeeiioouuuyc';
    final cle = StringBuffer();
    for (final c in mot.toLowerCase().split('')) {
      final i = avec.indexOf(c);
      cle.write(i < 0 ? c : sans[i]);
    }
    return cle.toString();
  }

  static final Set<String> _motsDEtablissement = {
    for (final k in etablissementKeywords) k.toLowerCase(),
  };

  /// Clés du référentiel des communes (capitales sans accent, article initial
  /// retiré), grandes communes comprises.
  static final Set<String> _communes = {
    ...communesGrandes,
    for (final lot in communesParDepartement.values) ...lot.split('\n'),
  };

  static bool _estUneCommune(String mot) {
    var cle = _cle(mot).toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), ' ');
    cle = cle.replaceFirst(RegExp(r'^ST(E?) '), r'SAINT ');
    return _communes.contains(cle) ||
        _communes.contains(cle.replaceFirst(RegExp(r'^(?:LE|LA|LES|L) '), ''));
  }

  static bool _estUnNom(String mot) {
    final cle = _cle(mot);
    if (pasUnNom.contains(cle) || nomsCommunsSujet.contains(cle)) return false;
    if (_motsDEtablissement.contains(mot.toLowerCase())) return false;
    if (_estUneCommune(mot)) return false;
    final capitales = mot == mot.toUpperCase();
    return !(capitales && NameDetector.estSigleExclu(mot));
  }

  @override
  List<DetectedEntity> detect(String text) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    return [
      for (final m in _apresMetier.allMatches(text))
        if (_estUnNom(m.group(2)!))
          DetectedEntity(
            type: EntityType.nom,
            start: m.end - m.group(1)!.length,
            end: m.end,
            value: m.group(1)!,
            confidence: 0.6,
          ),
    ];
  }
}
