import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import 'casse.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'etablissement_keywords.dart';
import 'name_detector.dart';
import 'mots_neutres.dart';
import 'noms_communs_sujet.dart';
import 'prenom_insee_detector.dart';
import 'verbes_conjugues.dart';
import 'mot_courant.dart';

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

  /// P2-1203 : la même personne sous un rôle d'employeur, d'école ou de
  /// commerce (« La salariée Quorvaux » en clair, 200 noms inventés sur 200).
  /// Lus par un motif à part ([_apresRole]) : mêlés aux métiers, « Salarié
  /// Infirmier Quorvaux » consommait « Infirmier » et démasquait le nom.
  static const List<String> _rolesSuivis = [
    'salariée', 'salarié', 'stagiaire', 'élève', 'cliente', 'client', //
  ];

  static final RegExp _derrierePersonne = RegExp(
    '^(?:${[..._personnesSuivies, ..._rolesSuivis].map(_motif).join('|')})',
  );

  static final RegExp _derriereRole =
      RegExp('^(?:${_rolesSuivis.map(_motif).join('|')})');

  /// Qualificatifs d'un salarié, d'un élève ou d'un client écrits avec une
  /// capitale (« Le client Régulier »). Lus derrière ces rôles seulement : ils
  /// ne retirent rien à la lecture des autres mots. Un patronyme homonyme reste
  /// en clair derrière un rôle, comme avant P2-1203. Sans accent ; féminin et
  /// pluriel sont formés à la lecture.
  static final Set<String> _qualitesDeRole = ('abonne acheteur actif '
          'administratif agricole alternant apprenti boursier cadre commercial '
          'confirme conducteur debiteur debutant declarant demandeur '
          'demissionnaire detache expatrie expose fidele greviste important '
          'interim intermittent junior licencie manager mineur modele mystere '
          'occasionnel officier particulier permanent premium privilegie '
          'professionnel prospect redoublant regulier saisonnier satisfait '
          'senior temporaire vendeur volontaire remunere connexion insatisfait absent mecontent '
          // Métiers : « Le stagiaire Infirmier ».
          'ergotherapeute infirmier kinesitherapeute medecin orthophoniste '
          'psychiatre psychologue')
      .split(' ')
      .expand((m) => [m, '${m}e', '${m}s', '${m}es'])
      .followedBy(const [
    'reguliere', 'regulieres', 'particuliere', //
    'particulieres', 'saisonniere', 'saisonnieres', 'boursiere', //
    'boursieres', 'professionnelle', 'professionnelles', //
    'occasionnelle', 'occasionnelles', 'vendeuse', 'vendeuses'
  ]).toSet();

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

  /// P2-1231 : le mot écrit derrière un rôle, dans un texte tout en minuscules
  /// ou tout en capitales, est-il un mot ordinaire ? La casse n'y distingue
  /// plus un nom : seules les listes fermées le font. [mot] est en minuscules.
  static bool estOrdinaireDerriereRole(String mot) {
    final cle = _cle(mot).replaceAll('’', "'");
    bool dans(String c) =>
        _qualitesDeRole.contains(c) ||
        _etatsDePersonne.contains(c) ||
        _suitesDeFonction.contains(c) ||
        _motsNonAppris.contains(c) ||
        _suitesDeRole.contains(c) ||
        pasUnNom.contains(c) ||
        motsNonPatronymes.contains(c) ||
        nomsCommunsSujet.contains(c);
    return dans(cle) ||
        (cle.endsWith('s') && dans(cle.substring(0, cle.length - 1)));
  }

  /// Ce qui suit un rôle sans être un nom, en plus des listes du fichier.
  /// Écrite d'après la langue, sans accent.
  static final Set<String> _suitesDeRole = ('abord adorable agreable aimable '
          'ainsi alors ancien annuel anonyme apres assez attentionne aucun '
          'aussi autre avant avec beaucoup bientot cadre ceci cela celle celui '
          'certain chaque chez chauffeur comme comptable compte concerne contrat '
          'correct cuisinier cependant dans debut dernier deja depuis desole '
          'deux difficile document dont elle eux employe encore enfin ensuite '
          'envers etant exigeant expert facture fache fachee faute fidele '
          'gentil grossier habitue heureux ici impatient inconnu ingrat '
          'jamais joyeux lambda lui magasinier maintenant malgre malheureux '
          'manutentionnaire meme merci mien moins moi mystere neanmoins notre '
          'ouvrier parfois partiel patient penible poli pourtant premier presque '
          'prochain quand quelque rare ravi ravie recent riche sauf selon '
          'serveur seul si sien sinon soi souvent suivant sympathique tantot '
          'technicien tellement temps tenu tiers toi toujours tout tres triste '
          'trop type unique vendeur vis-a-vis vite voici voila votre '
          'bis badge dossier numero planning preavis salaire senior vip pro '
          'premium gold junior reference '
          // « Le client idéal » : témoin d'un test existant, et ses voisins.
          'ideal loyal general final normal special habituel principal')
      .split(' ')
      .toSet();

  /// P2-1204 : « La petite Quorvaux », « La jeune X », « Le couple X »
  /// restaient en clair (199 noms inventés sur 200). « petit » et « jeune »
  /// ne sont lus que derrière un déterminant.
  static final RegExp _apresAgeOuCouple = RegExp(
    '(?<![\\wÀ-ÿ-])'
    '(?:(?:[Ll][ae]s?|[Dd]es|[Uu]ne?|[Cc]ette|[Cc]es?)$_h'
    '(?:(?:[Pp]etit|[Jj]eune)e?s?|(?:PETIT|JEUNE)E?S?)'
    '|[Cc]ouples?|COUPLE)'
    '$_h((?:(?:Le|La|De|Du|Van|EL|DA|DI|AL|LE|LA|DE|DU)$_h|[DL][\'’])?'
    '($_mot))(?![\\wÀ-ÿ])',
  );

  /// Mots à capitale qui suivent « la petite », « le jeune » ou « le couple »
  /// sans être un nom, en plus des listes du fichier. Sans accent ; les formes
  /// en « e » et « s » sont lues aussi.
  static final Set<String> _apresAgeSansNom = ('adolescent adorable ami '
          'apprenti bavard bebe blesse calme celibataire cher cherie collation '
          'copain copine coquet crise cuillere cuilleree difference difficulte '
          'discret divorce douche faim fete fille forme fringale garcon gene '
          'generation gentil gorgee gourmand habitude heureux interne '
          'jeune marie mine nature nouveaute pacse parent pensionne phrase '
          'plaie poli promenade quantite recrue retraite rougeur sage senior '
          'soif souriant surprise timide toux fievre triste veuf veuve '
          // Mots composés et locutions courantes.
          'nom puce bout brin peu mot creux dejeuner gouter '
          // Ajoutés après les témoins, qui les masquaient.
          'autre fois seconde attention astuce balade cousine niece coquette '
          // « Vie en couple Oui », « En couple Depuis 2019 » (sonde de #1819).
          'oui non depuis chaperon')
      .split(' ')
      .toSet();

  static bool _qualiteDAge(String mot) {
    final cle = _cle(mot);
    final formes = [
      cle,
      for (final fin in const ['s', 'e', 'es'])
        if (cle.endsWith(fin)) cle.substring(0, cle.length - fin.length),
    ];
    return RegExp(r'(?:euses?|ibles?|ables?|iques?|ives?|ées?)$')
            .hasMatch(mot.toLowerCase()) ||
        estMotCourant(cle, aussiEs: true) ||
        formes.any((f) =>
            _apresAgeSansNom.contains(f) ||
            _suitesDeFonction.contains(f) ||
            _qualitesDeRole.contains(f) ||
            _etatsDePersonne.contains(f));
  }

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

  static final RegExp _apresMetier = _motifApres(_metiers);

  /// Un rôle suivi d'un autre rôle, ou d'un métier devant une capitale, n'est
  /// pas lu (« Stagiaire Infirmier X ») : le second mot porte le nom.
  static final RegExp _apresRole = _motifApres(
    _rolesSuivis,
    sauf: '(?!(?:${_rolesSuivis.map(_motif).join('|')})s?$_h)'
        '(?!(?:${_metiers.map(_motif).join('|')})s?$_h[$_majuscule])',
  );

  static RegExp _motifApres(List<String> mots, {String sauf = ''}) => RegExp(
        '(?<![\\wÀ-ÿ-])(?:${mots.map(_motif).join('|')})s?'
        '(?:$_h$_precision){0,2}$_h$sauf'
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

  static bool _estUneCommune(String mot) {
    var cle = _cle(mot).toUpperCase().replaceAll(RegExp('[^A-Z0-9]+'), ' ');
    cle = cle.replaceFirst(RegExp(r'^ST(E?) '), r'SAINT ');
    return _communes.contains(cle) ||
        _communes.contains(cle.replaceFirst(RegExp(r'^(?:LE|LA|LES|L) '), ''));
  }

  /// P2-1265 : les mêmes exclusions (temps, poste, sigles, commune, mot
  /// d'établissement) servent à `NomDerriereQueDetector`.
  static bool peutEtreUnNom(String mot) => _estUnNom(mot);

  static bool _estUnNom(String mot) {
    final cle = _cle(mot);
    if (pasUnNom.contains(cle) || nomsCommunsSujet.contains(cle)) return false;
    if (motsNonPatronymes.contains(cle.replaceAll('’', "'"))) return false;
    if (_motsDEtablissement.contains(mot.toLowerCase())) return false;
    if (_estUneCommune(mot)) return false;
    final capitales = mot == mot.toUpperCase();
    return !(capitales && NameDetector.estSigleExclu(mot));
  }

  /// P2-1867 : « Kiné : Zelgof », « Mandataire : Zelgof » sortaient en clair.
  /// Les métiers ci-dessus, plus les abréviations et « référent », qui ne sont
  /// lus que devant les deux-points : sans eux, « AS » est le verbe avoir.
  ///
  /// Ni « référent » ni « tuteur » : un nom seul derrière eux, hors d'un
  /// formulaire, est signalé ou laissé (DECISIONS.md, P2-1403 ; P2-1119).
  static final List<String> _fonctionsEtiquettes = [
    ..._metiers.where((m) =>
        !_personnesSuivies.contains(m) && m != 'tuteur' && m != 'tutrice'),
    'AS', 'AES', 'AMP', 'ergo', 'psy', //
  ];

  /// La fonction, les deux-points, puis un mot à capitale **seul dans son
  /// champ** : fin de ligne ou ponctuation derrière lui. « Kiné : Marche avec
  /// canne » est une consigne, pas un nom.
  static final RegExp _apresEtiquette = RegExp(
    '(?<![\\wÀ-ÿŒœ-])(?:${_fonctionsEtiquettes.map(_motif).join('|')})'
    '(?:$_h(?:$_precision|de jour|de garde|traitante?|judiciaire)){0,2}'
    '(?:$_h)?:(?:$_h)?'
    '((?:(?:Le|La|De|Du|Van|El|Al|Ben|Da|Di|EL|DA|DI|AL|BEN|LE|LA|DE|DU)$_h'
    "|[DL]['’])?($_mot))"
    '(?=(?:$_h)?(?:\\.(?![\\wÀ-ÿ])|[,;/|()\\[\\]\r\n–—]|-$_h|\$))',
  );

  /// Terminaisons d'actes et d'états. Plus étroites que
  /// [_terminaisonOrdinaire] : « Lemaire », « Vasseur », « Chérif » sont des
  /// noms courants.
  static final RegExp _terminaisonDeChamp = RegExp(
    r'(?:ées?|tions?|sions?|ement|iques?|ibles?|ables?|ités?|ives?|'
    r'logie|thérapie|pathie|graphie)$',
  );

  /// Réponses courantes d'un champ resté sans personne. Sans accent.
  static const Set<String> _reponsesDeChamp = {
    'inconnu', 'inconnue', 'neant', 'idem', 'pareil', 'lui', 'elle', 'juge', //
    'mairie',
  };

  static List<DetectedEntity> _apresDeuxPoints(String text) {
    if (!text.contains(':') || casseDuTexte(text) == CasseTexte.capitales) {
      return const [];
    }
    return [
      for (final m in _apresEtiquette.allMatches(text))
        if (_nomDeChamp(m.group(2)!))
          _nom(text, m.end - m.group(1)!.length, m.end),
    ];
  }

  /// P2-1898 (`agent/specs/P2-1869.md`, R2 puis R1) : la transmission
  /// télégraphique, « Zelgof : RAS », « 12 - Zelgof - nuit calme ». Le nom
  /// ouvre sa ligne (numéro de chambre admis devant) et un état d'une liste
  /// fermée le suit. L'état est exigé aussi derrière le numéro : « 2 - Bilan »
  /// d'une liste numérotée n'est pas une personne.
  static final RegExp _transmissionTelegraphique = RegExp(
    '^((?:$_h)?(?:[-–•*|](?:$_h)?)?'
    '(?:(?:[Cc]h(?:\\.|ambre)?(?:$_h)?)?\\d{1,4}'
    '(?:(?:$_h)?[-–|](?:$_h)?|[ \\t]+))?)'
    '($_mot)'
    '(?:(?:(?:$_h)?[:>=|]|$_h[-–]|\t)(?:[ \\t\u00A0\u202F]+)?|$_h(?=[Rr][Aa][Ss]))'
    '(?:[Rr][Aa][Ss]|R\\.A\\.S|[Nn]uit (?:calme|agitée|difficile|correcte|'
    'paisible|perturbée)|[Aa] (?:refusé|bien dormi|mal dormi))'
    r'(?![\wÀ-ÿ])',
    multiLine: true,
  );

  /// Têtes de ligne d'une transmission qui ne sont pas des personnes, en plus
  /// des filtres de [_nomDeChamp] : les besoins fondamentaux (V. Henderson),
  /// des cibles de soin, des lieux et services, des rubriques de dossier. Sans accent. Liste fermée,
  /// complétée après une première mesure des pièges (voir la PR) : un mot qui
  /// n'y est pas reste masqué à tort.
  static final Set<String> _ciblesDeTransmission = ('respiration hydratation '
          'alimentation elimination mobilite sommeil repos habillage '
          'temperature fievre hygiene peau securite communication spiritualite '
          'occupation loisirs moral humeur appetit douleur transit diurese '
          'gavage nursing confort agitation angoisse anxiete memoire poids '
          'ergo kine psycho taxi ambulance garage veranda buanderie cave '
          'hall terrasse parking office vestiaire '
          // Rubriques d'un dossier ou d'un formulaire.
          'fratrie famille enfants conjoint parents entourage aidant aidants '
          'social religion autonomie continence audition vue tabac alcool '
          'taille histoire divers medical paramedical cardio pulmonaire coeur '
          'poumons digestif abdomen urinaire uro neuro conscience cutane '
          'rhumato mollets imagerie examen')
      .split(' ')
      .toSet();

  /// Objets, matériel, soins, signes, lieux, activités, moments, services,
  /// effets, aliments et étiquettes de formulaire (sonde de #2590) : un tiers
  /// des objets techniques partait masqué. Sans accent, au singulier. Liste
  /// fermée : un mot absent reste masqué.
  static final Set<String> _motsDeTransmission = ( // Objets.
          'sonnette telephone portable ascenseur chaudiere radiateur '
              'chauffage television tele climatiseur clim interphone '
              'visiophone alarme imprimante ordinateur tablette ampoule lampe '
              'neon interrupteur prise robinet ventilateur detecteur badge '
              'serrure cle volet store rideau porte fenetre vitre portail '
              'portillon barriere frigo refrigerateur congelateur four '
              'microonde bouilloire cafetiere fontaine chariot armoire '
              'placard chevet adaptable lit matelas fauteuil chaise table '
              'coussin oreiller drap couverture poubelle sanibroyeur wc '
              'douche baignoire lavabo evier radio poste telecommande '
              'chargeur batterie pile wifi reseau logiciel fax photocopieur '
              'scanner horloge reveil calendrier miroir tapis '
              // Materiel.
              'perfusion perfuseur sonde seringue pousse aiguille pansement '
              'compresse bande catheter stomie poche tracheo tracheotomie '
              'canule tensiometre thermometre saturometre oxymetre glucometre '
              'lecteur aerosol nebuliseur oxygene concentrateur levemalade '
              'verticalisateur deambulateur rollator canne bequille '
              'contention ceinture protection change couche pilulier urinal '
              'bassin crachoir masque gant blouse attelle orthese prothese '
              'corset semelle '
              // Soins.
              'toilette rasage shampooing nursing effleurage massage '
              'prelevement injection aspiration habillage installation '
              'transfert surveillance pesee mobilisation kinesitherapie kine '
              'ergotherapie orthophonie pedicurie manucure pedicure podologie '
              'podologue coiffure soin soins distribution traitement '
              'medicament somnifere insuline vaccin vaccination bilan '
              'biologie irm echographie consultation rdv rendezvous glycemie '
              'tension temperature pouls saturation poids taille imc diurese '
              'transit selle urine gavage nutrition hydratation tabac alcool '
              'sevrage '
              // Signes.
              'douleur fievre toux dyspnee nausee vomissement diarrhee '
              'constipation rougeur oedeme escarre plaie brulure agitation '
              'angoisse anxiete insomnie somnolence deambulation confusion '
              'chute fugue cri pleur opposition refus prurit hematome '
              'encombrement deglutition fausse nycthemere sueur vertige '
              'malaise hallucination delire tremblement raideur appetit moral '
              'humeur comportement sommeil peau bouche dent '
              // Lieux.
              'chambre couloir salon refectoire office infirmerie lingerie '
              'buanderie blanchisserie terrasse jardin parc hall accueil '
              'escalier sanitaire patio veranda vestiaire reserve pharmacie '
              'cuisine salle bureau cour cave grenier parking garage entree '
              'sortie etage aile pavillon secteur unite chapelle bibliotheque '
              'local '
              // Activites.
              'loto gym gymnastique chant chorale lecture peinture dessin '
              'jardinage patisserie musique danse petanque quille belote '
              'carte jeu memoire promenade bricolage tricot couture cinema '
              'mediation relaxation atelier animation fete anniversaire '
              'kermesse messe culte revue journal marche balade piscine '
              // Journee.
              'matin midi soir nuit jour journee apresmidi releve '
              'transmission tournee reunion staff synthese planning pause '
              'lever coucher sieste gouter visite admission depart consigne '
              'retour absence permission weekend point divers usage rappel '
              'urgence suivi noel paques toussaint carnaval '
              // Services.
              'hopital clinique geriatrie psychiatrie pedopsychiatrie '
              'laboratoire labo radiologie cardiologie neurologie oncologie '
              'rhumatologie dermatologie ophtalmologie dentiste ambulance '
              'taxi medecin infirmiere soignante psychologue psychiatre '
              'ergotherapeute orthophoniste dieteticienne animatrice '
              'animateur cadre coiffeur coiffeuse direction secretariat '
              'administration entretien maintenance hotellerie restauration '
              'mairie banque tutelle assurance mutuelle '
              // Effets.
              'lunettes dentier appareil montre alliance bague collier bijou '
              'portefeuille portemonnaie sac valise gilet chausson chaussure '
              'pantalon robe jupe pyjama chemise pull veste manteau linge '
              'vetement bas chaussette doudou photo courrier colis argent '
              'papier carnet livre briquet cigarette '
              // Alimentation.
              'repas dejeuner diner petitdejeuner collation soupe potage '
              'puree compote yaourt fromage pain biscotte cafe the tisane jus '
              'eau vin viande poisson legume dessert plat fruit lait creme '
              'complement regime texture mixe hache menu boisson cantine '
              // Etiquettes.
              'nom prenom commune adresse ville age sexe service allergie '
              'observation diagnostic referent date cible action resultat '
              'patient resident motif antecedent objectif evaluation '
              'prescription intervenant heure lieu contact ')
      .split(' ')
      .toSet();

  static bool _motDeTransmission(String mot) {
    final cle = _cle(mot);
    return [
      cle,
      if (cle.endsWith('s') || cle.endsWith('x'))
        cle.substring(0, cle.length - 1),
    ].any((c) =>
        _motsDeTransmission.contains(c) || _ciblesDeTransmission.contains(c));
  }

  static List<DetectedEntity> _enTransmission(String text) {
    if (casseDuTexte(text) == CasseTexte.capitales) return const [];
    return [
      for (final m in _transmissionTelegraphique.allMatches(text))
        if (_nomDeChamp(m.group(2)!) && !_motDeTransmission(m.group(2)!))
          _nom(text, m.start + m.group(1)!.length,
              m.start + m.group(1)!.length + m.group(2)!.length),
    ];
  }

  static bool _nomDeChamp(String mot) {
    if (!_estUnNom(mot) || _reponsesDeChamp.contains(_cle(mot))) return false;
    final bas = mot.toLowerCase();
    final cle = _cle(mot).replaceAll('’', "'");
    final singulier =
        cle.endsWith('s') ? cle.substring(0, cle.length - 1) : cle;
    return !_terminaisonDeChamp.hasMatch(bas) &&
        !estMotCourant(cle, aussiEs: true) &&
        !_suitesDeFonction.contains(cle) &&
        !_suitesDeFonction.contains(singulier) &&
        !_etatsDePersonne.contains(cle) &&
        !_motsNonAppris.contains(cle.replaceAll("'", '')) &&
        !motsNeutres.contains(bas) &&
        !verbesDeConsigne.contains(bas);
  }

  /// P2-1153 : « IDE BENALI », « ide benali », « AS Brelard » : la forme la plus
  /// courante d'une transmission, que [_apresMetier] ne lit pas (capitales,
  /// minuscules, « AS » et « psy » hors liste). Seuls les métiers abrégés, plus
  /// « kiné » et « psy ». La civilité de soin « l'AS » est admise.
  static final RegExp _apresAbreviationDeMetier = RegExp(
    '(?<![\\wÀ-ÿŒœ-])(IDEC|IDE|ASH|AMP|AES|AS|[Kk]in[ée]|KIN[ÉE]|[Pp]sy|PSY|'
    'idec|ide|ash|amp|aes|as)$_h',
  );

  /// Particules d'un nom, écrites comme le nom. « de », « du », « des » ne sont
  /// pas lues : « IDE de nuit » est de loin le cas courant.
  static final RegExp _particuleSoignant = RegExp(
    '(?:(?:da|di|dos|del|el|al|ben|van|von|le|la|DA|DI|DOS|DEL|EL|AL|BEN|VAN|'
    "VON|LE|LA|Da|Di|El|Ben|Van|Le|La)$_h|[dlDL]['’])",
  );

  /// Un mot d'une seule casse : minuscules, capitales, ou capitale initiale.
  static final RegExp _motSoignant = RegExp(
    '((?:[a-zà-öø-ÿœ]{3,}|[A-ZÀ-ÖØ-ÞŒ]{3,}|[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿœ]{2,})'
    "(?:[-'’](?:[a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]+|[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿœ]+))*)"
    "(?![\\wÀ-ÿŒœ@'’-])",
  );

  /// Ce qui, derrière le nom, ne s'écrit que d'une personne : « informée »,
  /// « a refait », « passe ». Sans cette preuve (ni [_personneAvant]), rien
  /// n'est lu : derrière « AS » ou « IDE » vient le plus souvent un mot
  /// ordinaire (« as rasage accepté »), et aucune liste ne les nomme tous.
  static final RegExp _predicatDePersonne = RegExp(
    '$_h(?:(?:(?:est|sera|[ée]tait|a$_h[ée]t[ée]|bien|pas|non)$_h)?'
    '(?:inform|pr[ée]ven|avert|absent|pr[ée]sent)(?:ée?|ue?|ie?|e)?|'
    'a$_h(?:refait|fait|vu|pris|signal[ée]|not[ée]|appel[ée]|constat[ée]|'
    'pr[ée]venu|inform[ée]|transmis|administr[ée]|dit)|'
    '(?:re)?passe(?:ra)?|assure(?:ra)?|prend(?:ra)?|fera|reviendra|revient|'
    'pr[ée]vient|informe|informera|pr[ée]viendra|'
    'remplace|s[’\']occupe|signale|confirme|pr[ée]cise|au$_h(?:courant|poste)|'
    'en$_h(?:renfort|repos|cong[ée]|arr[êe]t|poste|formation|pause))'
    r'(?![\wÀ-ÿ])',
    caseSensitive: false,
    unicode: true,
  );

  /// Tournure qui, devant la fonction, désigne une personne : « vu avec l'AS »,
  /// « transmis à », « relais pris par ».
  static final RegExp _personneAvant = RegExp(
    r'(?<![\wÀ-ÿ])(?:avec|par|chez|voir|à|auprès de|appel de|demande de|'
    'signé|signature|merci|appeler|rappeler|selon|pour|dixit|cf|retour|'
    'info|binôme|c[\'’]est)$_h'
    r"(?:(?:l['’]|la |le |notre |une |un ))?$",
    caseSensitive: false,
  );

  static final RegExp _signature = RegExp('[.!?]$_h\$');
  static final RegExp _finDeLigne = RegExp('(?:$_h)?\\.?(?:$_h)?(?=\r?\n|\$)');

  /// Fin de la proposition derrière le nom, ou complément de temps ou de but
  /// (« ce soir », « à 14 h », « pour le linge », « avant midi ») : admis
  /// seulement après [_personneAvant]. « avant » et « après » : P2-1734,
  /// « Appeler AS Zelgof avant midi. » restait en clair.
  static final RegExp _finDeProposition = RegExp(
    '(?:$_h)?(?:\$|[\\r\\n.,;:!?()\\[\\]/|«»"+&–—-])'
    '|$_h(?:à|ce|cet|cette|pour|demain|hier|vers|avant|apr[èe]s)(?![\\wÀ-ÿ])',
    caseSensitive: false,
    unicode: true,
  );

  /// Mots ordinaires d'une transmission qui suivent une fonction abrégée, en
  /// plus des listes du fichier. Liste fermée écrite d'après la langue du soin,
  /// sans accent. Un patronyme homonyme (« Lever ») reste en clair ici, comme
  /// avant P2-1153.
  static final Set<String> _suitesDeFonction = ('absence accueil activite '
          'admission adulte aide aides alimentation alite amende ampoule '
          'annuel apres-midi appel arret atelier autonome avis bain barriere '
          'bas bavard bebe besoin bilan biberon bientot blouse bon bonne '
          'bonjour bonsoir bouche boisson bras brancard bureau calme cassee '
          'cesse chambre change changement chariot chaque chez chute chutes '
          'cible clinique collation collegue commande complet consigne '
          'constantes contention coucher couches cours crise dans dejeuner '
          'demain dernier deux diner dispo disponible dix dose dossier douche '
          'douleur drap eau effectif enceinte encore enfant enfin entree '
          'entretien equilibre escarre etage fait faite femme fiche fin '
          'fini finie foyer frais gauche geriatrie gouter grand gros groupe '
          'hebdo heure heures homme hopital hydratation hygiene ici info '
          'injection intervention jamais jeun jeune jour journee lever libre '
          'linge lit liste long mal malade manque matelas matin medecin mere '
          'mesure midi mieux mobilite moins mois mot motrice moyen nouveau '
          'nouvelle nuit office ordre oral orange oublie pansement parti '
          'partie patient patiente pause perdu perfusion personne petit petite '
          'peur piece plaie plan plus pluie poche poids pole poste pour pouls '
          'premier premiere pres pret prete prise probleme projet promis '
          'protection quart quatre rappel rdv refait relais releve remis '
          'remise repas repos reprise reste retard retour reunion rien ronde '
          'salle samedi sang secteur seul seule seulement semaine service '
          'signe soin soins soir soiree sol somnifere sonde sortie sous soupe '
          'stage suite suivi surveillance table tard temps tension tete tisane '
          'toilette tot tour tous tout toute transfert transmission travail '
          'tres trois trop unite urgent urine vacances verre veste vide visite '
          'vite vraiment vue week-end yeux zone '
          // Qualificatifs et états sans terminaison reconnue.
          'actuel agee agite ancien ancienne anxieux attentif bien blesse '
          'bref calin chaud confus content contente coquet correct court '
          'debout demandeur dispose doux douce droit droite epuise ferme fier '
          'froid gentil gentille grave haut lent lente leger legere lourd '
          'lourde mobile net nette nul nulle occupe ouvert plein propre '
          'quotidien raide rapide sain sale sec seche souple sourd sur surpris '
          'tendu vif vive '
          // Personnes, rôles et lieux du soin.
          'agent ainee apprenant apprentie bain benevole cadre chef couloir '
          'dame docteur doyen eleve famille fille fils frere interne kine '
          'madame maman mari monsieur papa psy pied main dos jambe main '
          'ortho neuro gastro cardio pneumo dermato geronto addicto pedo '
          'liaison secretaire soeur stagiaire tuteur voisin voisine '
          // Verbes au futur, au passé ou à l'infinitif courants.
          'aller aura avoir bien boire dire dois doit donner dort eu etre '
          'faire faut lieu mettre mis pris pu recu su venir venu venue voir '
          'voit vu vue peux peut veux veut vais viens vient '
          // Postes, horaires et services relevés à l'aveugle.
          'doublure binome matinale nocturne ergonome junior senior pivot '
          'sentinelle dialyse diabeto psychogeriatrie mefiante mefiant '
          // Participes irréguliers et mots outils.
          'mais aussi avertie averti surprise surpris reunie reunies reuni '
          'reunis partie sortie endormie assise assis prise remise mise admise '
          'admis permis transmis soumis inscrit ecrit dit fait refait instruit '
          'conduit reduit produit servi servie suivie fini finie parti revenu '
          'revenue venue vetu vetue recu recue prevenu prevenue vu vue apercu '
          'entendu entendue attendu attendue tenu tenue rendu rendue perdu '
          'perdue descendu descendue etendu etendue repondu '
          // Soin, échelles, traitements et animations.
          'nursing morphine insuline paracetamol doliprane antalgique '
          'antibiotique sedation oxygene scope perf perfusion aerosol lavement '
          'glycemie dextro selles lingerie diurese transit hgt eva gir imc mms nrs algoplus doloplus braden '
          'norton tinetti loto chant musique jeux jeu lecture gym cuisine '
          'peinture jardin promenade sieste animation massage toucher '
          'relaxation marche verticalisation transferts appareillage prothese '
          'lunettes appareil auditif dentier stimule incite aide installe '
          'accompagne propose rassure sollicite encourage surveille remplace '
          'signale constate note rapporte observe informe alerte refuse '
          // Relevés par la sonde de #1752 : abréviations de poste, étiquettes.
          'coordo coord coordinatrice coordinateur interim interimaire respi '
          'puer stomato stomatherapeute hospi satisfaisant algo diabete aprem '
          'pavillon avq prenom prenoms nom visa sexe age dest destinataire '
          'cachet paraphe ref reference date signature grade fonction telephone '
          'adresse mobile observation observations motif objet numero '
          // Sigles et étiquettes.
          'ddn dob nir ipp ins nda rpps insee matricule contact fax tel port '
          'portable mail code postal etage bat appt appartement batiment mdt '
          'pap bmi uhr pasa unaf orl admr asv aspa dnr avs tisf caf cpam mdph '
          'ehpad ssiad had chu chs usld ssr cmp hdj')
      .split(' ')
      .toSet();

  /// Terminaisons d'adjectifs, de participes et de noms d'action. Un
  /// patronyme qui les porte (« Lemaire ») reste en clair ici, comme avant.
  static final RegExp _terminaisonOrdinaire = RegExp(
    r'(?:ée?s?|[ée]es?|ique|iques|ible|ibles|able|ables|tion|tions|sion|sions|'
    r'ment|ité|ive|ives|if|ifs|euse|euses|ante|antes|ente|entes|çant|aire|'
    r'aires|iste|istes|ance|ence|eur|eurs|trice|trices|ienne|iennes|'
    r'logie|logies|pathie|pathies|graphie|algie|algies|rgie|rgies|ose|ite|ites|oire|oires)$',
  );

  /// [mot] peut-il être le nom d'un soignant derrière sa fonction abrégée ?
  static bool _nomDeSoignant(String mot) {
    final bas = mot.toLowerCase();
    final cle = _cle(bas).replaceAll('’', "'");
    final sansElision = cle.replaceFirst(RegExp("^(?:c|j|m|n|s|t|qu)'"), '');
    return sansElision == cle &&
        !_terminaisonOrdinaire.hasMatch(bas) &&
        !_suitesDeFonction.contains(cle) &&
        !(cle.endsWith('s') &&
            _suitesDeFonction.contains(cle.substring(0, cle.length - 1))) &&
        !_motsNonAppris.contains(cle.replaceAll("'", '')) &&
        !estMotNeutre(bas) &&
        !verbesDeConsigne.contains(bas) &&
        !estVerbeConjugue(bas) &&
        !_particules.contains(cle) &&
        // Pas [_estUnNom] : son filtre des communes rendait « Roux », « Blanc »,
        // « Bernard » (communes elles aussi), qui sont des noms très courants.
        !pasUnNom.contains(cle) &&
        !nomsCommunsSujet.contains(cle) &&
        !motsNonPatronymes.contains(cle) &&
        !_motsDEtablissement.contains(bas);
  }

  /// Le nom en [debut]..[fin] est-il prouvé, la fonction ouvrant en
  /// [fonction] ?
  static bool _preuveDePersonne(String text, int fonction, int fin) {
    if (_predicatDePersonne.matchAsPrefix(text, fin) != null) return true;
    final avant = text.substring(fonction > 24 ? fonction - 24 : 0, fonction);
    // « RAS cette nuit. AS Brelard » : signature en fin de ligne.
    if (_signature.hasMatch(avant) &&
        _finDeLigne.matchAsPrefix(text, fin) != null) {
      return true;
    }
    return _personneAvant.hasMatch(avant) &&
        _finDeProposition.matchAsPrefix(text, fin) != null;
  }

  /// « tu as », « tu n'as » : le verbe avoir, pas l'aide-soignant.
  static final RegExp _sujetDAvoir =
      RegExp(r'(?<![\wÀ-ÿ])[Tt][Uu][ \t](?:[^\r\n.,;:!?]{0,8})$');

  static List<DetectedEntity> _apresFonctionAbregee(String text) {
    final noms = <DetectedEntity>[];
    for (final m in _apresAbreviationDeMetier.allMatches(text)) {
      if (m.group(1)!.toLowerCase() == 'as' &&
          _sujetDAvoir.hasMatch(
              text.substring(m.start > 16 ? m.start - 16 : 0, m.start))) {
        continue;
      }
      final debut = m.end;
      final particule = _particuleSoignant.matchAsPrefix(text, debut);
      var mot = particule == null
          ? null
          : _motSoignant.matchAsPrefix(text, particule.end);
      mot ??= _motSoignant.matchAsPrefix(text, debut);
      if (mot == null || !_nomDeSoignant(mot.group(1)!)) continue;
      var fin = mot.end;
      // « ide sophie benali » : un prénom de l'INSEE puis le nom.
      if (_prenoms.estPrenom(normName(mot.group(1)!))) {
        final blanc = _blancs.matchAsPrefix(text, fin);
        final suite =
            blanc == null ? null : _motSoignant.matchAsPrefix(text, blanc.end);
        if (suite != null && _nomDeSoignant(suite.group(1)!)) {
          fin = suite.end;
        }
      }
      if (!_preuveDePersonne(text, m.start, fin)) continue;
      noms.add(_nom(text, debut, fin));
    }
    return noms;
  }

  static final RegExp _blancs = RegExp(_h);

  static final PrenomInseeDetector _prenoms =
      PrenomInseeDetector(PrenomsInsee.integre());

  /// Où finit le nom lu en [m], ou `null` si rien n'est à masquer.
  static int? _finDuNom(String text, RegExpMatch m) {
    final mot = m.group(2)!;
    if (_etiquettes[mot]?.matchAsPrefix(text, m.end) != null) return null;
    final cle = _cle(mot);
    if (_etatsDePersonne.contains(cle) &&
        _derrierePersonne.hasMatch(m.group(0)!)) {
      return null;
    }
    if (_qualitesDeRole.contains(cle) && _derriereRole.hasMatch(m.group(0)!)) {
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
  ///
  /// P2-1153 : les noms lus derrière une fonction abrégée ne sont pas repris
  /// (la preuve est trop faible pour masquer le mot partout).
  static List<DetectedEntity> lecturesApprenables(String text) => [
        for (final e in const MetierPatronymeDetector()._derriereUnMetier(text))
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
    final lus = _derriereUnMetier(text);
    // P2-1867 : comme les fonctions abrégées, ces noms ne sont pas repris
    // ailleurs ([lecturesApprenables]) : un mot mal lu s'y propagerait.
    final abreges = [
      ..._apresFonctionAbregee(text),
      ..._apresDeuxPoints(text),
      ..._enTransmission(text),
    ];
    if (abreges.isEmpty) return lus;
    return _union(text, [...lus, ...abreges]);
  }

  List<DetectedEntity> _derriereUnMetier(String text) {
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
    for (final motif in [_apresMetier, _apresRole, _apresAgeOuCouple]) {
      for (final m in motif.allMatches(text)) {
        if (motif == _apresAgeOuCouple && _qualiteDAge(m.group(2)!)) continue;
        final fin = _finDuNom(text, m);
        if (fin == null) continue;
        noms.add(_nom(origine, m.end - m.group(1)!.length, fin));
      }
    }
    return _union(origine, noms);
  }
}
