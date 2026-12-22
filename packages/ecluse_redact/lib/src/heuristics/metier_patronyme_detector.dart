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
    // P2-920 : une particule de deux capitales n'est pas un [_mot] ; sans
    // elle, « EL AMRANI » restait en clair.
    "((?:(?:Le|La|De|Du|Van|EL|DA|DI|AL|LE|LA|DE|DU)$_h|[DL]['’])?($_mot))"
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

  /// P2-920 : mots d'usage, spécialités, grades, matériel, sigles et champs de
  /// formulaire qui suivent un métier sans être un nom. Liste fermée, écrite
  /// d'après la langue puis filtrée : **aucun de ces mots n'est un patronyme**
  /// du fichier des noms de l'Insee (naissances 1891-2000), ni seul ni comme
  /// morceau d'un nom composé, ni un prénom du fichier (« Ascension »). Un mot qui en est un (« Merci », « Barreau »,
  /// « Chirurgien ») reste masqué : mieux vaut masquer à tort. Sans accent.
  static final Set<
      String> motsNonPatronymes = ('absolument accompagner actuellement adapei addictologue administrer '
          'adresse afin agence ainsi alerter algologue allergologue allume alors '
          'ambulatoire anesthesiste angiologue annuler antenne appeler apporter '
          'apprenti apprentie apres apres-midi apropos archiver artistique '
          'assesseur assistant assistante associe attendre aucun aucune '
          "aujourd'hui aupres aussi automatique aux avant avec benevole bientot "
          'bilingue biologiste bip camsp cardiaque cardiologue carnaval carsat '
          'ccas cdaph celui central cerebral certains certifiee ceux chaque '
          'cheffe classer clic cmpp cognitiviste commercial commerciale completer '
          'comptable confirmee confirmer consulter contacter contractuel '
          'contractuelle controler conventionnement convoquer coordonnees '
          'courriel cpam cpts csapa dac debutant debutante defectueux '
          'defibrillateur delegation demander departiteur deposer dermatologue '
          'diabetologue direction dispensaire distribuer donc ecrire educateur '
          'educatif educatrice egalement ehpad electrocardiographe electronique '
          'email emg emsp encore endocrinologue ensuite entre envoyer '
          'eteint etude evaluer exceptionnellement executif executive exercice '
          'externat fax federation fiscaliste foetal fonction gastro-enterologue '
          'geriatre gerontologue gynecologue hematologue holter honoraire '
          'horaires hormis hospitaliser identifiant ils ime immediatement '
          'imperativement infectiologue informatique informer inscription '
          'instructeur internat interniste itep judiciaire juridique liquidateur '
          'lorsque malgre mandataire matinee matricule mco mdph mesurer minuit '
          'mobile multiparametrique municipal municipale mural neonatal '
          'nephrologue neuf neurologue neuropsychologue notamment notarial '
          'notariale noter numerique numero observations oncologue operationnel '
          'ophtalmologue organiser orienter orthopediste oxymetre par parfois '
          'pedagogique pediatre pedopsychiatre permanence permanent permanente '
          'phlebologue planifier plusieurs pneumologue polyclinique polyvalent '
          'polyvalente portable prendre preparer prevenir prevoir prochainement '
          'proctologue programmer proposer psychiatre puericulteur puericultrice '
          'pui puisque qualifiee quand quelques radiologue rapidement rappeler '
          'readaptateur recevoir recuperer reeducateur reevaluer refaire '
          'reference regulateur regulierement relancer relever remarques remettre '
          'renouveler repondre reporter respiratoire revoir rhumatologue rpps '
          'samsung sanatorium sans-fil saturometre scialytique scientifique scope '
          'secondaire secretariat semestre ses sessad developpement etablissement '
          'patrimoine personnel site seulement siege signaler signature sinon '
          'smur socioculturelle soiree sonore spasad specialite standard '
          'stomatologue superieur superieure suppleant suppleante surveiller '
          'systematiquement tactile telephone telephoner tensionnel toujours '
          'toutes toxicologue transferer transmettre tresorerie trilingue '
          'trimestre ucc uhcd uhr umg uniquement unv urgemment urgentiste '
          'urologue urps usic usp utep uvp vacataire valider verifier video '
          'virologue votre vous week-end')
      .split(' ')
      .toSet();

  /// P2-920 : particules de nom. Seules, elles étaient prises pour le nom et le
  /// patronyme restait en clair (« L'infirmière Des Quorvaux »).
  static const Set<String> _particules = {
    'da', 'di', 'dos', 'del', 'della', 'el', 'al', 'ben', 'bel', 'ait', //
    'abou', 'van', 'von', ..._articles,
  };

  /// Particules qui ouvrent aussi un titre (« Directeur Des Soins »).
  static const Set<String> _articles = {'des', 'de', 'du', 'la', 'le', 'au'};

  /// Mots qui, derrière un article, font un titre et non un nom : le masquage
  /// ne s'étend pas jusqu'à eux. La particule, elle, reste masquée.
  static const Set<String> _motsDeTitre = {
    'soins', 'qualite', 'ressources', 'site', 'pole', 'achats', 'finances', //
    'communication', 'travaux', 'formation', 'services', 'etablissement',
    'personnel', 'strategie', 'affaires', 'developpement', 'recherche',
    'patrimoine', 'tutelles', 'paix', 'barreau', 'direction',
  };

  /// La suite d'une particule : d'éventuelles autres particules, puis le mot.
  static final RegExp _suiteDeParticule = RegExp(
    '$_h(?:(?:der|den|de|la|le|La|Le)$_h|[dlDL][\'’])*($_mot)(?![\\wÀ-ÿ])',
  );

  static final RegExp _dateApresNe =
      RegExp(r'[ \t\u00A0\u202F]+le[ \t\u00A0\u202F]+\d{1,2}'
          r'(?:[/.\-]\d{1,2}[/.\-]|[ \u00A0]+[a-zéû]{3,9}[ \u00A0]+)\d{2,4}');

  /// Étiquettes qui sont aussi des patronymes : écartées seulement avec leur
  /// accent et la donnée qui les suit.
  static final Map<String, RegExp> _etiquettes = {
    'Tél': RegExp(r'\.?[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*'
        r'(?:\+|\(?0)\d(?:[ .\-\u00A0\u202F()]{0,2}\d){8}'),
    'Né': _dateApresNe,
    'Née': _dateApresNe,
    'Prénom': RegExp(r'[ \t\u00A0\u202F]*:'),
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

  /// Où finit le nom lu en [m], ou `null` si rien n'est à masquer.
  static int? _finDuNom(String text, RegExpMatch m) {
    final mot = m.group(2)!;
    final cle = _cle(mot);
    // Avec une particule devant (« D'Ascension », « Van Tél »), rien n'est
    // écarté par les règles de P2-920 : la particule resterait lisible.
    if (m.group(1) == mot) {
      if (_etiquettes[mot]?.matchAsPrefix(text, m.end) != null) return null;
      if (motsNonPatronymes.contains(cle.replaceAll('’', "'"))) return null;
    }
    if (_particules.contains(cle)) {
      final suite = _suiteDeParticule.matchAsPrefix(text, m.end);
      if (suite != null) {
        final suivant = _cle(suite.group(1)!);
        final article = _articles.contains(cle);
        // Derrière « Da » ou « Van », tout mot à capitale est un nom ; derrière
        // un article, seulement s'il n'est pas un mot écarté.
        if (!article ||
            !(pasUnNom.contains(suivant) ||
                _motsDeTitre.contains(suivant) ||
                motsNonPatronymes.contains(suivant))) {
          return suite.end;
        }
      }
    }
    return _estUnNom(mot) ? m.end : null;
  }

  @override
  List<DetectedEntity> detect(String text) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    final noms = <DetectedEntity>[];
    for (final m in _apresMetier.allMatches(text)) {
      final fin = _finDuNom(text, m);
      if (fin == null) continue;
      final debut = m.end - m.group(1)!.length;
      noms.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      ));
    }
    return noms;
  }
}
