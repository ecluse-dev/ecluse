import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';
import 'communes_par_departement.dart';
import 'libelle_champ_detector.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';
import 'noms_communs_sujet.dart';
import 'prenom_insee_detector.dart';
import 'verbes_conjugues.dart';

/// Nom inconnu derrière un introducteur fort (P2-1027, mesure
/// `agent/specs/P2-1003.md`) : « Je soussigné, Charlie T. Ward » sortait en
/// clair, aucun de ses mots n'étant dans une liste.
///
/// Derrière six tournures, la forme « [Prénom] I. Nom » ;
/// derrière « représenté(e) par », qui n'attend qu'une partie, un à trois mots à
/// majuscule. Aucun article n'est sauté : le français place là des fonctions et
/// des services (« la Direction », « l'UDAF »). La forme à initiale désigne
/// aussi des lieux et des lots (« Bâtiment C. Accueil ») : devant l'initiale,
/// seul un prénom de l'INSEE est accepté (sauf derrière « représenté(e) par »).
/// Un prénom absent de ce fichier laisse donc le nom en clair, comme avant.
///
/// Troisième règle (P2-1152, resserrée en P2-1177) : le mot à majuscule écrit
/// derrière un numéro de chambre ou de lit, sur une ligne en casse ordinaire,
/// s'il est suivi d'un indice qu'on parle d'une personne.
///
/// Règle qui n'AJOUTE que des entités. La confiance 0.6 fait que le dossier
/// n'apprend aucun patronyme de ce seul indice.
final class IntroducteurNomDetector implements EntityDetector {
  const IntroducteurNomDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _h = '[ \\t\u00A0\u202F]';

  static final RegExp _introducteur = RegExp(
    '(?<![\\p{L}\\p{N}])(?:'
    '(représentée?s?(?:\\(e\\))?s?$_h+par)'
    '|je$_h+soussignée?(?:\\(e\\))?'
    '|(?:notre|nos)$_h+client(?:e|\\(e\\))?s?'
    '|en$_h+présence$_h+(?:de(?![\\p{L}])|d[\'’])'
    '|à$_h+l[\'’]attention$_h+(?:de(?![\\p{L}])|d[\'’])'
    '|signée?(?:\\(e\\))?(?:$_h+par)?'
    ')(?![\\p{L}])$_h*[,:]?$_h*',
    caseSensitive: false,
    unicode: true,
  );

  static const String _mot = "\\p{Lu}[\\p{L}\\p{M}'’-]*[\\p{L}\\p{M}]";

  /// Nom complet derrière un rôle (P2-1041) : deux ou trois mots à majuscule,
  /// initiale centrale et particules admises. Un mot seul ne suffit pas
  /// (« Destinataire : Comptabilité »).
  static const String _nomComplet = '$_mot(?:$_h+\\p{Lu}\\.)?'
      '(?:$_h+(?:(?:van|von|der|den|de|la|del|da|dos|das|di|du|le|bin|bint|'
      'ibn|ben|el|al|af|zu|ze|lo|ten|ter)$_h+){0,3}$_mot){1,2}';

  /// Rôles d'un contrat ou d'un formulaire. Le rôle seul n'est pas un nom.
  static const String _role = '(?:partie$_h+\\p{Ll}+'
      '|(?:(?:le|la)$_h+|l[\'’])?(?:emprunteur|emprunteuse|prêteur|prêteuse|'
      'émetteur|émettrice|destinataire|demandeur|demanderesse|défendeur|'
      'défenderesse|bailleur|bailleresse|locataire|preneur|preneuse|assurée?|'
      'souscripteur|souscriptrice|mandant|mandante|acheteur|acheteuse|'
      'acquéreur|vendeur|vendeuse|titulaire(?:$_h+(?:de$_h+la$_h+police|'
      'du$_h+(?:compte|bail|contrat)))?))';

  /// Fin d'un champ : le nom doit finir là. « Banque postale » ne finit pas
  /// après « Banque ».
  static const String _finDeChamp =
      '(?=$_h*(?:\r?\$|[,;.(|<]|[-–—]$_h)|$_h+(?:né|née|demeurant|domiciliée?)'
      '(?![\\p{L}]))';

