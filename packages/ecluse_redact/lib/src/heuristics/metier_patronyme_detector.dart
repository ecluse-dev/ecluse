import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'etablissement_keywords.dart';
import 'name_detector.dart';
import 'mots_neutres.dart';
import 'noms_communs_sujet.dart';
import 'verbes_conjugues.dart';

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
    ..._personnesSuivies,
  ];

  /// La personne suivie elle-même : « La patiente Quorvaux dort » restait en
  /// clair (200 noms inventés sur 200, relevé de l'agent E du 25 décembre) ;
  /// seul « Patient » était lu, parce que c'est aussi un prénom.
  static const List<String> _personnesSuivies = [
    'patiente', 'patient', 'résidente', 'résident', 'usagère', 'usager',
    'bénéficiaire', 'hébergée', 'hébergé', 'pensionnaire', //
  ];

  static final RegExp _derrierePersonne = RegExp(
    '^(?:${_personnesSuivies.map(_motif).join('|')})',
  );

  /// États et qualificatifs écrits avec une capitale derrière une personne
  /// suivie (« Résidente Agitée », « Patient Alzheimer »). Un mot porté comme
  /// patronyme par 100 naissances ou plus (fichier de l'Insee) n'y est pas : il
  /// reste masqué. Sans accent ; féminin et pluriel sont formés à la lecture.
  static final Set<
      String> _etatsDePersonne = ('aah absent accepte accompagne accompagnee accueil accueilli actif '
          'adherent admis admission adolescent adolescente adulte age agee '
          'agite agonisant agreable agressif agressive aide alcoolique '
          'algique alimentation alite alitee allergique alzheimer amaigri '
          'ambulance ambulatoire ampute anemique anonyme anorexique anuique '
          'anxieuse anxieux apa apaise apathique aphasique appareille '
          'apyretique aspire aspirine assure asthmatique attache atteint '
          'attele aujourd’hui autiste autonome avc averti aveugle ayant '
          'benevole bhre bipolaire blesse bmr bpco cachectique caf cardiaque '
          'carence celibataire change chomeur chute chuteur cible cirrhotique '
          'clinique collation comateuse comateux communicant compliant '
          'concerne confus confuse connu conscient consentant constipe '
          'consultation contacte contagieux contention contentionne '
          'convalescent convoque cooperant covid cpam creancier curatelise '
          'curatelle cyanose date deambulant deambulateur debiteur decede '
          'decompense decu delirant demande dement demente denutri dependant '
          'deperfuse depressif depressive deprime deprimee desagreable '
          'deshydrate desorganise desoriente diabetique dialyse difficile '
          'direct diurese divorce doliprane domicile douleur douloureuse '
          'douloureux douteux dyspneique effectif ehpad eleve eligible elu '
          'encombre enregistre entrant entre enuretique epileptique escarre '
          'est etage etudiant euphorique evacue evaluation exclu exemple '
          'exigeant exonere externe extrait extube facture fatigue fauteuil '
          'febrile fictif fievreux final fragile fugueur fugueuse fumeur '
          'geriatrique glycemie gouter grabataire gueri habille habitant '
          'habituel habituelle hallucine handicap handicape hebergement '
          'hemiplegique hier hopital hospitalise hta hydratation hydrate '
          'hyperactif hypertendu hypotendu icterique immobilise immunodeprime '
          'impatient inactif inconscient incontinent incurable indirect '
          'infecte informe injection inquiet insatisfait inscrit insomniaque '
          'instable installe instruit insuline insulino-dependant interne '
          'intolerant intoxique intube invalide irm irritable isole isolee '
          'isolement jeun kinesitherapie lit locataire logorrheique lovenox '
          'lundi lunettes lyceen maintenu majeur malade malentendant '
          'malvoyant maniaque matin mdph mecontent mici mobile mobilise '
          'motive mutique nauseeux nom non notre nuit numero obese observant '
          'observation oedematie operant opere opposant oppose oriente '
          'orientee orphelin palliatif pansement paracetamol paralyse '
          'paranoiaque paraplegique parkinson parkinsonien parkinsonienne '
          'partenaire parti participant perfuse perfusion pese petit-dejeuner '
          'pilote plaie plaignant pleure poids polypathologique porteur '
          'porteuse potentiel precedent precedente prenom preoccupe '
          'prescription prevenu principal prioritaire propre prostre protege '
          'prothese psychiatrique psychotique public radiologie ralenti '
          'rapatrie rassure readmis recense recent reclamant reconvoque '
          'recouche recu reevalue refere referent refusant refuse reguliere '
          'rehospitalise rembourse renseigne reoriente repas reperfuse '
          'represente resistant responsable reste reticent retraite retrouve '
          'reunion revu rsa salarie satisfait saturation sature scanner '
          'schizophrene sedate sejour semaine semble sensible service seul '
          'shampoing signale signataire social soir solvable somnolent sonde '
          'sortant sorti sortie souffrant souriant ssr stabilise standard '
          'suicidaire suicidant suivante suivie synthese tachycarde temoin '
          'tendu tension terminal test tetraplegique toilette tombe '
          'toxicomane toxique traceur trachee tracheotomise traite traitement '
          'transfere transfert transfuse transmission tremblant trisomique '
          'triste tutelaire tutelle type unite urines vaccine ventile '
          'verticalise veuf vigile vih violent vip visiteur vomissant votre '
          'vulnerable week-end ')
      .trim()
      .split(' ')
      // « Patient Stable » : lisible depuis P2-150, malgré 127 naissances.
      .followedBy(const ['stable'])
      .expand((m) => [m, '${m}e', '${m}s', '${m}es'])
      .toSet();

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
  /// morceau d'un nom composé. Un mot qui en est un (« Merci », « Barreau »,
  /// « Chirurgien ») reste masqué : mieux vaut masquer à tort. Sans accent.
  static final Set<
      String> motsNonPatronymes = ('absolument accompagner actuellement adapei addictologue administrer '
          'adresse afin agence ainsi alerter algologue allergologue allume alors '
          'ambulatoire anesthesiste angiologue annuler antenne appeler apporter '
          'apprenti apprentie apres apres-midi apropos archiver artistique '
          'ascension assesseur assistant assistante associe attendre aucun aucune '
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
          'email emg emsp en encore endocrinologue ensuite entre envoyer esat '
          'eteint etude evaluer exceptionnellement executif executive exercice '
          'externat fax federation fiscaliste foetal fonction gastro-enterologue '
          'geriatre gerontologue gynecologue had hematologue holter honoraire '
          'horaires hormis hospitaliser identifiant il ils ime immediatement '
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

  /// Mots qui, derrière un article, font un titre et non un nom. Liste étroite :
  /// elle décide seule si la particule reste lisible.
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

  /// Étiquettes qui sont aussi des patronymes : écartées seulement avec leur
  /// accent et la donnée qui les suit.
  static final Map<String, RegExp> _etiquettes = {
    'Tél': RegExp(r'\.?[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*[+(]?\d'),
    'Né': RegExp(r'[ \t\u00A0\u202F]+le[ \t\u00A0\u202F]+\d'),
    'Née': RegExp(r'[ \t\u00A0\u202F]+le[ \t\u00A0\u202F]+\d'),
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

  /// Vrai si [mot] est une commune du référentiel.
  static bool estUneCommune(String mot) {
    var cle = _cle(mot).toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), ' ');
    cle = cle.replaceFirst(RegExp(r'^ST(E?) '), r'SAINT ');
    return _communes.contains(cle) ||
        _communes.contains(cle.replaceFirst(RegExp(r'^(?:LE|LA|LES|L) '), ''));
  }

  static bool _estUnNom(String mot) {
    final cle = _cle(mot);
    if (pasUnNom.contains(cle) || nomsCommunsSujet.contains(cle)) return false;
    if (motsNonPatronymes.contains(cle.replaceAll('’', "'"))) return false;
    if (_motsDEtablissement.contains(mot.toLowerCase())) return false;
    if (estUneCommune(mot)) return false;
    final capitales = mot == mot.toUpperCase();
    return !(capitales && NameDetector.estSigleExclu(mot));
  }

  /// Où finit le nom lu en [m], ou `null` si rien n'est à masquer.
  static int? _finDuNom(String text, RegExpMatch m) {
    final mot = m.group(2)!;
    if (_etiquettes[mot]?.matchAsPrefix(text, m.end) != null) return null;
    final cle = _cle(mot);
    if (_etatsDePersonne.contains(cle) &&
        _derrierePersonne.hasMatch(m.group(0)!)) {
      return null;
    }
    if (_particules.contains(cle)) {
      final suite = _suiteDeParticule.matchAsPrefix(text, m.end);
      if (suite != null) {
        final suivant = _cle(suite.group(1)!);
        final article = _articles.contains(cle);
        if (article && _motsDeTitre.contains(suivant)) return null;
        // Derrière « Da » ou « Van », tout mot à capitale est un nom ; derrière
        // un article, seulement s'il n'est pas un mot écarté.
        if (!article ||
            !(pasUnNom.contains(suivant) ||
                motsNonPatronymes.contains(suivant))) {
          return suite.end;
        }
      }
    }
    return _estUnNom(mot) ? m.end : null;
  }

  /// P2-985 : mots courants qui, derrière un métier, restent masqués comme
  /// avant mais ne sont **jamais appris** : repris, un mot mal lu se
  /// propagerait à tout le texte et à tout le dossier. La liste ne retire aucun
  /// masquage ; un patronyme homonyme (« Malade ») n'est simplement pas repris,
  /// comme avant P2-985. Liste fermée écrite d'après la langue (présence,
  /// états, participes, moments, objets du travail) : elle ne couvre que ce
  /// qu'elle nomme. Sans accent.
  static final Set<String> _motsNonAppris = <String>{
    // Accordés : masculin, féminin et pluriels sont formés plus bas.
    for (final m in ('absent present occupe indisponible disponible injoignable '
            'joignable malade souriant calme agite inquiet anxieux confus '
            'oriente somnolent douloureux autonome dependant stable fragile '
            'fatigue deborde rassurant attentif vacant parti revenu venu '
            'arrive sorti entre passe reste prevenu informe contacte appele '
            'recu vu sollicite interroge forme affecte charge mandate mobilise '
            'choisi designe habituel nouveau ancien seul pret excuse convoque '
            'nomme recrute mute joint retraite enceinte remplace attendu '
            'absente confirme signale note demande refuse indique propose '
            'precise transmis explique accepte evalue verifie prepare '
            'surveille accompagne alerte rappele effectue realise administre '
            'contraint inscrit certain urgent important prevu annule reporte '
            'termine commence repris suivi parfait correct difficile facile '
            'gentil content satisfait enerve triste agressif opposant cooperant')
        .split(' ')) ...[m, '${m}e', '${m}s', '${m}es'],
    ...('ancienne nouvelle habituelle gentille contente anxieuse douloureuse '
            'inquiete confuse attentive agressive parfaite '
            // Adverbes et moments.
            'hier demain aujourdhui ensuite puis alors ainsi cependant '
            'egalement toujours souvent jamais deja bientot parfois vraiment '
            'notamment seulement rapidement immediatement actuellement '
            'aussi encore enfin desormais depuis pendant avant apres ici la '
            'bien mal tres trop peu plus moins tot tard ok ras oui non '
            'bonjour bonsoir merci svp attention urgence '
            // Objets et temps du travail.
            'matin midi soiree nuit journee semaine weekend week-end equipe '
            'service unite secteur etage bureau poste planning releve garde '
            'conge arret reunion synthese bilan projet suivi soin soins '
            'traitement pansement toilette repas chambre dossier ordonnance '
            'consigne transmission entretien visite admission atelier pole '
            'sortant entrant remplacement vacation horaire rappel message '
            'courrier appel reponse compte-rendu rendez-vous '
            // Relevés par la mesure à l'aveugle de la PR.
            'actualise atteste autorise avise bloc cadre cellule chariot '
            'chirurgien chef classeur commande complete constate coordonne '
            'declare delegue dentiste dieteticien distribue encadrant epuise '
            'ergotherapeute estime faxe fixe gastrologue hebdomadaire '
            'infirmier juriste liaison logiciel observe pharmacien pointe '
            'psychologue qualifie rassure redige remplit retard senior '
            'teletravail temporaire brievement vestiaire rtt recuperation '
            'roulement ferie tournee greffe audience cantine tablette badge '
            'agenda')
        .split(' '),
  };

  static bool _apprenable(String mot) {
    final bas = mot.toLowerCase();
    final cle = _cle(mot);
    return !_motsNonAppris.contains(cle.replaceAll(RegExp("['’]"), '')) &&
        !motsNeutres.contains(bas) &&
        !verbesDeConsigne.contains(bas) &&
        !estVerbeConjugue(bas);
  }

  /// P2-985 : les lectures de [text] dont le patronyme peut être repris hors
  /// de derrière le métier (suite du texte, pièces suivantes du dossier).
  /// L'entité couvre le nom lu, particule comprise ; les mots courants de
  /// [_motsNonAppris] et les verbes sont écartés.
  static List<DetectedEntity> lecturesApprenables(String text) => [
        for (final e in const MetierPatronymeDetector().detect(text))
          if (_apprenable(dernierMot(e.value))) e,
      ];

  /// Le patronyme d'un nom lu, sans sa particule (« El Amrani » → « Amrani »).
  static String dernierMot(String nom) =>
      nom.split(RegExp(r"[ \t\u00A0\u202F]+|^[DdLl]['’]")).last;

  /// P2-985 : les formes d'une lecture à rechercher ailleurs : le nom lu et
  /// son dernier mot.
  static Set<String> nomsDe(DetectedEntity lecture) =>
      {lecture.value, dernierMot(lecture.value)};

  /// P2-985 : les mentions de [noms] dans [text], écrits comme lus, en
  /// capitales ou en capitale initiale. Une mention en minuscules n'est pas
  /// cherchée : un mot mal appris masquerait alors un mot courant partout.
  static List<DetectedEntity> mentions(String text, Iterable<String> noms) {
    final formes = <String>{
      for (final nom in noms) ...[nom, nom.toUpperCase(), _enTitre(nom)],
    };
    if (formes.isEmpty) return const [];
    // La plus longue d'abord : « El Amrani » avant « Amrani ».
    final choix = (formes.toList()..sort((a, b) => b.length - a.length))
        .map(RegExp.escape)
        .join('|');
    final motif = RegExp('(?<![\\wÀ-ÿŒœ])(?:$choix)(?![\\wÀ-ÿŒœ])');
    return [
      for (final m in motif.allMatches(text)) _nom(text, m.start, m.end),
    ];
  }

  static final RegExp _separateurDeMots = RegExp(r"[ \t\u00A0\u202F'’-]");

  static String _enTitre(String nom) => nom.splitMapJoin(_separateurDeMots,
      onNonMatch: (m) =>
          m.isEmpty ? m : m[0].toUpperCase() + m.substring(1).toLowerCase());

  /// « œ » et « Œ » sont hors de la classe de lettres de [_mot] : « Lebœuf »
  /// était coupé après « Leb » et « Œuvrard » jamais lu (P2-972). Le texte est
  /// RELU avec « é » et « É » à leur place (mêmes positions), comme pour les
  /// établissements (P2-942), et les deux lectures sont **unies** : élargir la
  /// classe changerait le verdict des filtres et pourrait démasquer.
  @override
  List<DetectedEntity> detect(String text) {
    final lus = _lecture(text, text);
    if (!text.contains('œ') && !text.contains('Œ')) return lus;
    final relus =
        _lecture(text.replaceAll('œ', 'é').replaceAll('Œ', 'É'), text);
    return _union(text, [...lus, ...relus]);
  }

  /// Réunit les empans qui se chevauchent : laissés tels quels, le patronyme
  /// tronqué et le patronyme entier donneraient deux jetons pour un nom.
  static List<DetectedEntity> _union(
      String text, List<DetectedEntity> entites) {
    entites.sort((a, b) => a.start - b.start);
    final unies = <DetectedEntity>[];
    for (final e in entites) {
      if (unies.isEmpty || e.start >= unies.last.end) {
        unies.add(e);
      } else if (e.end > unies.last.end) {
        unies.last = _nom(text, unies.last.start, e.end);
      }
    }
    return unies;
  }

  static DetectedEntity _nom(String text, int debut, int fin) => DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      );

  /// Les noms lus dans [text] ; les valeurs sont prises dans [origine], de même
  /// longueur.
  static List<DetectedEntity> _lecture(String text, String origine) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    final noms = <DetectedEntity>[];
    for (final m in _apresMetier.allMatches(text)) {
      final fin = _finDuNom(text, m);
      if (fin == null) continue;
      noms.add(_nom(origine, m.end - m.group(1)!.length, fin));
    }
    return noms;
  }
}