  /// « Rôle : », en tête de ligne. Lu sans la casse ; le nom qui suit, lui,
  /// garde ses majuscules.
  static final RegExp _derriereRole = RegExp(
    '^$_h*(?:[-•*·]$_h+)?$_role$_h*:$_h*',
    multiLine: true,
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _champComplet =
      RegExp('($_nomComplet)$_finDeChamp', multiLine: true, unicode: true);

  /// « Nous, Nom, » et « notre client, Nom, » : le nom entre deux virgules.
  static final RegExp _entreVirgules = RegExp(
    '(?<![\\p{L}\\p{N}])(?:[Nn]ous|(?:[Nn]otre|[Nn]os)$_h+[Cc]lient(?:e|\\(e\\))?s?)'
    '$_h*,$_h*($_nomComplet)(?=$_h*,)',
    unicode: true,
  );

  /// Ligne de conversation horodatée : « [14:42:01] Nom : ».
  static final RegExp _horodatage = RegExp(
    '^$_h*\\[(?:\\d{1,2}[/.-]\\d{1,2}(?:[/.-]\\d{2,4})?,?$_h+)?'
    '\\d{1,2}[:h]\\d{2}(?::\\d{2})?\\]$_h*($_nomComplet)(?=$_h*:)',
    multiLine: true,
    unicode: true,
  );

  /// P2-1247 : « 12/03 », « 12/03/2026 » (le mois sur deux chiffres : « 1/2 »
  /// d'une posologie n'en est pas une), « 08h00 », « 08 h 00 ».
  static const String _dateOuHeure =
      '(?:\\d{1,2}/\\d{2}(?:/(?:\\d{4}|\\d{2}))?(?!\\d)'
      '|\\d{1,2}(?:[h:]|$_h+h(?![\\p{L}]))(?:$_h*\\d{2})?)';

  /// P2-1178 : « Quorvaux J. : pansement fait. », nom puis initiale en tête de
  /// ligne (liste de service, transmissions). Trois conditions bornent la
  /// forme : la tête de ligne (une puce, une date ou une heure admises), le
  /// point de l'initiale (« Vitamine C : » n'en a pas) et, derrière elle, un
  /// deux-points, un tiret ou une parenthèse. Une seule initiale, ou deux liées
  /// par un trait d'union : « B.U. », « E.C.G. » sont des sigles.
  static final RegExp _nomPuisInitiale = RegExp(
    // La vue de détection colle « Matin.\n08h00 » en « Matin.08h00 » : une
    // date ou une heure derrière un point vaut tête de ligne. Elle change
    // aussi en espace le saut de « Secteur 2\n12/03 » : une date derrière un
    // chiffre et une espace est donc admise.
    '(?:^|(?<=[.!?])(?=$_dateOuHeure)|(?<=\\d )(?=\\d{1,2}/\\d{2}(?!\\d)))'
    '$_h*(?:(?:[-•*·–—]|$_dateOuHeure$_h*[:–—-]?)$_h*){0,2}'
    '($_mot(?:$_h+$_mot)?$_h+\\p{Lu}(?:\\.-\\p{Lu})?\\.)'
    '(?=$_h*[:(–—]|$_h+-$_h)',
    multiLine: true,
    unicode: true,
  );

  /// Mots qui portent une lettre de classement ou de dosage : « Hépatite B. »,
  /// « Vitamine C. », « Lettre A. ». Liste fermée, en plus de [_jamais].
  static final Set<String> _portentUneLettre = ('vitamine vitamines '
          'hépatite hepatite grippe virus souche groupe rhésus rhesus facteur '
          'protocole procédure procedure consigne paragraphe point figure item '
          'liste stade grade niveau série serie version variante hypothèse '
          'hypothese solution proposition réponse reponse question choix cas '
          'menu régime regime texture échelle echelle score index indice test '
          'bilan examen traitement surveillance régulation coupe vue axe plaie '
          'escarre patient patiente résident résidente resident residente '
          'usager usagère lit bras jambe côté cote plan voie tube flacon poche '
          'seringue ampoule dose injection perfusion pansement matériel '
          'materiel classeur armoire tiroir étagère etagere chariot onglet '
          'fichier pièce piece avis motif objet note remarque titre rubrique '
          'exemple schéma schema photo scénario scenario équipe lundi mardi '
          'mercredi jeudi vendredi samedi dimanche matin midi soir nuit '
          'température temperature tension glycémie glycemie pouls saturation '
          'hémoglobine hemoglobine contrôle controle cure chimio poids taille '
          'diurèse diurese transit selles urines douleur sommeil appétit appetit')
      .split(' ')
      .toSet();

  static bool _nomDevantInitiale(String valeur) {
    final mots = valeur.split(_blancs)..removeLast();
    return mots.every((mot) {
      final bas = mot.toLowerCase();
      return mot.length > 2 &&
          !_ecarte(mot) &&
          !_pasDesPersonnes.contains(bas) &&
          !_portentUneLettre.contains(bas) &&
          !nomsCommunsSujet.contains(bas);
    });
  }

  /// [valeur], un ou deux mots puis une initiale, nomme-t-elle une personne ?
  /// Partagé avec `InitialeLibelleDetector` (P2-1697).
  static bool nomDevantInitiale(String valeur) => _nomDevantInitiale(valeur);

  /// Mots d'un champ qui nomme une chose ou un organisme, et non une personne.
  static const Set<String> _pasDesPersonnes = {
    'voir', 'néant', 'neant', 'aucun', 'aucune', 'idem', 'même', 'sans', //
    'non', 'page', 'compte', 'joint', 'postale', 'assurances', 'assurance', //
    'crédit', 'credit', 'compagnie', 'groupe', 'office', 'syndicat', //
    'copropriété', 'trésor', 'tresor', 'trésorerie', 'public', 'publique', //
    'national', 'nationale', 'régional', 'régionale', 'départemental', //
    'général', 'générale', 'generale', 'france', 'habitat', 'immobilier', //
    'gestion', 'finances', 'services', 'comptabilité', 'comptabilite', //
    'ressources', 'humaines', 'système', 'systeme', 'support', 'accueil', //
    'informatique', 'technique', 'commercial', 'clientèle', 'clientele', //
    'madame', 'monsieur', 'sa', 'sas', 'sarl', 'sci', 'eurl', //
  };

  /// Le champ [valeur] désigne-t-il une personne ?
  static bool _personne(String valeur) {
    for (final mot in valeur.split(_blancs)) {
      final bas = mot.toLowerCase();
      // « de la » et les initiales ne disent rien du champ.
      if (mot == bas || (mot.length == 2 && mot.endsWith('.'))) continue;
      if (_ecarte(mot) || _pasDesPersonnes.contains(bas)) return false;
    }
    return true;
  }

  static final RegExp _aInitiale = RegExp(
    '(?:($_mot)$_h+)?\\p{Lu}\\.$_h*($_mot)(?![\\p{L}\\p{N}])',
    unicode: true,
  );

  static final RegExp _nomSimple = RegExp(
    '$_mot(?:$_h+$_mot){0,2}(?![\\p{L}\\p{N}\'’])',
    unicode: true,
  );

  static final RegExp _blancs = RegExp('$_h+');

  static final PrenomInseeDetector _prenoms =
      PrenomInseeDetector(PrenomsInsee.integre());

  static bool _estPrenom(String mot) =>
      mot.split('-').any((m) => _prenoms.estPrenom(normName(m)));

  /// Civilités, titres, déterminants, lieux, lots, services et organismes,
  /// en minuscules. Un de ces mots dans le groupe l'écarte en entier.
  static const Set<String> _jamais = {
    // Civilités et titres.
    'm', 'mm', 'mr', 'mme', 'mlle', 'madame', 'monsieur', 'mademoiselle',
    'me', 'maître', 'maitre', 'dr', 'docteur', 'pr', 'professeur', //
    // Déterminants et renvois.
    'le', 'la', 'les', 'un', 'une', 'des', 'du', 'de', 'son', 'sa', 'ses',
    'notre', 'nos', 'votre', 'vos', 'leur', 'leurs', 'ce', 'cette', 'ces',
    // Lieux et découpages.
    'salle', 'lot', 'bâtiment', 'batiment', 'zone', 'annexe', 'aile', 'porte',
    'poste', 'parking', 'escalier', 'unité', 'unite', 'bureau', 'niveau',
    'secteur', 'quai', 'hall', 'bloc', 'pavillon', 'étage', 'etage', 'chambre',
    'pôle', 'pole', 'îlot', 'ilot', 'résidence', 'residence', 'allée', 'allee',
    'cour', 'site', 'local', 'entrée', 'entree', 'sortie', 'rue', 'avenue',
    'place', 'route', 'centre', 'foyer', 'maison', 'atelier', 'magasin',
    'entrepôt', 'ascenseur', 'couloir', 'vestiaire', 'box', 'module',
    // Documents et classements.
    'formulaire', 'dossier', 'ligne', 'colonne', 'tableau', 'article',
    'chapitre', 'grille', 'fiche', 'modèle', 'modele', 'option', 'type',
    'catégorie', 'categorie', 'section', 'tranche', 'phase', 'plan', 'rang',
    'classe', 'groupe', 'partie', 'volet', 'cahier', 'casier', 'document',
    'contrat', 'devis', 'facture', 'procès-verbal', 'rapport',
    // Services, organismes, fonctions.
    'service', 'équipe', 'equipe', 'direction', 'secrétariat', 'comité',
    'commission', 'conseil', 'cabinet', 'société', 'societe', 'association',
    'agence', 'mairie', 'union', 'fédération', 'mutuelle', 'caisse', 'banque',
    'établissement', 'etablissement', 'entreprise', 'organisme', 'groupement',
    'président', 'présidente', 'directeur', 'directrice', 'gérant', 'gérante',
    'responsable', 'chef', 'maire', 'tuteur', 'tutrice', 'curateur',
    'curatrice', 'mandataire',
  };

  static bool _ecarte(String mot) {
    final bas = mot.toLowerCase();
    return _jamais.contains(bas) || estMotNeutre(bas);
  }

  /// Un mot seul tout en capitales et court est un sigle (« CCAS »).
  static bool _sigle(String mot) => mot.length <= 5 && mot == mot.toUpperCase();

  /// P2-1152 : numéro de chambre ou de lit, forme la plus courante d'une
  /// transmission (« Ch 7 Chevalier : selles ce matin », 42 / 48 en clair,
  /// `agent/specs/P2-1150.md`). « ch7 », « Ch. 7 », « Chambre 7 », « lit 4 », et
  /// un numéro de trois chiffres en tête de ligne suivi de « : ».
  static final RegExp _chambre = RegExp(
    '(?:(?<![\\p{L}\\p{N}])(?:chambre|ch\\.?|lit)$_h*(?:n°$_h*)?\\d{1,4}'
    '(?![\\p{L}\\p{N}]|[.,/]\\d)$_h*[:,–—-]?'
    '|^$_h*\\d{3}$_h*:)$_h*',
    multiLine: true,
    caseSensitive: false,
    unicode: true,
  );

  /// P2-1610 : « relève 21h : Zelgof dort », « 16h Zelgof dort » : derrière une
  /// heure, le patronyme seul partait en clair 184 fois sur 200
  /// (`agent/specs/P2-1601.md`). L'heure doit être précédée de « relève » ou
  /// ouvrir la ligne (puce admise) ; après un point aussi, la vue de détection
  /// recollant « Matin.\n08h00 ». La suite exigée est plus stricte que
  /// derrière une chambre : voir [_suiviDeLaPersonne].
  static final RegExp _heure = RegExp(
    '(?:(?:^|(?<=[.!?]))$_h*(?:[-–•*·]$_h*)?(?:relève$_h+)?'
    '|(?<![\\p{L}])relève$_h+)'
    '(?:[01]?\\d|2[0-3])$_h?h(?:$_h?[0-5]\\d)?(?![\\p{L}\\p{N}])$_h*:?$_h*',
    multiLine: true,
    caseSensitive: false,
    unicode: true,
  );

  /// Un mot, particules admises devant (« Da Silva », « le goff »).
  static final RegExp _nomDeChambre = RegExp(
    '((?:(?:da|de|des|del|di|dos|das|du|le|la|van|vander|vanden|von|el|al|ben|aït)$_h+){0,2})'
    "(\\p{L}[\\p{L}\\p{M}'’-]*[\\p{L}\\p{M}])(?![\\p{L}\\p{N}])",
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _motSuivant = RegExp(
    "$_h+(\\p{L}[\\p{L}\\p{M}'’-]*[\\p{L}\\p{M}])(?![\\p{L}\\p{N}'’])",
    unicode: true,
  );

  /// Ce qui s'écrit derrière un numéro de chambre sans être un nom. Liste
  /// fermée écrite d'après la langue du soin ; féminin et pluriel sont reconnus
  /// par [_motDeSoin]. Les mots qui sont un patronyme fréquent du fichier des
  /// noms de l'Insee (3 000 naissances et plus : « Grand », « Voisin »,
  /// « Poisson ») en sont retirés et restent masqués, sauf quelques mots très
  /// courants en chambre (« porte », « marche »). Sans accent.
  static final Set<
      String> _motsDeChambre = ('a-faire abdomen abilify abime absent accepte accompagnement accueil '
          'actiskenan activite activites adaptable admission adresse aeration '
          'aere aerer aerosol affaires agitation agite agrafes agressif '
          'agressivite aide aide-soignante aiguille aile alarme alcool alerte '
          'alese aleses alimentation alite allergie allergies alliance allonge '
          'allume allumettes ambulance ambulancier ami amie amoxicilline '
          'ampoule analyse angoisse animateur animation animatrice annexe '
          'anniversaire annule annuler anormal antalgique antecedents '
          'antibiotique anticipees anticoagulant anurie anxiete anxieux apaise '
          'apathie aphasie apnee appareil appareils appel appele appeler '
          'appetit apporte apporter apres apres-midi argent armoire arret '
          'arrive arrivee ash assiette assis assise assistance assistante '
          'atelier atrovent attelle attendre attendu attention attitude '
          'attribue audition augmentin aujourdhui aumonier autonome '
          'autorisation autorise avant avant-bras avec avis badge baignoire '
          'bain baisse balance ballonnement bandage bande bandelette '
          'bandelettes bas-de-contention bassin bavoir bebe benevole bequille '
          'bequilles besoin biberon bien bientot biere bijoux bilan biologie '
          'bionettoyage biopsie biscuits blessure bloque boisson bol bouche '
          'bouge bouilloire bracelet brancard brancardier branche bras bricanyl '
          'brossage brosse bruit brulure bruyant cadre cafe cafetiere calecon '
          'calme canne cannes capteur car carafe cardio cardiologie carte casse '
          'cassee catheter cauchemars ce ce-matin ce-soir ceinture certificat '
          'ces cet cette cf chaise change changer changes charge chargeur '
          'chariot chaud chauffage chaussette chaussons chaussure chaussures '
          'chemise chevet cheville chez chirurgie choc chocolat chute cicatrice '
          'cigarette cigarettes classeur cle clef cles climatisation '
          'climatiseur cloison coccyx coeur cognitif coiffage coiffeur coiffure '
          'colere colis collant collation collyre coloscopie coma commande '
          'commander comme commence commode complement complements comportement '
          'compote compresse compresses comprime comprimes conclusion condamne '
          'confirme confirmer confort confus confusion conscient consentement '
          'consigne consignes constante constantes constipation consultation '
          'contacte contacter contagieux contention contrainte controle '
          'controler convocation convulsions coproculture correct corset cou '
          'couche coucher couches coude couette couloir coup coupure '
          'courbatures courrier coussin coussins couteau couverture covid '
          'crachat crachats crachoir crampe creme cri cris crise crp cuillere '
          'cuir-chevelu cuisine cuisse culotte culottes curateur cuvette '
          'cyanose dafalgan dame danger deambulateur deambulation debloque '
          'debout debranche debut decede deces decharge dechet dechire declare '
          'degage deja dejeuner delirant delire delires demain demande demander '
          'demangeaisons demeler dent dentier dentifrice dentiste depakote '
          'depart depistage deplacement deplie depression depuis deranger '
          'dermato dernier descendu deshabillage desinfecte desinfecter '
          'desinfection desorientation desoriente dessert dextro diabete '
          'diagnostic dialyse diarrhee diete dieteticien dieteticienne '
          'difficile dimanche diner directives discours disponible diurese '
          'docteur doigt doliprane donc donne donner doppler dormi dort dos '
          'dose doses dossier double douche doudou douleur douleurs douloureux '
          'drain drap drap-housse drogue dynamique dysarthrie dyspnee eau ecbu '
          'ecchymose ecg echelle echo echographie ecoute ecran eczema eeg '
          'effectuer efferalgan effets efficace effleurage elimination eliquis '
          'elle elles emporte emprunte en en-cours encombre encombrement encore '
          'endormi enerve enfant enfants enfin enlever ensuite entrant entree '
          'entretien epaississant epaule epilepsie epistaxis epouse epuise '
          'equilibre equipe ergo ergotherapeute erytheme escarre essai '
          'estheticienne estomac et etage etat eteint etiquette evacuation '
          'evaluation eveil eveille examen excite exterieur externe facile '
          'faible faim faire fait faite famille fatigue fausse fausses fauteuil '
          'fauteuils faux fecalome femme fenetre ferme fermer fesse fete feu '
          'feuille fibrillation fibroscopie fiche fievre fille fils fin fini '
          'fixe fixer flacon foie fois fonctionne force forlax formulaire '
          'fourchette fracture frais frequence frigo frisson frissons froid '
          'front fruit fruits fugue fugues fuite gale gant gants garde gastro '
          'gaviscon gaz gel gelifiee gelule gencive genou glace glycemie '
          'gobelet gonfle gonflement gorge gouter goutte gouttes grabataire '
          'grave griffure grille grippe guidon gyneco habillage habille habits '
          'hachee haldol haleine hall hallucination hallucinations hanche '
          'haricot haut hebergement hematome hematurie hemiplegie hemoculture '
          'hemodialyse hemoglucotest hemorragie heure hier homme hopital hoquet '
          'horaire hospitalisation hotel humeur humide hydratation hydrate '
          'hygiene hypertension hyperthermie hypoglycemie hypotension '
          'hypothermie ictere idee idees idem il ils immobilisation important '
          'impossible incident incontinence incontinent incorrect indisponible '
          'inefficace inexium infection infirmerie infirmiere inflammation '
          'information informe inhalateur inhalation injection inoccupe '
          'inondation inonde inquiet inr inscrit insomnie instable installation '
          'installe insuline interdit interne intervention intestin '
          'introduction inutile inventaire ionogramme irm irrigation irritation '
          'isole isolement ivre jamais jambe jete jeudi jeun jeux joue jour '
          'journal journee jus kardegic keppra kine kinesitherapeute '
          'laboratoire lait lampe lancette langue lantus lasilix lavabo lavage '
          'lave lavement laver lecteur lecture legume legumes lendemain lent '
          'leponex lessive lettre leucorrhees leve-malade lever levothyrox '
          'levre lexomil libere liberer libre lien linge lingette liquide lit '
          'literie lithium livraison livre logement logorrhee lombaire '
          'lombaires lotion loto lourd lovenox loxapac lucide lumiere lundi '
          'lunettes magazine main maintenant mais mal malade malaise manger '
          'manie manipulation manque manteau marche mardi mari masque massage '
          'matelas matelas-air materiel matin matinee mauvais maux medecin '
          'medical medicalise medicament melange meleana menage menton mercredi '
          'mere message messe mesure mettre meuble micro-ondes miction midi '
          'mieux minerve miroir mis mise mixe mixee mobile mobilisation '
          'mobilite moins mois molle moniteur montauban monte montre mopral '
          'moral morphine morsure mort moteur mouche mouille moulinee mouvement '
          'movicol moyen mucus muet multiple mutation mutisme mycose narine '
          'nausee nausees ne nebulisation necessaire negatif negative neige '
          'nerveux nettoyage nettoye nettoyer neuf neurologie nez nfs ni nid '
          'niece noir nok nom non normal note noter nourri nourriture nouveau '
          'nouvel nouvelle novorapid nuit numero nuque nurse nursing objets '
          'obligatoire observation occlusion occupe oedeme oedemes oeil office '
          'ok on ongle ophtalmo opposition ordinateur ordonnance ordre oreille '
          'oreiller orientation orl orteil orthese orthophoniste orthoptiste ou '
          'oubli oublie oui ouvert ouvrir ovule oxygene oxynorm paille pain '
          'pale paleur palliatif pancarte panne pansement pansements pantalon '
          'pantoufle papa papier papiers par paracetamol paragraphe paralysie '
          'paravent parfois parole partage parti partiel pas passage passer '
          'patch patient paupiere pause peau pedicure peinture pendant penderie '
          'penible percee perdu perf perfuse perfusion periode permission '
          'persecution personne perte pese pesee petit-dej petit-dejeuner '
          'petit-fils petite-fille peu peur pharmacie pharmacien phobie photo '
          'photos physique pied pied-a-perfusion pieds pilulier piqure piscine '
          'placard plafond plaie plainte plan plat plateau platre plein pleurs '
          'pli plie pluie plus pneumo poche podologue poids poignet point '
          'poitrine pole pommade pompe ponction portable porte portefeuille '
          'pose poser positif position positionnement positive posologie '
          'possible poste pot potage potence pouce pouls poumon pour '
          'pousse-seringue poussee pouvoir pre precaution precautions '
          'prelevement premier prendre prepare preparer prescription presence '
          'present pression prete prevenir prevention prevenu previscan prevoir '
          'prevu pris prise prise-de-sang prive probleme prochain proche '
          'proches produit programme programmer projet promenade pronostic '
          'propos propre proprete prostration protection protections prothese '
          'protocole provisoire prudence prurit psy psychiatre psychologue '
          'psychomotricien psychomotricienne pudding puis pull puree purulent '
          'pyjama quand quart quotidien radiateur radio radiographie radiologie '
          'raideur rail ramasser rampe range rangement rappel rappele rappeler '
          'ras rasage rase rasoir rdv reanimation reapprovisionner rectorragie '
          'recu recupere reeducation refaire refait refection refectoire reflux '
          'refrigerateur refus refuse regard regime regle regles regulier rein '
          'releve religieux remarque remettre remis remise remplace '
          'remplacement remplacer rempli rendez-vous rendu renouveler rentre '
          'reorientation reparation repare reparer repas repit reponse reporte '
          'reporter repos repris reprise reservation reserve reservee residence '
          'resident respiration responsable restaurant reste resultat retard '
          'retention retire retirer retour retournement retrait retrouve '
          'reunion reveil reveille revenu revoir revu rhumato rhume rideau '
          'rideaux rien risperdal risque rituels robe rocephine rollator rond '
          'ronflement rotation rougeur roulant rouleau rythme sac sachet sacrum '
          'saignement sain sale salon samedi samu sang sanitaire sans sante sas '
          'satisfait saturation saturometre sauf savon scanner scelle scope '
          'score se sec seche secretion secteur secu sedation sein sejour sel '
          'selle selles semaine semelle semelles senior sensible sepsis seresta '
          'seringue seringues serum servi serviette seul severe shampoing '
          'shampooing si siege sieste signal signale signaler silence simple '
          'sirop situation skenan slip smecta smur sodium soeur soif soignant '
          'soin soins soir soiree sol solide solliciter solution sommaire '
          'sommeil somnifere somnolence somnolent sondage sonde sonner sonnette '
          'sortant sorti sortie souci souffle souffrance souille soulage '
          'soulever soupe souriant sous sous-vetement soutien-gorge souvent '
          'sparadrap spasfon spasme specialiste stable stagiaire stationnaire '
          'sterile stimulation stomato stomie stop store stress stylo sucre '
          'sueur sueurs suite suivi suivre sujet suppositoire sur surdite '
          'surveillance surveiller suture sutures symptome syncope synthese '
          'systeme tabac table tablette tabouret tache taie taille tampon tasse '
          'taux taxi tegretol teint tele telecommande telephone television '
          'temoin temperature temporaire temps tendu tensiometre tension tente '
          'tercian terminal termine terrain test tete texture the therapie '
          'thermometre thorax tibia tiede tiroir tisane tissu tocs toilette '
          'toilettes tolerance tombe tonique tonus torse toucher toujours tour '
          'tousse toux trace traitement traitements tramadol tranchants '
          'transfert transfusion transit transmission transport travail travaux '
          'traversin tremblements trempe tres triste trop trou trouble '
          'trousseau trouve tube tubulure tumeur tuteur tuyau ulcere ultime '
          'urgence urgences urgent urinal urine urinoir urologie usage usager '
          'use utile vacant vaccin vaccination vaisselle valeur valide valise '
          'valium vase veille veilleuse vein veine velo vendredi ventilateur '
          'ventilation ventoline ventre verifie verifier verre verrou vers '
          'verticalisateur verticalisation vertige vertiges vessie veste '
          'vetement veuf viande vide video vieux vigilance vigile vin virus '
          'visage visite visiteur vitre vivre voie voir voisine voix volet vomi '
          'vomissement vomissements vsl vu vue wc week-end xanax xarelto yaourt '
          'yeux zona zyprexa '
// Relevés par la sonde de #1760 : échelles, usage, matériel. Un mot
          // présent au fichier des noms de l'Insee (« Merci », « Glasgow »,
          // « Katz ») reste masqué.
          'voila cantine bmr bhre hta avc bladder pyrexie apyrexie oligurie '
          'nebuliseur ridelles urticaire leve-personne succes erreur methane '
          'methodes braden waterlow tinetti algoplus doloplus karnofsky mms '
          'mmse anurie polyurie bradycardie tachycardie hypoxie sepsie oedeme '
          'erytheme prurit melena encombre extincteur interrupteur ampoule '
          'store evier lavabo douchette moisissure plinthe poignee charniere '
          'sonnerie appel-malade potence surmatelas urinal bassine taie '
          'couverture halloween epiphanie ascension')
      .split(' ')
      .toSet();

  /// Participes, noms d'action et adjectifs reconnus à leur terminaison. « -é »
  /// au masculin, « -ant », « -ique » et « -eux » n'y sont pas : des patronymes
  /// les portent (« Barré », « Durant », « Lignereux »).
  static final RegExp _terminaisonDeSoin =
      RegExp(r'(?:ée|ées|és|tion|sion|ement|euse)$');

  static String _sansAccent(String mot) {
    const avec = 'àâäéèêëîïôöùûüÿç';
    const sans = 'aaaeeeeiioouuuyc';
    return mot.split('').map((c) {
      final i = avec.indexOf(c);
      return i < 0 ? c : sans[i];
    }).join();
  }

  static bool _motDeSoin(String mot) {
    var bas = mot.toLowerCase().replaceAll('’', '\'');
    if (bas.startsWith('l\'')) return true;
    if (bas.startsWith('d\'')) bas = bas.substring(2);
    if (_jamais.contains(bas) ||
        estMotNeutre(bas) ||
        estVerbeConjugue(bas) ||
        verbesDeConsigne.contains(bas) ||
        _terminaisonDeSoin.hasMatch(bas)) {
      return true;
    }
    final plat = _sansAccent(bas);
    if (MetierPatronymeDetector.pasUnNom.contains(plat) ||
        MetierPatronymeDetector.motsNonPatronymes.contains(plat) ||
        nomsCommunsSujet.contains(plat)) {
      return true;
    }
    // Féminin et pluriel : « occupées » → « occupe », « fermée » → « ferme ».
    return [
      plat,
      for (final fin in const ['s', 'e', 'es', 'x'])
        if (plat.endsWith(fin)) plat.substring(0, plat.length - fin.length)
    ].any(_motsDeChambre.contains);
  }

  /// P2-1177 : ce qui suit le nom. « : », virgule, tiret détaché ou fin de
  /// ligne ; l'absence d'indice laisse le mot lisible (« Ch 34 Siphon neuf »).
  static final RegExp _separateurDeNom = RegExp(
    '$_h*(?:[:,]|[.!?…]*$_h*(?=[\\r\\n]|\$))|$_h+[–—-](?=$_h)',
  );

  /// Négation, pronom réfléchi ou auxiliaire : un verbe suit.
  static final RegExp _ouvreUnVerbe = RegExp(
    '$_h+(?:(?:a|va|est|était|sera|avait|se|ne)(?![\\p{L}\\p{N}\'’-])'
    '|[sn][\'’](?=\\p{Ll}))',
    unicode: true,
  );

  /// Mot en minuscules qui suit, un adverbe sauté (« bien dormi »).
  static final RegExp _motDApres = RegExp(
    '$_h+(?:(?:très|bien|mal|toujours|encore|plus|moins)$_h+)?'
    '(\\p{Ll}[\\p{Ll}\\p{M}]*)(?![\\p{L}\\p{N}\'’-])',
    unicode: true,
  );

  /// États usuels que ni les verbes ni la terminaison « -é » ne reconnaissent.
  static final Set<String> _etats = ('calme stable confus confuse somnolent '
          'somnolente algique anxieux anxieuse douloureux douloureuse fébrile '
          'apyrétique mutique asthénique dyspnéique nauséeux nauséeuse triste '
          'inquiet inquiète agressif agressive opposant opposante absent '
          'absente présent présente sorti sortie parti partie endormi endormie '
          'dormi')
      .split(' ')
      .toSet();

  static final RegExp _participe = RegExp(r'é(?:e|s|es)?$');

  /// Étiquette de formulaire devant sa donnée (« Tél : 06… », « DDN 12/03 ») :
  /// le « : » n'annonce pas ici ce qu'on dit d'une personne.
  static final Set<String> _etiquettes = ('tél tel port portable gsm mail '
          'courriel e-mail ddn né née ipp iep ins nir prénom nom sexe âge age '
          'poids taille température tension pouls dextro allergie allergies '
          'autonomie objectif régime contention transmission')
      .split(' ')
      .toSet();

  static final RegExp _donnee = RegExp('$_h*[:\\d]');

  /// « RAS » : le seul état écrit en capitales.
  static final RegExp _rienASignaler =
      RegExp('$_h+RAS(?![\\p{L}])', unicode: true);

  /// P2-1611 : « Ch 6 Zelgof chute », « douleur 4/10 », « à revoir » : trois
  /// suites de soin qu'aucune règle ci-dessous ne reconnaît (83 noms sur 200 en
  /// clair, `agent/specs/P2-1601.md`). Liste fermée.
  static final RegExp _suiteDeSoin = RegExp(
    '$_h+(?:chutes?|douleurs?|à$_h+revoir)(?![\\p{L}\\p{N}\'’-])',
    unicode: true,
  );

  static bool _suiviDUnIndice(String text, int fin) {
    if (_suiteDeSoin.matchAsPrefix(text, fin) != null ||
        _rienASignaler.matchAsPrefix(text, fin) != null ||
        _separateurDeNom.matchAsPrefix(text, fin) != null ||
        _ouvreUnVerbe.matchAsPrefix(text, fin) != null) {
      return true;
    }
    final mot = _motDApres.matchAsPrefix(text, fin)?.group(1);
    if (mot == null) return false;
    return estVerbeConjugue(mot) ||
        _etats.contains(mot) ||
        _participe.hasMatch(mot);
  }

  /// P2-1610 : derrière une heure, un agenda s'écrit autant qu'une relève
  /// (« 14h Scrabble : salle 2 », « 16h Loto annulé »). Le deux-points et la
  /// fin de ligne, indices suffisants derrière une chambre, ne le sont plus :
  /// il faut un des mots de suite de [_suiviDUnIndice], qui ne dise pas le
  /// sort d'un évènement. Mesuré sur 400 lignes d'agenda : 260 masquées avec
  /// les indices de la chambre.
  static bool _suiviDeLaPersonne(String text, int fin) {
    final debut = _ponctuationAvantSuite.matchAsPrefix(text, fin)?.end ?? fin;
    if (_rienASignaler.matchAsPrefix(text, debut) == null &&
        _separateurDeNom.matchAsPrefix(text, debut) != null) {
      return false;
    }
    return _suiteDEvenement.matchAsPrefix(text, debut) == null &&
        _suiviDUnIndice(text, debut);
  }

  static final RegExp _ponctuationAvantSuite = RegExp('$_h*[:,](?=$_h)');

  static final RegExp _suiteDEvenement = RegExp(
    '$_h+(?:(?:a|est|sera|était|avait|va|se|ne|été|être|bien|pas|aura)$_h+){0,3}'
    '(?:(?:annul|report|maintenu|prévu|présent|organis|anim|décal|déplac'
    '|avanc|termin|commenc|confirm|ouvert|ferm|assur|propos|suspend|supprim'
    '|début|démarr|repren|repris|modifi|programm|fix|déroul)\\p{L}*|lieu)'
    '(?![\\p{L}\\p{N}])',
    caseSensitive: false,
    unicode: true,
  );

  static final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
  static final RegExp _majuscule = RegExp(r'\p{Lu}', unicode: true);

  /// Sur une ligne toute en minuscules ou toute en capitales, la casse ne dit
  /// plus rien et l'indice seul prendrait « siphon bouché » : rien n'est lu.
  static bool _casseOrdinaire(String text, int position) {
    final debut = position == 0 ? 0 : text.lastIndexOf('\n', position) + 1;
    var fin = text.indexOf('\n', position);
    if (fin < 0) fin = text.length;
    final ligne = text.substring(debut, fin);
    return _minuscule.hasMatch(ligne) && _majuscule.hasMatch(ligne);
  }

  static final Set<String> _communes = {
    for (final liste in communesParDepartement.values) ...liste.split('\n'),
  };

  /// Commune seule en fin de ligne (« Ch 7 Besançon ») : rien ne dit que c'est
  /// une personne. Avec un autre indice, le patronyme homonyme reste masqué.
  static bool _communeEnFinDeLigne(String text, String mot, int fin) {
    if (!_finDeLigne.hasMatch(text.substring(fin))) return false;
    final cle = _sansAccent(mot.toLowerCase())
        .toUpperCase()
        .replaceAll(RegExp('[^A-Z]+'), ' ')
        .replaceFirst(RegExp(r'^(?:LE|LA|LES|L) '), '')
        .replaceFirst(RegExp(r'^ST '), 'SAINT ');
    return _communes.contains(cle.trim());
  }

  static final RegExp _finDeLigne = RegExp('^$_h*[.!?…]*$_h*(?:\$|[\\r\\n])');

  /// P2-1152 et P2-1610 : le nom écrit derrière un numéro de chambre ou une
  /// heure de relève, avec le prénom ou le nom qui le suit.
  static Iterable<DetectedEntity> _derriereChambre(String text) sync* {
    for (final (numero, suivi) in [
      for (final n in _chambre.allMatches(text)) (n, _suiviDUnIndice),
      for (final n in _heure.allMatches(text)) (n, _suiviDeLaPersonne),
    ]) {
      final m = _nomDeChambre.matchAsPrefix(text, numero.end);
      if (m == null) continue;
      final mot = m.group(2)!;
      // « Petit déjeuner », « petit passage » : « Petit » seul est un patronyme.
      if (!_capitale(mot) && !_capitale(m.group(0)!) ||
          !_casseOrdinaire(text, m.start) ||
          _motDeSoin(mot) ||
          _sigleDeSoin(mot) ||
          _etiquettes.contains(mot.toLowerCase()) &&
              _donnee.matchAsPrefix(text, m.end) != null ||
          _adjectifDeSoin.matchAsPrefix(text, m.start) != null) {
        continue;
      }
      var fin = m.end;
      final suite = _motSuivant.matchAsPrefix(text, fin);
      if (suite != null) {
        final second = suite.group(1)!;
        if (_capitale(second) && !_motDeSoin(second) && !_sigleDeSoin(second)) {
          fin = suite.end;
        }
      }
      if (!suivi(text, fin) ||
          _communeEnFinDeLigne(text, text.substring(m.start, fin), fin)) {
        continue;
      }
      yield _entite(text, m.start, fin);
    }
  }

  /// P2-1199 : « L'IDE JOSIANE », « L'AIDE-SOIGNANTE MALIKA » : en capitales,
  /// le prénom derrière une fonction du soin partait en clair. Contrairement
  /// aux noms, un prénom se reconnaît : seul un prénom de l'Insee est lu.
  /// « LA FAMILLE » et les fonctions de direction ne sont pas ici.
  static final RegExp _fonctionEnCapitales = RegExp(
    '(?<![\\p{L}\\p{N}])(?:IDEC?|AIDE[-–]SOIGNANTE?|INFIRMI(?:ÈRE|ER)|ASH|AMP|AES'
    '|L[\'’]AS|[ÉE]DUCAT(?:RICE|EUR)|PSYCHOLOGUE)$_h+'
    "(\\p{Lu}{3,}(?:[-'’]\\p{Lu}{2,})*)(?![\\p{L}\\p{N}'’])",
    unicode: true,
  );

  /// Mots courants qui sont aussi des prénoms : derrière une fonction, ils
  /// restent lisibles (« L'INFIRMIÈRE CLAIRE ET PRÉCISE »). Liste écrite
  /// d'après la langue, avant la mesure. Un prénom de cette liste reste en
  /// clair. Sans accent.
  static final Set<String> _prenomsMotsCourants = ('aime aimee ami amie ange '
          'aube aurore avril mai juin rose violette iris jasmin lys lilas '
          'marguerite capucine olive prune pomme cerise clementine fleur '
          'flore pierre perle opale jade ambre rubis emeraude cristal blanche '
          'brune claire douce sage bien bon bonne beau belle franc franche '
          'fort forte grand grande petit petite juste libre noble pure '
          'parfait parfaite precieuse modeste constant constante prudence '
          'fidele desire desiree fortune heureux heureuse celeste royal '
          'reine roi prince princesse dame lune soleil etoile ciel mer marine '
          'ocean oceane paix joie victoire gloire clemence esperance espoir '
          'charite foi grace merci amour colombe merlin loup lion harmonie '
          'melodie garance vanille cannelle jour nuit matin soir midi vie '
          'france asie inde chine europe noel paques toussaint saint sainte')
      .split(' ')
      .toSet();

  /// Effectif minimal : sous ce seuil, la table de l'Insee porte trop de mots
  /// de la langue pour un texte en capitales.
  static const int _seuilEnCapitales = 100;

  static final PrenomsInsee _effectifs = PrenomsInsee.integre();

  static final RegExp _minusculeDansLaLigne = RegExp(r'\p{Ll}', unicode: true);

  static Iterable<DetectedEntity> _prenomDerriereFonction(String text) sync* {
    for (final m in _fonctionEnCapitales.allMatches(text)) {
      final mot = m.group(1)!;
      final plat = _sansAccent(mot.toLowerCase());
      if (_prenomsMotsCourants.contains(plat) ||
          PrenomInseeDetector.exclus.contains(plat) ||
          _motDeSoin(mot.toLowerCase()) ||
          NameDetector.estSigleExclu(mot) ||
          !mot.split(RegExp("[-'’]")).every((p) =>
              _effectifs.effectifs.effectif(normName(p)) >=
              _seuilEnCapitales)) {
        continue;
      }
      final debutLigne = text.lastIndexOf('\n', m.start) + 1;
      var finLigne = text.indexOf('\n', m.end);
      if (finLigne < 0) finLigne = text.length;
      if (_minusculeDansLaLigne
          .hasMatch(text.substring(debutLigne, finLigne))) {
        continue;
      }
      yield _entite(text, m.end - mot.length, m.end);
    }
  }

  /// « ECG », « HTA » : sigle connu, écrit en capitales.
  static bool _sigleDeSoin(String mot) =>
      mot == mot.toUpperCase() &&
      (mot.length <= 3 || NameDetector.estSigleExclu(mot));

  /// Adjectif qui est aussi un patronyme courant, devant un mot du soin.
  static final RegExp _adjectifDeSoin = RegExp(
    '(?:petite?|grande?|grosse?|bon|bonne|forte?|longue?)$_h+'
    '(?:d[ée]j(?:eun[eé]r?)?|passage|malaise|repas|saignement|creux|moment|'
    'probl[èe]me|souci|mot|appétit|lit|hématome|sieste|selle|toilette|'
    'douleur|fièvre)s?(?![\\p{L}])',
    caseSensitive: false,
    unicode: true,
  );

  /// P2-1200 : clés d'une donnée qui annoncent un nom de famille.
  static const String _cleDeNom =
      '(?:nom(?:_(?:de_)?(?:famille|usage|naissance))?|patronyme)';

  /// La valeur : entre guillemets, ou nue et à majuscule. Une valeur en
  /// minuscules sans guillemets est d'ordinaire un identifiant technique
  /// (« nom: nginx »).
  static const String _valeurDeDonnee = '(?:"([^"\\\\\\r\\n]{1,120})"|'
      "'([^'\\\\\\r\\n]{1,120})'|"
      "(\\p{Lu}[\\p{L}\\p{M}'’. -]{0,119}?))";

  /// YAML : la clé en tête de ligne, « : » collé, la valeur seule derrière.
  static final RegExp _yaml = RegExp(
    '^$_h*(?:-$_h+)?(["\']?)$_cleDeNom\\1:$_h+$_valeurDeDonnee'
    '$_h*(?:,$_h*)?(?:#[^\\r\\n]*)?\$',
    multiLine: true,
    unicode: true,
  );

  /// Une ligne « clé: valeur » : deux au moins font un document de données.
  static final RegExp _ligneDeDonnee = RegExp(
    '^$_h*(?:-$_h+)?[a-z_][a-z0-9_-]*:(?=$_h|\r?\$)',
    multiLine: true,
  );

  /// « nom: Quenelle » seul, sans retrait, sans tiret, sans guillemets et sans
  /// autre clé, reste ambigu : une ligne de prose, laissée lisible.
  static bool _enDonnee(String text, RegExpMatch m) =>
      m.group(4) == null ||
      !m.group(0)!.startsWith('nom') && !m.group(0)!.startsWith('patronyme') ||
      _ligneDeDonnee.allMatches(text).take(2).length > 1;

  /// Tableau associatif : « nom => X », « 'nom' => 'X' », « :nom => "X" ».
  static final RegExp _fleche = RegExp(
    '(?<![\\p{L}\\p{N}_.\\\$-])(["\']?)$_cleDeNom\\1$_h{0,20}=>$_h{0,20}'
    '$_valeurDeDonnee(?=$_h*(?:[,;)\\]}#\\r\\n]|\$))',
    unicode: true,
  );

  /// Logiciels et services qu'une configuration nomme, absents des listes de
  /// [LibelleChampDetector].
  static const Set<String> _logiciels = {
    'nginx', 'apache', 'postgres', 'postgresql', 'mysql', 'mariadb', 'redis', //
    'docker', 'excel', 'word', 'outlook', 'teams', 'windows', 'linux', //
    'firefox', 'chrome', 'slack', 'zoom', 'powerpoint', 'libreoffice', //
    'mongodb', 'kafka', 'grafana', 'jenkins', 'git', 'gitlab', 'github',
  };

  /// P2-1201 : [_cleDeNom] et ses écritures anglaises, valeur d'un attribut
  /// `name` ou d'un champ `champ`/`field`.
  static final RegExp _champDeNom = RegExp(
    '^(?:$_cleDeNom|(?:last|family)[_-]?name|surname)\$',
    caseSensitive: false,
  );

  /// Balise ouvrante ou objet sans imbrication : le bloc où la paire se lit.
  /// Bornés, pour que le coût reste linéaire sur une ouverture jamais fermée.
  static final RegExp _balise = RegExp(r'<[A-Za-z][^<>]{0,500}>');
  static final RegExp _objet = RegExp(r'\{[^{}]{0,500}\}');

  static final RegExp _attribut = RegExp(
    '(?<![\\w-])(name|value)$_h{0,5}=$_h{0,5}'
    '(?:"([^"<>\\r\\n]{1,120})"|\'([^\'<>\\r\\n]{1,120})\')',
    caseSensitive: false,
  );

  static final RegExp _membre = RegExp(
    '"(champ|field|valeur|value)"$_h{0,5}:$_h{0,5}'
    '"([^"\\\\<>\\r\\n]{1,120})"',
    caseSensitive: false,
  );

  /// P2-1201 : `<input name="nom" value="X">` et
  /// `{"champ": "nom", "valeur": "X"}`, dans les deux ordres. La valeur est
  /// jugée comme celle d'une donnée `<nom>…</nom>`.
  static Iterable<DetectedEntity> _derrierePaire(String text) sync* {
    for (final (bloc, paire) in [(_balise, _attribut), (_objet, _membre)]) {
      for (final b in bloc.allMatches(text)) {
        final contenu = b.group(0)!;
        var deNom = false;
        final valeurs = <(int, String)>[];
        for (final a in paire.allMatches(contenu)) {
          final cle = a.group(1)!.toLowerCase();
          final lu = a.group(2) ?? a.group(3)!;
          if (cle == 'name' || cle == 'champ' || cle == 'field') {
            deNom = deNom || _champDeNom.hasMatch(lu);
          } else {
            // La valeur finit juste avant son guillemet fermant.
            valeurs.add((b.start + a.end - 1 - lu.length, lu));
          }
        }
        if (!deNom) continue;
        for (final (debut, valeur) in valeurs) {
          yield* _commeDonnee(text, debut, valeur);
        }
      }
    }
  }

  /// Le nom de [valeur], écrite en [debut], lue comme `<nom>valeur</nom>`
  /// (liste fermée des noms de choses et de logiciels).
  static Iterable<DetectedEntity> _commeDonnee(
      String text, int debut, String valeur) sync* {
    if (_logiciels.contains(valeur.toLowerCase())) return;
    for (final e in const LibelleChampDetector().detect('<nom>$valeur</nom>')) {
      yield _entite(text, debut + e.start - 5, debut + e.end - 5);
    }
  }

  /// P2-1200 : le nom d'une donnée YAML ou d'un tableau associatif, jugé par
  /// [_commeDonnee].
  static Iterable<DetectedEntity> _derriereCle(String text) sync* {
    for (final forme in [_yaml, _fleche]) {
      for (final m in forme.allMatches(text)) {
        final valeur = m.group(2) ?? m.group(3) ?? m.group(4)!;
        if (forme == _yaml && !_enDonnee(text, m)) continue;
        // La valeur est le dernier texte de la correspondance qui l'égale.
        yield* _commeDonnee(
            text, m.start + m.group(0)!.lastIndexOf(valeur), valeur);
      }
    }
  }

  static final RegExp _motEntier =
      RegExp(r'(?<![\p{L}\p{N}])\p{L}[\p{L}\p{M}-]*', unicode: true);

  static bool _capitale(String mot) => mot[0] != mot[0].toLowerCase();

  /// P2-1725 : « Bonjour Zelgof, » qui ouvre un texte, la première ligne d’un
  /// courriel collé, laissait le nom en clair (199 sur 200 patronymes inventés,
  /// `agent/specs/P2-1716.md`). La virgule et la tête du texte bornent la forme.
  static final RegExp _bonjour = RegExp(
    '^\\s*(?:Bonjour|BONJOUR|Bonsoir|BONSOIR)$_h+'
    "((?:\\p{Lu}['’])?\\p{Lu}\\p{Ll}+(?:-\\p{Lu}\\p{Ll}+)*)(?=$_h*,)",
    unicode: true,
  );

  /// Ceux qu’on salue sans les nommer, et qu’aucune autre liste n’écarte :
  /// titres, groupes, fonctions, lieux de travail, fêtes. En minuscules sans
  /// accent.
  static const Set<String> _saluesSansNom = {
    'madame', 'monsieur', 'mesdames', 'messieurs', 'mademoiselle', 'maitre', //
    'docteur', 'professeur', 'cher', 'chers', 'chere', 'cheres', 'tous', //
    'toutes', 'toi', 'vous', 'monde', 'collegues', 'famille', 'maman', //
    'papa', 'parents', 'amis', 'voisins', 'stagiaires', 'nouveaux', //
    'bienvenue', 'merci', 'salut', 'bonjour', 'bonsoir', 'voici', //
    'equipe', 'accueil', 'direction', 'secretariat', 'comptabilite', //
    'cuisine', 'infirmerie', 'animation', 'entretien', 'lingerie', //
    'administration', 'coordination', 'pharmacie', 'standard', 'astreinte', //
    'planning', 'qualite', 'formation', 'maintenance', 'service', //
    'cadre', 'infirmiere', 'animatrice', 'educateurs', 'soignants', //
    'benevoles', 'residents', 'patients', 'president', 'directeur', //
    'directrice', 'noel', 'paques', //
    // Jours, mois.
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
    'septembre', 'octobre', 'novembre', 'decembre', //
    // Sigles du soin et du médico-social écrits avec une seule capitale.
    'samu', 'ehpad', 'urgences', 'esat', 'samsah', 'savs', 'mas', 'fam', //
    'ime', 'cmp', 'csapa', 'ssiad', 'had', 'usld', 'ide', 'asg', 'ash', //
    'cse', 'rh', 'itep', 'sessad', 'ssr', 'smr', //
    // Étiquettes et lieux.
    'objet', 'date', 'nom', 'prenom', 'adresse', 'telephone', 'tel', //
    'finess', 'iban', 'siret', 'ipp', 'courriel', 'motif', 'reference', //
    'urgent', 'rappel', 'info', 'note', 'suite', 'reponse', 'internat', //
    'creche', 'ecole', 'college', 'lycee', //
  };

  /// La salutation qui ouvre [text] nomme-t-elle quelqu’un ?
  static DetectedEntity? _derriereBonjour(String text) {
    final m = _bonjour.matchAsPrefix(text);
    if (m == null) return null;
    final mot = m.group(1)!;
    final cle = _sansAccent(mot.toLowerCase());
    // « Roux » et « Blanc » : très portés, et pourtant aussi un mot ou une
    // commune, masqués quand même (comme P2-1721).
    if (cle != 'roux' &&
        cle != 'blanc' &&
        (_ecarte(mot) ||
            _saluesSansNom.contains(cle) ||
            estMotCourant(cle) ||
            nomsCommunsSujet.contains(mot.toLowerCase()) ||
            _communes.contains(cle.toUpperCase().replaceAll('-', ' ')))) {
      return null;
    }
    // Confiance 0,6 : un mot pris à tort n’est pas appris par le dossier.
    return _entite(text, m.end - mot.length, m.end);
  }

  /// P2-1726 : « Zelgof née Tulvec », « Zelgof ép. Tulvec », « Zelgof veuve
  /// Tulvec » sans civilité : seul le second nom était masqué (149 sur 200,
  /// `agent/specs/P2-1715.md`). Le mot qui précède est un nom si un mot à
  /// capitale suit la tournure : « née à Lyon », « Unité ép. » restent lisibles.
  static final RegExp _devantSecondNom = RegExp(
    "(?<![\\p{L}\\p{N}'’-])"
    "((?:\\p{Lu}['’])?\\p{Lu}(?:\\p{Ll}+|\\p{Lu}+)(?:-\\p{Lu}(?:\\p{Ll}+|\\p{Lu}+))*)"
    '$_h+(?:née|Née|NÉE|[éÉ]p\\.|ÉP\\.|veuve|Veuve|VEUVE)$_h+'
    "(?=((?:\\p{Lu}['’])?\\p{Lu}[\\p{L}'’-]+))",
    unicode: true,
  );

  /// Ce qui précède « née » ou « veuve » sans être un nom, et qu'aucune autre
  /// liste n'écarte : verbes d'une consigne, parenté, personnes sans les
  /// nommer, jours et mois. En minuscules sans accent.
  static final Set<String> _pasDevantSecondNom = ('appeler appelez rappeler '
          'rappelez contacter contactez prevenir prevenez voir informer joindre '
          'recevoir revoir accueillir saluer convoquer inviter relancer aviser '
          'visiter confirmer signaler accompagner vu vue recu recue appele '
          'contacte prevenu rencontre rencontree merci bonjour bonsoir salut '
          'madame monsieur mademoiselle cher chere fille fils soeur mere pere '
          'tante oncle niece cousine enfant epouse femme dame personne voisine '
          'amie patiente residente usagere beneficiaire jeune grande pauvre '
          'pas aussi alors puis ensuite enfin hier demain ici '
          'elle courrier aide bilan nouvelle jumelle ainee demande rappel appel '
          'prise deces presente orientee admise hopital clinique prenom '
          'mention note admr cesf mjpm ssiad ehpad mdph ccas usld pasa '
          'nourrisson pensionnaire requerante defunte compagne mariee acte '
          'extrait livret carte copie preuve identification attention urgent '
          'prefecture creche ecole noel paques toussaint filiation profil '
          'denomination qualite sexe lieu usage alias libelle '
          'lundi mardi mercredi jeudi vendredi samedi dimanche janvier fevrier '
          'mars avril mai juin juillet aout septembre octobre novembre decembre')
      .split(' ')
      .toSet();

  /// Parmi quarante patronymes très portés, ceux qui sont aussi une commune.
  static const Set<String> _patronymesAussiCommunes = {
    'bernard', 'robert', 'roux', 'bonnet', 'fontaine', 'blanc', 'guerin', //
    'boyer', 'francois',
  };

  static Iterable<DetectedEntity> _nomDevantSecondNom(String text) sync* {
    for (final m in _devantSecondNom.allMatches(text)) {
      final mot = m.group(1)!;
      final cle = _sansAccent(mot.toLowerCase());
      final suivant = m.group(2)!;
      final cleSuivant = _sansAccent(suivant.toLowerCase());
      // Un sigle court tout en capitales (« IDE ») n'est pas lu.
      if (mot.length < 3 ||
          (mot == mot.toUpperCase() && mot.length < 4) ||
          _ecarte(mot) ||
          _pasDevantSecondNom.contains(cle) ||
          _portentUneLettre.contains(mot.toLowerCase()) ||
          NameDetector.estGrammatical(mot) ||
          NameDetector.estSigleExclu(mot.toUpperCase()) ||
          _pasDesPersonnes.contains(mot.toLowerCase()) ||
          estMotCourant(cle) ||
          nomsCommunsSujet.contains(mot.toLowerCase()) ||
          // Après « née », un jour ou un mois n'est pas un nom.
          _pasDevantSecondNom.contains(cleSuivant) ||
          _ecarte(suivant) && suivant != 'Le' && suivant != 'La') {
        continue;
      }
      // « Besançon née … » n'est pas une personne ; les patronymes très portés
      // qui sont aussi des communes le restent.
      if (!_patronymesAussiCommunes.contains(cle) &&
          _communes.contains(cle.toUpperCase().replaceAll('-', ' '))) {
        continue;
      }
      // Confiance 0,6 : un mot pris à tort n'est pas appris par le dossier.
      yield _entite(text, m.start, m.start + mot.length);
    }
  }

  @override
  List<DetectedEntity> detect(String text) {
    final sortie = <DetectedEntity>[
      if (_derriereBonjour(text) case final salue?) salue,
  }

      ..._nomDevantSecondNom(text),
      ..._derriereChambre(text),
      ..._derriereCle(text),
      ..._derrierePaire(text),
      ..._prenomDerriereFonction(text),
    ];
    // P2-1041 : un nom complet derrière un rôle, entre deux virgules ou après
    // un horodatage de conversation.
    final champs = [
      for (final role in _derriereRole.allMatches(text))
        _champComplet.matchAsPrefix(text, role.end),
      ..._entreVirgules.allMatches(text),
      ..._horodatage.allMatches(text),
    ];
    for (final m in champs.nonNulls) {
      final valeur = m.group(1)!;
      // Le nom ferme le motif : seul lui est masqué.
      if (_personne(valeur)) {
        sortie.add(_entite(text, m.end - valeur.length, m.end));
      }
    }
    // P2-1208 : le patronyme est aussi repris seul dans le reste du texte, tel
    // quel ou tout en capitales.
    final repris = <String>{};
    final dejaPris = <int>{};
    for (final m in _nomPuisInitiale.allMatches(text)) {
      final valeur = m.group(1)!;
      if (_nomDevantInitiale(valeur)) {
        sortie.add(_entite(text, m.end - valeur.length, m.end));
        if (NameDetector.patronymeDevantInitiale(valeur) case final nom?) {
          repris
            ..add(nom)
            ..add(nom.toUpperCase());
          dejaPris.add(m.end - valeur.length);
        }
      }
    }
    if (repris.isNotEmpty) {
      for (final m in _motEntier.allMatches(text)) {
        if (repris.contains(m.group(0)) && !dejaPris.contains(m.start)) {
          sortie.add(_entite(text, m.start, m.end));
        }
      }
    }
    for (final intro in _introducteur.allMatches(text)) {
      final represente = intro.group(1) != null;
      var m = _aInitiale.matchAsPrefix(text, intro.end);
      if (m != null) {
        final devant = m.group(1);
        if ([devant, m.group(2)].whereType<String>().any(_ecarte) ||
            (!represente && devant != null && !_estPrenom(devant))) {
          continue;
        }
      } else {
        if (!represente) continue;
        m = _nomSimple.matchAsPrefix(text, intro.end);
        if (m == null) continue;
        final mots = m.group(0)!.split(_blancs);
        if (mots.any(_ecarte) || (mots.length == 1 && _sigle(mots.first))) {
          continue;
        }
      }
      sortie.add(_entite(text, m.start, m.end));
    }
    return sortie;
  }

  static DetectedEntity _entite(String text, int debut, int fin) =>
      DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.6,
      );
}
