import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart'
    show FirstNameFrequencies, normName;

import '../prolongation_particule.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'homonymes_patronymes.dart';
import 'etablissement_keywords.dart';
import 'french_first_names.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';
import 'noms_communs_sujet.dart';
import 'verbes_conjugues.dart';

/// Option `prenomsInsee` de `Ecluse.redact` (P2-149) : les effectifs de
/// l'INSEE et le seuil au-dessous duquel un mot n'est pas pris pour un prénom.
///
/// **Actif par défaut** (décision 132 du mainteneur, P2-615) : sans cette
/// option, `Ecluse.redact`, `Ecluse.detect` et `Apercu.propose` utilisent
/// [PrenomsInsee.integre] (table compilée, seuil 20). Pour le **désactiver**,
/// passer [PrenomsInsee.desactive] ; pour d'autres effectifs ou un autre
/// seuil, passer `PrenomsInsee(effectifs, seuil: …)`.
final class PrenomsInsee {
  /// [effectifs] doit être chargé (sinon [StateError] à l'appel de
  /// `Ecluse.redact`).
  const PrenomsInsee(FirstNameFrequencies this._effectifs,
      {this.seuil = seuilParDefaut})
      : actif = true;

  const PrenomsInsee._desactive()
      : _effectifs = null,
        seuil = seuilParDefaut,
        actif = false;

  /// Effectifs compilés dans le code (P2-615) : prénoms d'effectif cumulé au
  /// moins égal à [seuil] (20 par défaut), sans asset, sans disque, sans
  /// application. [seuil] inférieur à 20 est refusé ([ArgumentError]) : la
  /// table ne contient pas les prénoms plus rares, et un seuil plus bas
  /// ferait croire à une couverture qu'elle n'a pas.
  factory PrenomsInsee.integre({int seuil = seuilParDefaut}) {
    if (seuil < FirstNameFrequencies.seuilIntegre) {
      throw ArgumentError.value(
          seuil,
          'seuil',
          'la table intégrée ne contient que les prénoms d\'effectif '
              '>= ${FirstNameFrequencies.seuilIntegre}');
    }
    return PrenomsInsee(_integres, seuil: seuil);
  }

  static final FirstNameFrequencies _integres = FirstNameFrequencies.integre();

  /// Désactive la détection par les prénoms de l'INSEE : la sortie est celle
  /// d'avant P2-615 (la liste écrite à la main seule).
  static const PrenomsInsee desactive = PrenomsInsee._desactive();

  /// Faux pour [desactive].
  final bool actif;

  final FirstNameFrequencies? _effectifs;

  /// Les effectifs ; [StateError] pour [desactive].
  FirstNameFrequencies get effectifs =>
      _effectifs ??
      (throw StateError('PrenomsInsee.desactive n\'a pas d\'effectifs.'));

  /// Effectif cumulé minimal (naissances depuis 1900).
  final int seuil;

  /// Choisi sur mesure (P2-149, `agent/specs/P2-148.md` § 6) : sur la prose
  /// du dépôt, 20 est le plus petit seuil qui écarte les mots courants
  /// observés (« Idem », 10 naissances) ; à 100, de vrais prénoms rares
  /// (« Łukasz », 90) repartaient en clair.
  static const int seuilParDefaut = 20;

  bool _retenu(String nomNormalise) =>
      effectifs.effectif(nomNormalise) >= seuil;
}

/// Prénom du fichier des prénoms de l'INSEE suivi d'un patronyme (P2-149).
///
/// Pourquoi : la liste écrite à la main ([frenchFirstNames]) ne connaît pas
/// « Souleymane » ni « Yaroslav » ; un tel prénom suivi d'un patronyme partait
/// en clair (dernier angle mort des noms du corpus adversarial, spec
/// `agent/specs/P2-148.md`). Le fichier de l'INSEE est une source
/// **indépendante du corpus** : l'ajouter ne revient pas à recopier les
/// valeurs du test.
///
/// Règle volontairement étroite, en casse ordinaire seulement :
/// - un mot en casse de titre (« Oleksandr ») que [estPrenom] reconnaît et que
///   la liste écrite à la main ne connaît pas (celle-ci est déjà traitée par
///   `NameDetector`, ce détecteur ne change rien pour elle) ;
/// - immédiatement suivi d'un patronyme en casse de titre ou en capitales
///   (« Guimard », « GUIMARD »), qui n'est ni un mot outil, ni un mot-clé
///   d'établissement, ni un mot en « -é » de la liste fermée [motsEnE] / [formesEnE] ;
/// - l'ordre « Nom Prénom » seulement quand le nom est en capitales
///   (« ALLARD Solène », P2-878) : la liste de l'INSEE contient des mots
///   courants, une règle plus large les masquerait ;
/// - un prénom **seul** n'est masqué que hors début de phrase, et hors mois,
///   jours, fêtes et mots courants (P2-1009, voir [_prenomsSeuls]).
///
/// Confiance 0,6, comme l'appariement prénom + nom de `NameDetector`.
///
/// Pur : [estPrenom] reçoit un mot normalisé par `normName` (capitales, sans
/// accents) et répond sans effet de bord.
final class PrenomInseeDetector implements EntityDetector {
  PrenomInseeDetector(PrenomsInsee prenoms)
      : estPrenom = prenoms._retenu,
        _prenoms = prenoms {
    if (!prenoms.actif || !prenoms.effectifs.isLoaded) {
      throw StateError('PrenomInseeDetector : effectifs des prénoms non '
          'chargés (appeler FirstNameFrequencies.load() avant).');
    }
  }

  /// Vrai si le mot normalisé est un prénom retenu (effectif ≥ seuil).
  final bool Function(String nomNormalise) estPrenom;

  final PrenomsInsee _prenoms;

  FirstNameFrequencies get _effectifs => _prenoms.effectifs;

  @override
  EntityType get type => EntityType.nom;

  static const String _majuscule =
      'A-ZÀ-ÖØ-ÞĀĂĄĆĈĊČĎĐĒĔĖĘĚĜĞĠĢĤĦĨĪĬĮİĲĴĶĹĻĽĿŁŃŅŇŊŌŎŐŒŔŖŘŚŜŞŠŢŤŦŨŪŬŮŰŲŴŶŸŹŻŽ';
  static const String _minuscule = 'a-zß-öø-ÿā-ž';

  /// Prénom en casse de titre, composé admis (« Mei-Ling »), puis espaces
  /// horizontaux, puis patronyme en casse de titre ou en capitales. Le
  /// patronyme est lu en avance (`(?=…)`) : seul le prénom est consommé, pour
  /// qu'un mot rejeté (« Contacter ») ne masque pas la paire qui le suit
  /// (« Oleksandr Guimard »).
  static final RegExp _motif = RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
      '([$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)?)'
      '(?=([ \\t\\u00A0]+)'
      '((?:$_elisionDeNom)?'
      '[$_majuscule](?:[$_minuscule]+(?:[\'’-][$_majuscule]?[$_minuscule]+)*'
      '|[$_majuscule]+(?:[\'’-][$_majuscule]+)*))'
      '(?![\\w$_minuscule$_majuscule]))');

  /// « M’ » ou « N’ » devant une **consonne** (P2-1586) : « N’Zorel »,
  /// « M'BAREK ». En français, « me » et « ne » ne s'élident que devant une
  /// voyelle ou un h (« M’appelle », « N’hésite ») : devant une consonne ce
  /// n'est pas un pronom. Devant une voyelle les deux se confondent, et rien
  /// n'est ajouté. « M’Sieur » et « M’Dame », du parlé, restent lisibles.
  static const String _elisionDeNom = '[MN][\'’](?=[BCDFGJ-NP-TVWXZÇ])'
      '(?!(?:[Ss][Ii][Ee][Uu][Rr]|[Dd][Aa][Mm][Ee]|'
      '[Dd][Ee][Mm][Oo][Ii][Ss][Ee][Ll][Ll][Ee])[Ss]?(?![$_minuscule$_majuscule]))';

  /// « NOM Prénom » (P2-878) : le nom en capitales, composé ou précédé de ses
  /// particules (« LE GALL »), puis le prénom en casse de titre. Ni virgule ni
  /// saut de ligne entre les deux. Comme pour [_motif], seul le nom est
  /// consommé.
  static final RegExp _motifNomPrenom =
      RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
          '((?:(?:LE|LA|DE|DU|DES|VAN|VON|EL|BEN)[ \\t\\u00A0]+){0,2}'
          '[$_majuscule]+(?:[\'’-][$_majuscule]+)*)'
          '(?=([ \\t\\u00A0]+)'
          '([$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)?)'
          '(?![\\w$_minuscule$_majuscule\'’-]))');

  /// « Prénom LE NOM » (P2-938) : « Tymea LE MALVAUX » partait en clair
  /// (200 / 200), [_motif] n'admettant qu'un mot derrière le prénom. L'article
  /// « Le » ou « La », à capitale, puis un patronyme en casse de titre ou en
  /// capitales. « de la », « du » ne sont pas traités ici. Comme pour [_motif],
  /// seul le prénom est consommé.
  static final RegExp _motifArticle =
      RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
          '([$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)?)'
          '(?=([ \\t\\u00A0\\u202F]+(LE|Le|LA|La)[ \\t\\u00A0\\u202F]+)'
          '((?:[$_majuscule]{2,}|[$_majuscule][$_minuscule]+)'
          '(?:[\'’-](?:[$_majuscule]+|[$_majuscule]?[$_minuscule]+))*)'
          '(?![\\w$_minuscule$_majuscule]))');

  /// « Prénom de NOM » (P2-959) : « Tymea de MALVAUX » partait en clair. La
  /// particule « de », « du », « de la » ou « van », puis un patronyme **en
  /// capitales** : en casse de titre, « Tymea de Vesoul » ne se distingue pas
  /// d'une commune, et reste en clair. « DE LA » tout en capitales n'est pas lu
  /// non plus (« DE LA CHAPELLE », une commune autant qu'un nom). Comme pour
  /// [_motif], seul le prénom est consommé.
  static final RegExp _motifParticule = RegExp(
      '(?<![\\w$_minuscule$_majuscule\'’-])'
      '([$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)?)'
      '(?=([ \\t\\u00A0\\u202F]+'
      '(?:(?:de|De)[ \\t\\u00A0\\u202F]+(?:la|La)|de|De|DE|du|Du|DU|van|Van|VAN)'
      '[ \\t\\u00A0\\u202F]+)'
      '((?:[$_majuscule]{2,}|[$_majuscule][\'’][$_majuscule]{2,})'
      '(?:[\'’-][$_majuscule]+)*)'
      '(?![\\w$_minuscule$_majuscule]))');

  /// « Prénom van NOM » (P2-1048) : « van », « van der », « von », « di » ou
  /// « el », en minuscules, en titre ou en capitales, puis un patronyme en
  /// casse de titre ou en capitales. « Claire VON Malvaux » laissait le
  /// patronyme en clair. Ces particules ne sont pas des mots français : la
  /// casse de titre est lue, contrairement à « de ».
  static final RegExp _motifParticuleEtrangere =
      RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
          '([$_majuscule](?:[$_minuscule]+|[$_majuscule]+)'
          '(?:-[$_majuscule](?:[$_minuscule]+|[$_majuscule]+))?)'
          '(?=([ \\t\\u00A0\\u202F]+'
          '(?:(?:van|Van|VAN)(?:[ \\t\\u00A0\\u202F]+(?:der|Der|DER))?'
          '|von|Von|VON|di|Di|DI|el|El|EL)'
          '[ \\t\\u00A0\\u202F]+)'
          '((?:[$_majuscule]{2,}|[$_majuscule][$_minuscule]+)'
          '(?:[\'’-](?:[$_majuscule]+|[$_majuscule]?[$_minuscule]+))*)'
          '(?![\\w$_minuscule$_majuscule]))');

  /// Mots courants du fichier des prénoms qui n'ouvrent pas « Prénom de NOM »
  /// (P2-959) : « Salle de BAIN », « Santé DU RESIDENT », « Devis DE TRAVAUX »
  /// devenaient un nom, sans aucune personne. Mots de la langue (lieux, actes,
  /// étiquettes, temps), portés par moins de 1 200 naissances comme prénom ;
  /// « France » ou « Grâce », prénoms fréquents, n'y sont pas. Ce filtre ne
  /// touche que la particule : le mot reste traité comme avant ailleurs.
  /// Minuscules sans accents.
  static const Set<String> _pasUnPrenomDevantParticule = {
    'acacia', 'agit', 'alias', 'ami', 'amie', 'amour', 'ascension', //
    'assomption', 'aura', 'automne', 'avril', 'bel', 'belle', 'cadet', //
    'ciel', 'clair', 'colline', 'court', 'dev', 'devis', 'dine', 'elle', //
    'epiphanie', 'iban', 'ide', 'janvier', 'justice', 'kine', 'liberte', //
    'magnolia', 'mai', 'maman', 'mamy', 'mari', 'mars', 'matine', 'mimosa', //
    'papa', 'paris', 'patient', 'premier', 'rabat', 'ramadan', 'saint', //
    'sainte', 'sait', 'salle', 'sante', 'saule', 'severe', 'son', 'the', //
  };

  /// Ce qui suit la particule et nomme un service, un lieu, un temps, un sigle
  /// ou un acte plutôt qu'une personne (P2-959). Plusieurs sont aussi des
  /// patronymes (« PAVILLON », « CUISINE ») : ils restent en clair derrière une
  /// particule, comme avant cette règle. Minuscules sans accents.
  static const Set<String> _pasUnNomApresParticule = {
    // Services.
    'addictologie', 'administration', 'alzheimer', 'anesthesie', //
    'cardiologie', 'chirurgie', 'comptabilite', 'dermatologie', //
    'direction', 'geriatrie', 'gerontologie', 'intendance', 'lingerie', //
    'maternite', 'medecine', 'nephrologie', 'neurologie', 'oncologie', //
    'ophtalmologie', 'pediatrie', 'pneumologie', 'psychiatrie', //
    'radiologie', 'reanimation', 'reeducation', 'restauration', //
    'rhumatologie', 'secretariat', 'urologie', //
    // Lieux.
    'antenne', 'atelier', 'bain', 'bureau', 'cantine', 'centre', 'chambre', //
    'clinique', 'college', 'creche', 'cuisine', 'foyer', 'garage', //
    'gymnase', 'hopital', 'infirmerie', 'jardin', 'laboratoire', 'lycee', //
    'mairie', 'office', 'parking', 'pavillon', 'pharmacie', 'refectoire', //
    'residence', 'salle', 'salon', 'self', 'vestiaire', //
    // Temps, planning et congés (jours et moments lus par ailleurs).
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
    'septembre', 'octobre', 'novembre', 'decembre', 'astreinte', 'conge', //
    'conges', 'delegation', 'formation', 'garde', 'maladie', 'permanence', //
    'recuperation', 'repos', 'vacances', 'pause', 'sieste', 'reunion', //
    // Actes, objets et états du soin et de l'administration.
    'chauffage', 'commande', 'controle', 'lessive', 'linge', 'materiel', //
    'psychomotricite', 'resident', 'residente', 'soins', 'stockage', //
    'traitement', 'transport', 'travaux', 'vaisselle', //
    // Sigles.
    'codir', 'copil', 'pasa', //
  };

  /// Communes du référentiel, article initial retiré (« ROCHELLE ») : derrière
  /// une particule, « Tymea de VESOUL » n'est pas un nom. Coût mesuré : les
  /// patronymes homographes d'une commune (« BERNARD », « ROUX ») portent
  /// 9,4 % des naissances du fichier de l'INSEE et restent en clair ici.
  static final Set<String> _communes = {
    for (final liste in communesParDepartement.values)
      for (final commune in liste.split('\n'))
        if (commune.isNotEmpty) commune,
  };

  /// « NOM ÉTIQUETTE Prénom » (P2-939) : « ALLARD ALLERGIES Solène » laissait
  /// le patronyme en clair (200 / 200), [_motifNomPrenom] prenant l'étiquette
  /// pour le nom. Même groupe de nom que lui, puis deux ou trois mots lus en
  /// avance : une ou deux étiquettes et le prénom, triés par [_nomEtiquette].
  /// Seul le nom est consommé.
  static final RegExp _motifNomEtiquette =
      RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
          '((?:(?:LE|LA|DE|DU|DES|VAN|VON|EL|BEN)[ \\t\\u00A0\\u202F]+){0,2}'
          '[$_majuscule]+(?:[\'’-][$_majuscule]+)*)'
          '(?![\\w$_minuscule\'’-])'
          '(?=((?:[ \\t\\u00A0\\u202F]+'
          '[$_majuscule$_minuscule]+(?:-[$_majuscule$_minuscule]+)*){2,3})'
          '(?![\\w\'’]))');

  static final RegExp _mot = RegExp(r'[^ \t\u00A0\u202F]+');

  /// Étiquettes qui désignent une personne (P2-939) : déjà dans [pasUnNom], où
  /// elles ne sont pas un NOM ; devant un prénom rare, c'est le prénom qui
  /// partait en clair (« PATIENTE Solène », 157 / 200). Les sigles de
  /// [pasUnNom] n'en sont pas. En minuscules.
  static const Set<String> _etiquettesDePersonne = {
    'nom', 'noms', 'prénoms', 'patiente', 'résident', 'résidente', 'usager', //
    'usagère', 'salarié', 'salariée', 'agent', 'enfant', 'contact', //
    'contacter', 'objet', 'date', 'réf', 'service', 'urgent', 'urgente', //
    'important', 'attention', 'nb', 'ps', 'madame', 'mme', 'mlle', 'dr', //
    'pr', 'appeler', 'visite', 'époux', 'épouse', 'tuteur', 'référent', //
    'référente', 'infirmier', 'infirmière',
  };

  static bool _estEtiquette(String mot) {
    final bas = mot.toLowerCase();
    return etiquettesDeDonnee.contains(bas) ||
        _etiquettesDePersonne.contains(bas) ||
        _etiquettesCapitales.contains(_plie(mot));
  }

  /// Sigles du soin et du social écartés derrière « LE » / « LA » seulement,
  /// en plus de [pasUnNom] et [etiquettesDeDonnee]. Principe 0, vérifié sur
  /// `patronymes_effectifs.tsv.gz` (naissances 1891-2000) : aucun n'y est un
  /// patronyme. « PASA », « ARS », « MAIA », « MSA » en sont : ils restent
  /// masqués, à tort.
  static const Set<String> _siglesApresArticle = {
    'aemo', 'caarud', 'cada', 'ccapex', 'cdas', 'clic', 'clsm', //
    'cme', 'cra', 'crt', 'csirmt', 'cssct', 'cdu', 'clud', 'dssi', 'elsa', //
    'emasp', 'emg', 'empp', 'emsp', 'essd', 'gem', 'iem', 'ifas', 'lhss', //
    'mdsi', 'mjpm', 'opco', 'pui', 'rsa', 'siao', 'sipad', 'uapa', //
    'ugecam', 'uhcd', 'umg', 'upg', 'usp',
  };

  /// Moments qui suivent un article sans être un patronyme (« Tymea LE LUNDI »).
  static const Set<String> _momentsApresArticle = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'matin', 'soir', 'midi',
  };

  /// Sigles et mots d'étiquette en capitales qui ne sont pas un NOM devant un
  /// prénom (« CHU Nancy », « PRÉNOM Josiane »), P2-878. Principe 0 : aucun
  /// n'est un patronyme du fichier de l'INSEE (« IDE », « ARS », « MAS » le
  /// sont : devant un prénom, ils restent masqués, à tort). En minuscules.
  static const Set<String> pasUnNom = {
    'chr', 'chs', 'chru', 'chg', 'ehpad', 'usld', 'ssr', 'smr', 'had', //
    'ssiad', 'spasad', 'ccas', 'cias', 'cpam', 'caf', 'mdph', 'mda', 'pmi', //
    'ase', 'apa', 'aah', 'pch', 'ash', 'aes', 'drh', 'dsi', 'daf', 'dga', //
    'rh', 'cse', 'chsct', 'cgt', 'cfdt', 'rgpd', 'cnil', 'cnam', 'urssaf', //
    'carsat', 'anfh', 'fhf', 'fehap', 'unapei', 'adapei', 'apei', 'esat', //
    'ime', 'impro', 'itep', 'sessad', 'savs', 'samsah', 'mecs', 'camsp', //
    'cmpp', 'cmp', 'cattp', 'hdj', 'uhr', 'ucc', 'usip', 'umd', 'samu', //
    'smur', 'irm', 'ecg', 'eeg', 'ivg', 'hta', 'avc', 'bpco', 'vih', 'etp', //
    'dpi', 'dmp', 'ins', 'nir', 'rpps', 'adeli', 'finess', 'siren', 'iban', //
    'tva', 'cdi', 'cdd', 'cv', 'pv', 'ag', 'ca', 'cr', 'epsm', 'essms', //
    'sarl', 'sci', 'gcs', 'ght', 'cpts', 'msp', 'ansm', 'insee', 'sncf', //
    'tgv', 'edf', 'nom', 'noms', 'prénoms', 'patiente', 'résident', //
    'résidente', 'usager', 'usagère', 'salarié', 'salariée', 'agent', //
    'enfant', 'contact', 'contacter', 'objet', 'date', 'réf', 'service', //
    'urgent', 'urgente', 'important', 'attention', 'nb', 'ps', 'madame', //
    'mme', 'mlle', 'dr', 'pr', 'appeler', 'visite', 'époux', 'épouse', //
    'tuteur', 'référent', 'référente', 'infirmier', 'infirmière', //
  };

  /// Étiquettes de formulaire et titres en capitales (P2-929) : devant un
  /// prénom, seul le **prénom** est masqué (« ALLERGIES [NOM_1] »). Principe 0,
  /// vérifié sur le fichier des noms de l'INSEE (naissances 1891-2000) : aucune
  /// forme, avec ou sans accent, n'est un patronyme. « TEL », « MÈRE »,
  /// « DOCTEUR » ou « CHAMBRE » en sont : ils restent masqués, à tort.
  /// En minuscules.
  static const Set<String> etiquettesDeDonnee = {
    'allergies', 'allergie', 'motif', 'motifs', 'traitement', 'traitements', //
    'diagnostic', 'diagnostics', 'ordonnance', 'antécédents', 'antecedents', //
    'observations', 'observation', 'transmissions', 'conclusion', //
    'synthèse', 'synthese', 'certificat', 'adresse', 'téléphone', //
    'telephone', 'portable', 'fax', 'courriel', 'email', 'lit', 'poids', //
    'sortie', 'admission', 'hospitalisation', 'prescripteur', 'mutuelle', //
    'profession', 'régime', 'regime', 'surveillance', 'consignes', //
    'planning', 'réunion', 'reunion', 'nuit', 'référente', 'referente', //
    'psychologue', 'signature', 'aidant', 'aidante', 'bénéficiaire', //
    'beneficiaire', 'demandeur', 'demandeuse', 'curatrice', 'curateur', //
    'intervenant', 'intervenante', 'secrétaire', 'secretaire', 'directrice', //
    'directeur', 'assistante', 'assistant', 'conjoint', 'conjointe', 'aide', //
    'soignante', 'soignant', 'éducatrice', 'educatrice', 'éducateur', //
    'educateur', 'ergothérapeute', 'ergotherapeute', 'kinésithérapeute', //
    'kinesitherapeute', 'orthophoniste', 'psychomotricienne', //
    'diététicienne', 'dieteticienne', 'neuropsychologue', 'psychiatre', //
    'gériatre', 'geriatre', 'pharmacien', 'sagefemme', 'stagiaire', //
    'apprenti', 'remplaçant', 'remplacant', 'remplaçante', 'remplacante', //
    'vacataire', 'bénévole', 'benevole', 'mandataire', 'accompagnant', //
    'accompagnante', 'animatrice', 'animateur', 'coordinatrice', //
    'coordinateur', 'adjoint', 'adjointe', 'responsable', 'encadrant', //
    'encadrante', 'rédacteur', 'redacteur', 'rédactrice', 'redactrice', //
    'destinataire', 'expéditeur', 'expediteur', 'auteur', 'signataire', //
    'représentant', 'representant', 'représentante', 'representante', //
    'titulaire', 'suppléant', 'suppleant', 'suppléante', 'suppleante', //
    'enfants', 'parents', 'concubin', 'concubine', 'tante', //
    'repas', 'action', 'secteur', 'bâtiment', 'batiment', 'étage', 'etage', //
    'unité', 'unite', 'pôle', 'pole', 'annexe', 'atelier', 'accueil', //
    'urgences', 'consultation', 'consultations', 'visites', 'horaires', //
    'horaire', 'document', 'documents', 'formulaire', 'questionnaire', //
    'évaluation', 'evaluation', 'inventaire', 'facture', 'reçu', 'recu', //
    'attestation', 'convocation', 'invitation', 'relevé', 'releve', 'suivi', //
    'programme', 'protocole', 'procédure', 'procedure', 'annonce', //
    'information', 'informations', //
    // Sigles du soin et du social.
    'ifsi', 'pcpe', 'uhsa', 'cdaph', 'csapa', 'caarud', 'chrs', //
    'fjt', 'spip', 'pjj', 'uemo', 'ditep', 'emas', 'esms', 'ehpa', 'puv', //
    'uvp', 'marpa', 'eeap', 'ies', 'esrp', 'ueros', 'dac', 'pta', //
  };

  /// Mots du fichier de l'INSEE jamais pris pour un prénom par ce détecteur :
  /// - les prénoms que P2-68 a déjà écartés de la liste écrite à la main parce
  ///   qu'ils sont aussi des mots courants (« Mario Kart », « Manuel
  ///   d'utilisation », « en Jan et en Jun ») : la même raison vaut ici ;
  /// - les particules de nom (« Van Der Berg ») : elles ouvrent un patronyme,
  ///   pas un prénom ;
  /// Formes en minuscules sans accents.
  static const Set<String> exclus = {
    'jan', 'jun', 'lou', 'said', 'manuel', 'mario', 'li', 'thi', //
    'van', 'von', 'der', 'den', 'del', 'della', 'ben', 'bin', 'bint', //
    'ibn', 'ter', 'ten', 'das', 'dos', 'des', 'les', //
  };

  /// Paires prénom + mot jamais prises pour un nom (P2-150, décision du
  /// mainteneur du 10 novembre) : des noms d'organisme ou d'objet dont le
  /// premier mot est aussi un vrai prénom. On exclut la **paire**, pas le
  /// prénom : « France Dupuis » reste masquée. Formes en minuscules sans
  /// accents.
  ///
  /// P2-415 (mesure P2-413, prose du dépôt, 10 faux positifs sur 25 détections
  /// nouvelles) : « Patient Stable » (état d'un patient, 3 fois) ; « Paris
  /// Cedex » (7 fois) et ses semblables relèvent de [patronymesExclus].
  static const Set<String> pairesExclues = {
    'renault master',
    'renault trafic',
    'renault kangoo',
    'renault clio',
    'france travail',
    'ange gardien',
    'patient stable',
  };

  /// Mots qui ne sont jamais un patronyme derrière un prénom du fichier de
  /// l'INSEE (P2-415) : « Cedex » ferme une adresse (« Paris Cedex », « Lyon
  /// Cedex » : « Paris » et « Lyon » sont au fichier des prénoms), nom d'une
  /// commune, jamais d'une personne. Comme les paires, ce filtre ne touche que
  /// l'option `prenomsInsee` ; « Paris Dupont » reste masqué. Minuscules sans
  /// accents.
  static const Set<String> patronymesExclus = {'cedex'};

  /// Mots d'étiquette de dossier qui sont aussi des prénoms du fichier de
  /// l'INSEE (« patient », 55 naissances) : devant un patronyme, seul le
  /// **patronyme** est masqué (« Patient [NOM_1] »), le mot d'étiquette reste
  /// lisible. Sans cela, l'option active par défaut (P2-615) masquait
  /// « Patient » avec le nom. Minuscules sans accents.
  static const Set<String> motsEtiquette = {
    // Logiciels, prénoms très rares à l'INSEE : « Livraison Excel prévue ».
    'excel', 'osiris', 'pix', 'oracle', 'zoom', 'siri',
    'patient',
  };

  /// Participes, adjectifs et noms communs en « -é » qu'un prénom du fichier
  /// de l'INSEE peut précéder (« Solène Hospitalisée », « France Université ») :
  /// eux seuls ne sont pas pris pour un patronyme (P2-877). La règle d'avant
  /// écartait **toute** terminaison en « é, és, ée, ées », et « Solène Dupré »
  /// partait en clair.
  ///
  /// Principe 0 : aucune forme de ces mots n'est un patronyme du fichier de
  /// l'INSEE, quel que soit son nombre de naissances (« Marié », « Levé »,
  /// « Arrivé », « Santé » n'y sont donc pas, et restent masqués derrière un
  /// prénom, à tort quand ce sont des mots d'usage). Un mot absent de la liste
  /// est masqué : on préfère masquer en trop. Liste écrite d'après la langue,
  /// au masculin singulier ; le féminin et le pluriel en sont déduits.
  /// Minuscules.
  static const Set<String> motsEnE = {
    'accompagné', 'adressé', 'agité', 'aidé', 'alimenté', 'alité', //
    'amélioré', 'angoissé', 'appareillé', 'autonomisé', 'blessé', //
    'confirmé', 'consulté', 'contacté', 'convoqué', 'décédé', //
    'décompensé', 'déprimé', 'désorienté', 'diagnostiqué', 'dirigé', //
    'hébergé', 'hospitalisé', 'hydraté', 'immobilisé', 'installé', //
    'isolé', 'médiqué', 'mobilisé', 'muté', 'opéré', 'opposé', 'orienté', //
    'perfusé', 'positionné', 'rassuré', 'rééduqué', 'refusé', //
    'réhospitalisé', 'rentré', 'sédaté', 'signalé', 'sondé', 'stabilisé', //
    'transféré', 'traité', 'transporté', 'vacciné', 'ventilé', 'amputé', //
    'assisté', 'attristé', 'cicatrisé', 'confiné', 'déshydraté', //
    'désintoxiqué', 'dialysé', 'diminué', 'encombré', 'énervé', //
    'entouré', 'épuisé', 'essoufflé', 'évacué', 'évalué', 'examiné', //
    'excité', 'extubé', 'fragilisé', 'grabatisé', 'handicapé', 'infecté', //
    'intubé', 'irradié', 'mutilé', 'observé', 'oxygéné', 'paralysé', //
    'perturbé', 'préoccupé', 'présenté', 'réanimé', 'réorienté', //
    'soigné', 'stressé', 'suicidé', 'toléré', 'traumatisé', 'tuméfié', //
    'curatelé', 'dénudé', 'égaré', 'fugué', 'chuté', 'agressé', 'menacé', //
    'aphasié', 'amnésié', 'déambulé', 'somnolé', 'appelé', 'autorisé', //
    'changé', 'dénoncé', 'dispensé', 'impliqué', 'incarcéré', 'informé', //
    'programmé', 'retraité', 'salarié', 'scolarisé', 'vérifié', //
    'absenté', 'auditionné', 'déclaré', 'radié', 'rapatrié', 'reclassé', //
    'réintégré', 'relogé', 'remplacé', 'replacé', 'reporté', 'employé', //
    'invité', 'domicilié', 'remarié', 'divorcé', 'pacsé', 'séparé', //
    'sinistré', 'protégé', 'représenté', 'concerné', 'mandaté', //
    'recruté', 'embauché', 'diplômé', 'société', 'unité', 'sécurité', //
    'activité', 'mobilité', 'université', 'lycé', 'soiré', 'matiné', //
    'entré', 'assemblé', 'autorité', 'communauté', 'continuité', //
    'dignité', 'faculté', 'gravité', 'liberté', 'majorité', 'maternité', //
    'minorité', 'modalité', 'nécessité', 'priorité', 'propriété', //
    'proximité', 'réalité', 'responsabilité', 'sérénité', 'solidarité', //
    'spécialité', 'stabilité', 'totalité', 'mutualité', 'collectivité', //
    'indemnité', 'invalidité', 'incapacité', //
    // Participes du soin et du dossier (P2-914).
    'apaisé', 'prostré', 'constipé', 'habillé', 'cyanosé', 'ballonné', //
    'luxé', 'fracturé', 'ulcéré', 'nécrosé', 'excorié', 'macéré', //
    'surinfecté', 'trachéotomisé', 'gastrostomisé', 'stomisé', 'colostomisé', //
    'désaturé', 'prémédiqué', 'anesthésié', 'suturé', 'drainé', 'ponctionné', //
    'transfusé', 'supplémenté', 'régulé', 'équilibré', 'aggravé', //
    'contentionné', 'monitoré', 'scopé', 'aspiré', 'verticalisé', //
    'brancardé', 'ankylosé', 'sécurisé', 'réassuré', 'stimulé', 'sollicité', //
    'encouragé', 'recadré', 'repositionné', 'réinstallé', 'raccompagné', //
    'escorté', 'clôturé', 'arrêté', 'prolongé', 'renouvelé', 'actualisé', //
    'complété', 'archivé', 'annulé', 'enregistré', 'notifié', 'accepté', //
    'accordé', 'rejeté', 'ajourné', 'daté', 'numéroté', 'créé', 'modifié', //
    'relancé', 'titularisé', 'licencié', 'exonéré', 'mensualisé', 'rémunéré', //
    'indemnisé', 'assuré', 'mutualisé', 'affilié', 'immatriculé', 'confié', //
    'codé', 'facturé', 'remboursé', 'prélevé', 'administré', 'injecté', //
    'ausculté', 'dépisté', 'planifié', 'décalé', 'annoncé', 'rappelé', //
    'recontacté', 'consigné', 'constaté', 'relevé', 'excusé', 'inhumé', //
    'incinéré', 'tutelé', 'notarié', 'certifié', 'homologué', 'enclenché', //
    'engagé', 'finalisé', 'envoyé', 'communiqué', 'rédigé', 'imprimé', //
    'scanné', 'numérisé', 'mentionné', 'précisé', 'indiqué', 'signifié', //
    'affecté', 'détaché', 'pensionné', 'amené', 'emmené', 'priorisé', //
    'référencé', 'recensé', 'répertorié', 'identifié', 'anonymisé', //
    'pseudonymisé', 'préparé', 'avalé', 'recraché', 'ingéré', 'supporté', //
    'débuté', 'commencé', 'achevé', 'continué', 'augmenté', 'adapté', //
    'réévalué', 'majoré', 'minoré', 'espacé', 'fractionné', 'écrasé', //
    'gélifié', //
  };

  /// Formes accordées, absentes du fichier des noms, de mots dont une autre
  /// forme est un patronyme : « Faustine Arrivée » reste lisible, « Faustine
  /// Arrivé » est masqué (« Arrivé » est un nom de famille).
  static const Set<String> formesEnE = {
    'arrivés', 'arrivée', 'arrivées', 'calmée', 'calmées', 'couchés', //
    'couchée', 'couchées', 'demandée', 'demandées', 'levés', 'levées', //
    'logés', 'logée', 'logées', 'mariées', 'pansés', 'pansée', 'pansées', //
    'placée', 'placées', 'renvoyés', 'renvoyée', 'renvoyées', 'soulagée', //
    'soulagées', 'surveillés', 'surveillée', 'surveillées', 'alertés', //
    'alertée', 'alertées', 'attachés', 'attachée', 'attachées', //
    'contaminés', 'contaminée', 'contaminées', 'débranchés', //
    'débranchée', 'débranchées', 'équipés', 'équipée', 'équipées', //
    'fatigués', 'fatiguée', 'fatiguées', 'greffés', 'greffée', //
    'greffées', 'pesés', 'pesée', 'pesées', 'plâtrés', 'plâtrée', //
    'plâtrées', 'rasés', 'rasée', 'rasées', 'réveillés', 'réveillée', //
    'réveillées', 'révoltés', 'révoltée', 'révoltées', 'sevrée', //
    'sevrées', 'tombés', 'tombée', 'tombées', 'douchés', 'douchée', //
    'douchées', 'nés', 'désignés', 'désignée', 'désignées', 'nommés', //
    'nommée', 'nommées', 'formés', 'formée', 'formées', 'santés', //
    'santée', 'santées', 'journées', 'musés', 'musée', 'musées', 'durés', //
    'durée', 'durées', 'veillés', 'veillée', 'veillées', //
    // Participes du soin et du dossier (P2-914).
    'allongée', 'allongés', 'allongées', 'lavée', 'lavées', 'coiffée', //
    'coiffés', 'coiffées', 'marbrée', 'marbrés', 'marbrées', 'brûlée', //
    'brûlés', 'brûlées', 'gavée', 'gavés', 'gavées', 'souillée', 'souillées', //
    'mouillée', 'mouillés', 'mouillées', 'félicitée', 'félicités', //
    'félicitées', 'validée', 'validés', 'validées', 'signée', 'signées', //
    'classée', 'classés', 'classées', 'cotée', 'cotées', 'payée', 'payés', //
    'payées', 'réglée', 'réglés', 'réglées', 'délivrée', 'délivrés', //
    'délivrées', 'contrôlée', 'contrôlés', 'contrôlées', 'testée', 'testées', //
    'notée', 'notés', 'notées', 'mesurée', 'mesurés', 'mesurées', 'décorée', //
    'décorés', 'décorées', 'distribuée', 'distribués', 'distribuées', //
    'terminée', 'terminés', 'terminées', 'baissée', 'baissés', 'baissées', //
    'ajustée', 'ajustés', 'ajustées', 'mixée', 'mixés', 'mixées', 'hachée', //
    'hachés', 'hachées', //
  };

  /// « Né » et « Âgé » (avec leurs accords) sont aussi des patronymes de
  /// l'INSEE (« Née » : 1 448 naissances) : on ne les écarte que devant ce qui
  /// en fait un participe, une date ou un lieu et une date pour « né », un âge
  /// chiffré pour « âgé » (P2-914). Ailleurs, « Solène Née » reste masquée.
  static final Map<RegExp, RegExp> _participesEnContexte = {
    RegExp(r'^Née?s?$'): RegExp('$_espace+(?:le(?:$_espace*:|$_espace+[0-9])'
        '|en$_espace+(?:19|20)[0-9]{2}(?![0-9])'
        '|à$_espace[^\\n.;]{1,40}?[ \\u00A0\\u202F,]le$_espace+[0-9])'),
    RegExp(r'^[ÂA]gée?s?$'):
        RegExp('$_espace+de$_espace+[0-9]{1,3}$_espace*(?:ans?|mois)(?![a-z])'),
  };

  static const String _espace = r'[ \t\u00A0\u202F]';

  static bool _participeEnContexte(String mot, String text, int fin) =>
      _participesEnContexte.entries.any((e) =>
          e.key.hasMatch(mot) && e.value.matchAsPrefix(text, fin) != null);

  /// « e » du féminin et « s » du pluriel, retirés avant de lire [motsEnE].
  static final RegExp _accord = RegExp(r'(?<=é)e?s?$');

  static final Set<String> _motsEtablissement = {
    for (final k in etablissementKeywords) k.toLowerCase(),
  };

  /// Mot en casse de titre, composé admis, qui n'est collé ni à une lettre, ni
  /// à un chiffre, ni à une adresse. Derrière une apostrophe, seuls « d' » et
  /// « qu' » passent (« d'Amandine ») : après « l' », c'est un nom commun
  /// (« l'Ascension », « l'Émeraude »).
  static final RegExp _motifSeul =
      RegExp('(?:(?<![\\w$_minuscule$_majuscule\'’@./\\\\-])'
          '|(?<=(?<![\\w$_minuscule$_majuscule])(?:[dD]|[Qq]u)[\'’]))'
          '[$_majuscule][$_minuscule]+(?:-[$_majuscule][$_minuscule]+)*'
          '(?![\\w$_minuscule$_majuscule@]|[-./][\\w$_minuscule$_majuscule])');

  /// Ce qui se traverse en remontant vers le début de la phrase : blancs,
  /// puces, guillemets ouvrants, parenthèses et l'élision « D' ».
  static final RegExp _transparent =
      RegExp('[ \\t\u00A0\u202F"«“‘\\(\\[\\{*_>#•·◦▪□–—\\-]');

  /// Derrière une particule étrangère, le mot continue un patronyme (« dos
  /// Santos », P2-47) : ce n'est pas un prénom écrit seul.
  static final RegExp _finitParUneParticule = RegExp(
      '(?<![\\w$_minuscule$_majuscule])'
      '(?:van|von|der|den|del|della|di|da|das|do|dos|ben|bin|bint|ibn|ter|ten'
      '|zu|af)[ \\t\u00A0\u202F]+\$');

  /// Vrai si le mot qui commence en [debut] ouvre une phrase ou une ligne : sa
  /// majuscule n'y dit rien.
  static bool _ouvreUnePhrase(String text, int debut) {
    var i = debut;
    if (i >= 2 &&
        (text[i - 1] == '\'' || text[i - 1] == '’') &&
        (text[i - 2] == 'D' || text[i - 2] == 'Q')) {
      return true;
    }
    if (i >= 2 && (text[i - 1] == '\'' || text[i - 1] == '’')) {
      i -= text[i - 2] == 'u' ? 3 : 2;
    }
    while (i > 0 && _transparent.hasMatch(text[i - 1])) {
      i--;
    }
    return i <= 0 || '.!?…\n\r'.contains(text[i - 1]);
  }

  /// Jours, fêtes et temps forts qui sont aussi des prénoms du fichier de
  /// l'INSEE (P2-1009 ; les mois sont dans [_mois]). Minuscules sans accents.
  static const Set<String> _joursEtFetes = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'noel', 'paques', 'pentecote', 'ascension', 'assomption', 'toussaint', //
    'epiphanie', 'chandeleur', 'careme', 'avent', 'rameaux', 'carnaval', //
    'armistice', 'annonciation', 'halloween', 'ramadan', 'aid', 'kippour', //
    'hanouka',
  };

  /// Mots accentués que la table de l'INSEE, sans accents, confond avec un
  /// prénom (« Marié » lu « Marie ») : comparés tels qu'écrits, en minuscules.
  static const Set<String> _confondusSansAccent = {'marié', 'mariée', 'gêne'};

  /// Exclusion a (P2-1009, reprise) : derrière « le, la, les, des, du », le mot
  /// nomme une chose ou un lieu (« Rue des Lilas », « Madame le Maire »).
  static final RegExp _finitParUnArticle = RegExp(
      '(?<![\\w$_minuscule$_majuscule])(?:le|la|les|des|du)'
      '[ \\t\u00A0\u202F]+\$',
      caseSensitive: false);

  /// Un mot qui ouvre une valeur entre guillemets (`"projet": "Alpha"`) : sa
  /// majuscule n'y dit pas plus qu'en tête de phrase.
  static final RegExp _finitParUneValeurCitee =
      RegExp(':[ \\t\u00A0\u202F]*["\'«“][ \\t\u00A0\u202F]*\$');

  /// « Syndrome de Gilles de la Tourette » : suivi de « de la » et d'une
  /// majuscule, le mot continue un nom composé que ces règles ne lisent pas.
  static final RegExp _suiviDeLaMajuscule =
      RegExp('[ \\t\u00A0\u202F]+de[ \\t\u00A0\u202F]+la'
          '[ \\t\u00A0\u202F]+[$_majuscule]');

  static final RegExp _saintCompose = RegExp('(?:Saint|Sainte)-');

  static final RegExp _finitParUneCivilite =
      RegExp('(?<![\\w$_minuscule$_majuscule])'
          '(?:(?:M|MM|Dr|Pr|Me)\\.?|Mme|Mlle|Monsieur|Madame|Mademoiselle'
          '|Docteur|Professeur|Maître)[ \\t\u00A0\u202F]+\$');

  static const Set<String> _particulesEnTete = {
    'da', 'das', 'do', 'dos', 'di', 'de', 'del', 'della', 'van', 'von', //
    'ben', 'bin', 'ibn', 'el', 'al', //
  };

  static bool _ouvreUnPatronymeAParticule(String text, String mot, int fin) =>
      _particulesEnTete.contains(mot) &&
      _motDerriere.matchAsPrefix(text, fin) != null;

  static final RegExp _finitParUneParticuleCapitalisee =
      RegExp('(?<![\\w$_minuscule$_majuscule])'
          '(?:Da|Das|Do|Dos|Di|Del|Della|Van|Von|Ben|Bin|Ibn|El|Al)'
          '[ \\t\u00A0\u202F]+\$');

  static final RegExp _suiviDUnCodePostal =
      RegExp('[ \\t\u00A0\u202F]+(?:[Cc]edex|CEDEX|\\d{5}(?!\\d))');

  static final RegExp _finitParUnCodePostal =
      RegExp('(?<!\\d)\\d{5}[ \\t\u00A0\u202F]+\$');

  /// « Nom du projet : Phoenix » : le libellé demande le nom d'une chose.
  static final RegExp _nomDeChose = RegExp(
      '(?:^|[^\\w$_minuscule$_majuscule])[Nn]om[ \\t\u00A0\u202F]+'
      '(?:du|de[ \\t\u00A0\u202F]+la|de[ \\t\u00A0\u202F]+l[\'’]|des|d[\'’])'
      '[ \\t\u00A0\u202F]*([$_minuscule$_majuscule]+)'
      '[ \\t\u00A0\u202F]*:[ \\t\u00A0\u202F]*\$');

  static const Set<String> _personnesDunLibelle = {
    'patient', 'patiente', 'resident', 'residente', 'usager', 'usagere', //
    'salarie', 'salariee', 'agent', 'enfant', 'beneficiaire', 'contact', //
    'tuteur', 'tutrice', 'referent', 'referente', 'conjoint', 'conjointe', //
    'pere', 'mere', 'aidant', 'aidante', 'medecin', 'infirmier', //
    'infirmiere', 'curateur', 'curatrice', 'demandeur', 'demandeuse', //
  };

  static bool _valeurDUnNomDeChose(String text, int debut) {
    final m = _nomDeChose
        .firstMatch(text.substring(debut > 48 ? debut - 48 : 0, debut));
    return m != null && !_personnesDunLibelle.contains(_plie(m.group(1)!));
  }

  /// Organismes d'un seul mot de la liste de P2-229 (`NameDetector`), en
  /// minuscules sans accents.
  static const Set<String> _organismesDUnMot = {'emmaus', 'ameli'};

  /// Les exclusions de la reprise de P2-1009, qui lisent le voisinage du mot.
  static bool _ecarteParLeVoisinage(String text, int debut, int fin) {
    final mot = _plie(text.substring(debut, fin));
    final avant = text.substring(debut > 16 ? debut - 16 : 0, debut);
    return _organismesDUnMot.contains(mot) ||
        // Exclusion b : « Fête de la Saint-Jean », « Sainte-Anne ». Lu sur
        // le mot tel qu'écrit : [_plie] ne garde pas le trait d'union.
        _saintCompose.matchAsPrefix(text, debut) != null ||
        // Derrière une civilité, `NameDetector` lit déjà le nom (« Mme
        // Durand ») : le redire ici ne ferait que payer une seconde lecture.
        _finitParUneCivilite.hasMatch(avant) ||
        // « Da Silva » : le mot ouvre un patronyme à particule.
        _ouvreUnPatronymeAParticule(text, mot, fin) ||
        _finitParUneParticuleCapitalisee.hasMatch(avant) ||
        // « Aube 57100 », « Lyon Cedex », « 39100 Dole » : une commune.
        _suiviDUnCodePostal.matchAsPrefix(text, fin) != null ||
        _finitParUnCodePostal.hasMatch(avant) ||
        _valeurDUnNomDeChose(text, debut) ||
        // Exclusion c : « Mél » étiquette du courriel.
        (mot == 'mel' && _suiteCourriel.matchAsPrefix(text, fin) != null) ||
        _finitParUnArticle.hasMatch(avant) ||
        _finitParUneValeurCitee.hasMatch(avant) ||
        _suiviDeLaMajuscule.matchAsPrefix(text, fin) != null;
  }

  /// Un mot que les listes du paquet tiennent déjà pour un mot courant, un
  /// temps, un lieu, une étiquette ou un sigle. Les homonymes de patronymes ne
  /// sont pas repris : « marie » et « eva » y figurent.
  bool _motCourantSeul(String mot) {
    final bas = mot.toLowerCase();
    final plie = _plie(mot);
    return _mois.contains(plie) ||
        _joursEtFetes.contains(plie) ||
        _confondusSansAccent.contains(bas) ||
        _momentsApresArticle.contains(bas) ||
        _jamaisEtablis.contains(plie) ||
        _pasUnPrenomDevantParticule.contains(plie) ||
        motsEtiquette.contains(plie) ||
        exclus.contains(plie) ||
        pasUnNom.contains(bas) ||
        etiquettesDeDonnee.contains(bas) ||
        estMotNeutre(bas) ||
        _motsEtablissement.contains(bas) ||
        _estParticipe(bas);
  }

  /// Prénom de la table INSEE écrit seul, avec sa majuscule, au milieu d'une
  /// phrase (P2-1009, règle P2 de `agent/specs/P2-993.md`) : « Nous avons reçu
  /// Souleymane » partait en clair. Les prénoms de la liste écrite à la main
  /// comptent aussi ici. Il reste lisible en tête de phrase ou de ligne, où la
  /// majuscule ne dit rien.
  ///
  /// Coût accepté (décision 270) : un nom de salle, de produit, de logiciel ou
  /// de commune qui est aussi un prénom est masqué. Un mot seul n'établit aucun
  /// patronyme : il n'est pas repris ailleurs dans le dossier.
  Iterable<DetectedEntity> _prenomsSeuls(String text) sync* {
    for (final m in _motifSeul.allMatches(text)) {
      final mot = m.group(0)!;
      if (!estPrenom(normName(mot)) ||
          _ouvreUnePhrase(text, m.start) ||
          _finitParUneParticule.hasMatch(
              text.substring(m.start > 12 ? m.start - 12 : 0, m.start)) ||
          _motCourantSeul(mot) ||
          _ecarteParLeVoisinage(text, m.start, m.end) ||
          _paireExclueAutour(text, m.start, m.end)) {
        continue;
      }
      yield _nom(text, m.start, m.end);
    }
  }

  /// Ce qui suit un prénom en tête de ligne dans une transmission ou un
  /// planning (P2-1683) : un poste (« de nuit », « du matin »), une heure
  /// (« 14h », « à 7h30 », « jusqu’à 21h »). Sur la même ligne.
  static final RegExp _horaireOuPoste = RegExp('[ \\t\u00A0\u202F]+(?:'
      '(?:de[ \\t]+(?:nuit|jour|matin|soir(?:ée)?|garde)'
      '|d[\'’]après-midi|du[ \\t]+(?:matin|soir))'
      '|(?:(?:à|jusqu[\'’]à)[ \\t]+)?(?:[01]?[0-9]|2[0-3])[ \\t\u00A0\u202F]?'
      '(?:h(?:[0-5][0-9])?|:[0-5][0-9])'
      ')(?![\\w$_minuscule$_majuscule])');

  /// P2-1712 : « Julie a mal dormi », « Karim refuse » (`agent/specs/P2-1684.md`,
  /// voie A). Verbes et attributs qui ne se disent que d'une personne, sur la
  /// même ligne. Liste fermée, écrite avant la mesure.
  static final RegExp _verbeDePersonne = RegExp(
    '[ \\t\u00A0\u202F]+(?:a (?:très )?(?:(?:bien|mal) )?dormi|dort|refuse|'
    'réclame|pleure|crie|déambule|va (?:mieux|mal)|'
    'a (?:chuté|crié|pleuré|vomi)|'
    'est (?:très )?(?:agitée?|angoissée?|confuse?|tombée?|somnolente?))'
    '(?![\\w$_minuscule$_majuscule])',
  );

  /// Jours et mois abrégés d'un planning (« Ven 14h », « Sam de nuit ») : ils
  /// sont aussi dans la table des prénoms. Minuscules sans accents.
  static const Set<String> _abreviationsDeCalendrier = {
    'lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim', 'jan', 'janv', 'fev', //
    'fevr', 'avr', 'juil', 'sept', 'oct', 'nov', 'dec',
  };

  /// Mots d'écrit de travail qui sont aussi dans la table des prénoms et qui
  /// ouvrent une ligne devant une heure (« Remise à 14h », « Sondes 14h »).
  /// Un prénom de cette liste reste en clair ici. Minuscules sans accents.
  static const Set<String> _motsDevantHoraire = {
    'aines', 'alpha', 'atlas', 'chain', 'chaine', 'chaines', 'chance', //
    'check', 'cloud', 'conception', 'courte', 'delice', 'dia', 'divine', //
    'don', 'done', 'edite', 'elan', 'engin', 'even', 'ferie', 'gala', //
    'gentil', 'gorge', 'line', 'lines', 'link', 'long', 'loue', 'maire', //
    'miel', 'neige', 'passion', 'patience', 'plume', 'promesse', 'racine', //
    'remise', 'second', 'sem', 'semi', 'sol', 'sondes', 'success', //
    'symphonie', 'time', 'tome', 'tranquille', 'vital',
  };

  /// Prénom de la table INSEE en tête de ligne ou de phrase, devant un horaire
  /// ou un poste (P2-1683) : « Ylan de nuit. », « Andrée 14h : » partaient en
  /// clair, la majuscule de tête ne disant rien à [_prenomsSeuls]. Ici, c'est
  /// ce qui suit qui désigne une personne. Les prénoms qui sont aussi des mots
  /// restent lisibles. Un mot seul n'établit aucun patronyme.
  Iterable<DetectedEntity> _prenomsAvantHoraire(String text) sync* {
    for (final m in _motifSeul.allMatches(text)) {
      final mot = m.group(0)!;
      if ((_horaireOuPoste.matchAsPrefix(text, m.end) == null &&
              _verbeDePersonne.matchAsPrefix(text, m.end) == null) ||
          !_ouvreUnePhrase(text, m.start) ||
          !estPrenom(normName(mot))) {
        continue;
      }
      final plie = _plie(mot);
      if (_abreviationsDeCalendrier.contains(plie) ||
          _homographesMinuscules.contains(plie) ||
          _motsDevantHoraire.contains(plie) ||
          _motCourantSeul(mot) ||
          _ecarteParLeVoisinage(text, m.start, m.end)) {
        continue;
      }
      yield _nom(text, m.start, m.end);
    }
  }

  /// « prénom Nom » (P2-1182) : « La toilette de josette Brelard » partait en
  /// clair. Le prénom tout en minuscules, puis un patronyme à capitale sur la
  /// même ligne. Comme pour [_motif], seul le prénom est consommé.
  static final RegExp _motifPrenomMinuscule = RegExp(
      '(?<![\\w$_minuscule$_majuscule@./\\\\_-])'
      '(?<![\\w$_minuscule$_majuscule][\'’](?<![dD][\'’])(?<![qQ][uU][\'’]))'
      '([$_minuscule]{3,}(?:-[$_minuscule]{2,})*)'
      '(?=([ \\t\\u00A0\\u202F]+)'
      '([$_majuscule](?:[$_minuscule]+(?:[\'’-][$_majuscule]?[$_minuscule]+)*'
      '|[$_majuscule]+(?:[\'’-][$_majuscule]+)*))'
      '(?![\\w$_minuscule$_majuscule@]|[./][\\w$_minuscule$_majuscule]))');

  /// Mots courants qui sont aussi des prénoms (P2-1182) : devant une
  /// majuscule, ils restent lisibles (« une rose Baccarat », « en mai
  /// Besançon »). Liste écrite d'après la langue, avant tout essai : mois,
  /// jours, fêtes, fleurs, arbres, fruits, couleurs, adjectifs, noms communs,
  /// pays et lieux. Un prénom de cette liste suivi d'un nom reste en clair.
  /// Minuscules sans accents.
  static const Set<String> _homographesMinuscules = {
    // mois, jours, fêtes, saisons
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', //
    'aout', 'septembre', 'octobre', 'novembre', 'decembre', 'lundi', //
    'dimanche', 'noel', 'paques', 'toussaint', 'saint', 'sainte', 'ete', //
    // fleurs, arbres, fruits, pierres
    'rose', 'violette', 'iris', 'jasmin', 'lys', 'lis', 'marguerite', //
    'capucine', 'anemone', 'laurier', 'romarin', 'olivier', 'olive', //
    'prune', 'pomme', 'cerise', 'fraise', 'clementine', 'mandarine', //
    'fleur', 'flore', 'myrtille', 'framboise', 'peche', 'mirabelle', //
    'pierre', 'perle', 'opale', 'jade', 'ambre', 'rubis', 'emeraude', //
    'saphir', 'diamant', 'cristal', 'corail', 'nacre', //
    // couleurs et adjectifs
    'blanche', 'blanc', 'brune', 'brun', 'claire', 'clair', 'douce', //
    'doux', 'sage', 'aime', 'aimee', 'bien', 'bon', 'bonne', 'beau', //
    'belle', 'franc', 'franche', 'ferme', 'fort', 'forte', 'grand', //
    'grande', 'petit', 'petite', 'juste', 'libre', 'noble', 'pure', //
    'parfait', 'parfaite', 'precieuse', 'modeste', 'constant', //
    'constante', 'prudent', 'prudence', 'fidele', 'desire', 'desiree', //
    'fortune', 'heureux', 'heureuse', 'celeste', 'royal', 'royale', //
    // noms communs
    'ange', 'aube', 'aurore', 'reine', 'roi', 'prince', 'princesse', //
    'duc', 'comte', 'baron', 'dame', 'lune', 'soleil', 'etoile', 'ciel', //
    'mer', 'marine', 'ocean', 'oceane', 'paix', 'joie', 'victoire', //
    'gloire', 'clemence', 'esperance', 'espoir', 'charite', 'foi', //
    'grace', 'merci', 'amour', 'ami', 'amie', 'colombe', 'merlin', //
    'martin', 'loup', 'lion', 'biche', 'harmonie', 'melodie', 'aide', //
    'sonnette', 'manon', 'garance', 'vanille', 'cannelle', 'jour', //
    'nuit', 'matin', 'soir', 'midi', 'gai', 'vie', 'eau', 'air', 'terre', //
    'mon', 'ton', 'son', 'pas', 'pour', 'tout', 'non', 'oui', 'mais', //
    'else', //
    // pays et lieux
    'france', 'asie', 'inde', 'chine', 'europe', 'afrique', 'amerique', //
    'israel', 'loire', 'alsace', 'lorraine', 'savoie', 'bretagne', //
  };

  /// Effectif minimal d'un prénom écrit en minuscules (P2-1182) : sous ce
  /// seuil, le mot est plus souvent un mot de la langue qu'un prénom. Les
  /// prénoms de la liste écrite à la main passent quel que soit leur effectif.
  static const int _seuilMinuscule = 500;

  /// Mots qui ouvrent une phrase après un prénom quand le point manque
  /// (P2-1182) : « vu sylvie Elle va bien ». Mots grammaticaux et mots du
  /// soin ; jamais un patronyme pour ce motif. Minuscules sans accents.
  static const Set<String> _jamaisNomDerriereMinuscule = {
    'il', 'elle', 'ils', 'elles', 'on', 'je', 'tu', 'nous', 'vous', 'ce', //
    'ca', 'cela', 'puis', 'ensuite', 'enfin', 'aussi', 'mais', 'car', //
    'donc', 'alors', 'depuis', 'apres', 'avant', 'pendant', 'demain', //
    'hier', 'aujourd', 'merci', 'bonne', 'bon', 'bonjour', 'bonsoir', //
    'oui', 'non', 'rien', 'ras', 'pas', 'tout', 'toute', 'tres', 'bien', //
    'toilette', 'douche', 'repas', 'sieste', 'nuit', 'lever', 'coucher', //
    'soins', 'soin', 'pansement', 'selles', 'urines', 'douleur', //
    'traitement', 'tension', 'glycemie', 'temperature',
  };

  bool _prenomEnMinuscules(String mot) {
    final plie = _plie(mot);
    if (_homographesMinuscules.contains(plie) || _motCourantSeul(mot)) {
      return false;
    }
    if (exclus.contains(plie)) return false;
    return frenchFirstNames.contains(mot) ||
        frenchFirstNames.contains(plie) ||
        _effectifs.effectif(normName(mot)) >= _seuilMinuscule;
  }

  Iterable<DetectedEntity> _prenomMinusculeNom(String text) sync* {
    for (final m in _motifPrenomMinuscule.allMatches(text)) {
      final prenom = m.group(1)!;
      final nom = m.group(3)!;
      final bas = nom.toLowerCase();
      final plie = _plie(nom);
      if (!_prenomEnMinuscules(prenom) || !_patronymePlausible(nom)) continue;
      // Un temps, un mot du service, un sigle, une grande commune ou un
      // participe derrière le prénom n'est pas son patronyme.
      if (_jamaisNomDerriereMinuscule.contains(plie) ||
          nomsCommunsSujet.contains(plie) ||
          estVerbeConjugue(bas) ||
          _jamaisEtablis.contains(plie) ||
          _mois.contains(plie) ||
          _joursEtFetes.contains(plie) ||
          _momentsApresArticle.contains(bas) ||
          patronymesExclus.contains(plie) ||
          exclus.contains(plie) ||
          pasUnNom.contains(bas) ||
          etiquettesDeDonnee.contains(bas) ||
          _estParticipe(bas) ||
          communesGrandes.contains(nom.toUpperCase()) ||
          pairesExclues.contains('${_plie(prenom)} $plie') ||
          (nom == nom.toUpperCase() &&
              (_siglesApresArticle.contains(bas) ||
                  NameDetector.estSigleExclu(nom)))) {
        continue;
      }
      // Confiance 0,45 et non 0,6 : ces entités n'apprennent rien au dossier,
      // et cèdent la place à la lecture à 0,5 qui apprenait déjà le nom
      // (« josette DROUVIER », contrôle du pilote de la décision 314).
      // Un mot à capitale pris à tort (« sylvie Doliprane ») serait sinon
      // masqué dans toutes les pièces suivantes.
      yield _nom(text, m.start, m.end + m.group(2)!.length + nom.length,
          confiance: 0.45);
    }
  }

  static final RegExp _motDerriere =
      RegExp('[ \\t\u00A0\u202F]+([$_majuscule$_minuscule]+)');

  /// « Salle » est au fichier des prénoms et aussi un patronyme : rien dans
  /// « Salle⇥Fournisseur » seul ne dit lequel des deux on lit (deux sondes,
  /// « J⇥Salle », « Salle⇥Responsable, née le … »). La paire n'est donc écartée
  /// que sur une ligne d'en-tête : au moins trois cases, toutes des intitulés
  /// connus, la première « Référence » ou « Désignation » (P2-1693). Un nom, une initiale ou un numéro sur la ligne, et le
  /// masquage reste.
  static const Set<String> _intitulesDEnTete = {
    'reference', 'designation', 'date de controle', 'livre le', 'echeance', //
    'salle', 'fournisseur',
  };

  static bool _estIntituleDeSalle(
      String text, int debut, String entre, String prenom) {
    if (!entre.contains('\t') || _plie(prenom) != 'salle') return false;
    final avant = debut == 0 ? 0 : text.lastIndexOf('\n', debut - 1) + 1;
    final apres = text.indexOf('\n', debut);
    final cases = [
      for (final c
          in text.substring(avant, apres < 0 ? text.length : apres).split('\t'))
        if (c.trim().isNotEmpty) c.trim().toLowerCase()
    ];
    // La ligne commence par « Référence » ou « Désignation » : « Salle » en
    // tête de ligne reste une personne, « Sallé » compris, même quand son
    // accent séparé n'arrive pas jusqu'ici.
    return cases.length >= 3 &&
        const {'reference', 'designation'}.contains(_plie(cases.first)) &&
        cases.every((c) =>
            _intitulesDEnTete.contains(_plie(c)) &&
            (_plie(c) != 'salle' || c == 'salle'));
  }

  /// « France Travail », « Ange Gardien » ([pairesExclues], P2-150).
  static bool _paireExclueAutour(String text, int debut, int fin) {
    final apres = _motDerriere.matchAsPrefix(text, fin)?.group(1);
    if (apres == null) return false;
    return pairesExclues
        .contains('${_plie(text.substring(debut, fin))} ${_plie(apres)}');
  }

  @override
  List<DetectedEntity> detect(String text) {
    final paires = <DetectedEntity>[];
    final enE = <DetectedEntity>[];
    final seuls = <DetectedEntity>[];
    for (final m in _motif.allMatches(text)) {
      final prenom = m.group(1)!;
      final patronyme = m.group(3)!;
      final fin = m.end + m.group(2)!.length + patronyme.length;
      if (!_prenomRetenu(prenom)) continue;
      // Le participe sort de l'entité, le prénom reste masqué seul (P2-914) :
      // « Solène Hospitalisée » ne rend pas « Solène » lisible.
      if (_estParticipe(patronyme.toLowerCase()) ||
          _participeEnContexte(patronyme, text, fin)) {
        if (!motsEtiquette.contains(_plie(prenom))) {
          seuls.add(_nom(text, m.start, m.start + prenom.length));
        }
        continue;
      }
      if (!_patronymePlausible(patronyme)) continue;
      if (_elisionEnTete.hasMatch(patronyme) &&
          !_paireIsolee(text, m.start, m.group(2)!, fin)) {
        continue;
      }
      if (patronymesExclus.contains(_plie(patronyme)) ||
          pairesExclues.contains('${_plie(prenom)} ${_plie(patronyme)}') ||
          _estIntituleDeSalle(text, m.start, m.group(2)!, prenom)) {
        continue;
      }
      final debut = motsEtiquette.contains(_plie(prenom))
          ? fin - patronyme.length
          : m.start;
      (_finEnE.hasMatch(patronyme.toLowerCase()) ? enE : paires)
          .add(_nom(text, debut, fin));
    }
    var sortie = enE.isEmpty ? paires : _completees(text, paires, enE);
    // En dernier et sans rien rogner, comme les paires en « -é ».
    if (seuls.isNotEmpty) sortie = _completees(text, sortie, seuls);
    // Les paires « NOM Prénom » viennent **après** : complétées en même temps,
    // « PERROT Paris » rognait « Paris Santé », que la résolution des
    // chevauchements pouvait alors découvrir.
    final nomPrenom = _nomPrenom(text).toList();
    if (nomPrenom.isNotEmpty) sortie = _completees(text, sortie, nomPrenom);
    // Après les autres, et sans rien rogner : additif.
    final etiquete = _nomEtiquette(text).toList();
    if (etiquete.isNotEmpty) sortie = _completees(text, sortie, etiquete);
    final article = _prenomArticleNom(text).toList();
    if (article.isNotEmpty) sortie = _completees(text, sortie, article);
    final particule = _prenomParticuleNom(text).toList();
    if (particule.isNotEmpty) sortie = _completees(text, sortie, particule);
    // En tout dernier : un prénom seul ne complète que ce qui reste en clair.
    // Triés : [_completees] lit ses ajouts dans l'ordre du texte, et en perd un
    // placé avant le précédent.
    final isoles = [
      ..._prenomsSeuls(text),
      ..._prenomsAvantHoraire(text),
    ]..sort((a, b) => a.start - b.start);
    if (isoles.isNotEmpty) sortie = _completees(text, sortie, isoles);
    final minuscules = _prenomMinusculeNom(text).toList();
    if (minuscules.isNotEmpty) sortie = _completees(text, sortie, minuscules);
    if (sortie.isNotEmpty) signalePrenomsInsee();
    return sortie;
  }

  /// Particules qui peuvent se lire entre l'initiale et le patronyme.
  static const String _particulesCentrales =
      'van|von|der|den|de|la|las|los|da|das|do|dos|di|del|du|bin|bint|ibn|ben|'
      'el|al|lo|le|ze|zu|ter|ten|af';

  /// Particules françaises écrites avec leur majuscule (P2-1098) : « Vu Anne
  /// G. Le Goff » masquait « Anne G. » et laissait « Le Goff ». Elles ne sont
  /// pas un indice : il en faut toujours un autre. La forme en capitales les
  /// lisait déjà.
  static const String _particulesFrancaises = 'Le|La|Du|Des|De';

  static final RegExp _porteUneParticuleFrancaise = RegExp(
    '\\.[ \u00A0\u202F]*(?:[^ \u00A0\u202F]+[ \u00A0\u202F]+)*'
    '(?:$_particulesFrancaises)[ \u00A0\u202F]',
  );

  /// « Prénom I. Nom » : deux mots à majuscule autour d'**une** capitale suivie
  /// d'un point. Même ligne et même
  /// cellule : jamais à travers une tabulation.
  static final RegExp _motifInitialeCentrale = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}\'’-])(\\p{Lu}[\\p{L}\\p{M}\'’-]*\\p{Ll})'
    '[ \u00A0\u202F]+(\\p{Lu})\\.[ \u00A0\u202F]*'
    '(?:(?:$_particulesCentrales|$_particulesFrancaises)'
    '[ \u00A0\u202F]+){0,3}'
    '(\\p{Lu}[\\p{L}\\p{M}\'’-]*[\\p{L}\\p{M}])(?![\\p{L}\\p{M}\\p{N}])',
    unicode: true,
  );

  /// La même forme tout en capitales (P2-1085) : « VU MARGIT G. ÅKESSON
  /// LUNDI » sortait en clair, [_motifInitialeCentrale] exigeant une
  /// minuscule à la fin du prénom.
  static final RegExp _motifInitialeCentraleCapitales = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}\'’-])(\\p{Lu}[\\p{Lu}\\p{M}\'’-]*\\p{Lu})'
    '[ \u00A0\u202F]+(\\p{Lu})\\.[ \u00A0\u202F]*'
    '(?:(?:${_particulesCentrales.toUpperCase()})[ \u00A0\u202F]+){0,3}'
    '(\\p{Lu}[\\p{Lu}\\p{M}\'’-]*\\p{Lu})(?![\\p{L}\\p{M}\\p{N}])',
    unicode: true,
  );

  /// Particules étrangères écrites avec leur majuscule (P2-1120) : « Vu Anne
  /// G. Da Brumel » masquait « Anne G. » et laissait « Da Brumel » en clair.
  static const String _particulesEtrangeresMajuscules =
      'Van|Von|Der|Den|Las|Los|Da|Das|Do|Dos|Di|Del|Bin|Bint|Ibn|Ben|El|Al|'
      'Lo|Ze|Zu|Ter|Ten|Af';

  /// Lecture à part, qui **exige** une de ces particules : elle ne fait
  /// qu'ajouter des empans, sans rien changer à ce que les deux autres motifs
  /// lisent. Mêmes indices et même prudence que la particule française.
  static final RegExp _motifInitialeCentraleParticuleMajuscule = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}\'’-])(\\p{Lu}[\\p{L}\\p{M}\'’-]*\\p{Ll})'
    '[ \u00A0\u202F]+(\\p{Lu})\\.[ \u00A0\u202F]*'
    '(?:(?:$_particulesCentrales|$_particulesFrancaises)'
    '[ \u00A0\u202F]+){0,2}'
    '(?:(?:$_particulesEtrangeresMajuscules)[ \u00A0\u202F]+){1,2}'
    '(?:(?:$_particulesCentrales|$_particulesFrancaises)'
    '[ \u00A0\u202F]+){0,2}'
    '(\\p{Lu}[\\p{L}\\p{M}\'’-]*[\\p{L}\\p{M}])(?![\\p{L}\\p{M}\\p{N}])',
    unicode: true,
  );

  /// « J. von Nom » sans prénom (P2-1121) : « J. von Hartzen passe ce matin »
  /// partait en clair. L'initiale **et** la particule étrangère sont exigées ;
  /// ni « Von » seul, ni « J. de Nom » ne sont lus ici.
  static final RegExp _motifInitialeParticule = RegExp(
    '(?<![\\p{L}\\p{M}\\p{N}.\'’-])\\p{Lu}\\.[ \u00A0\u202F]*'
    '((?:(?:van|Van|VAN|von|Von|VON|der|Der|DER|den|Den|DEN|bin|Bin|BIN|'
    'bint|Bint|BINT|ibn|Ibn|IBN|ze|Ze|ZE|zu|Zu|ZU|lo|Lo|LO|ten|Ten|TEN|'
    'ter|Ter|TER|da|Da|DA|dos|Dos|DOS|das|Das|DAS|af|Af|AF)'
    '[ \u00A0\u202F]+){1,3})'
    '(\\p{Lu}[\\p{L}\\p{M}\'’-]*[\\p{L}\\p{M}])(?![\\p{L}\\p{M}\\p{N}])',
    unicode: true,
  );

  static final RegExp _motColleDevant = RegExp(
    r'([\p{L}\p{M}\p{N}]+)[ \t\u00A0\u202F]+$',
    unicode: true,
  );

  /// La lecture s'ajoute au résultat final, comme le nom à initiale centrale.
  /// Écartés : « Salle B. ter », un numéro de voie (« 12 B. ter ») et le
  /// train (« B. ter Besançon »).
  Iterable<DetectedEntity> _initialeParticule(String text) sync* {
    for (final m in _motifInitialeParticule.allMatches(text)) {
      final nom = _enCasseDeNom(m.group(2)!);
      if (!NameDetector.peutSuivreInitialeCentrale(nom)) continue;
      final avant = _motColleDevant
          .firstMatch(text.substring(m.start < 40 ? 0 : m.start - 40, m.start))
          ?.group(1);
      final particule = m.group(1)!.trim().toLowerCase();
      if (avant != null) {
        final plie = _plie(avant);
        // « ter » et « dos » sont aussi des mots français. Sinon, un numéro
        // (« Chambre 12 J. von Hartzen ») ou un dossier précède bien un nom
        // (décision 305).
        final motFrancais = particule == 'ter' || particule == 'dos';
        if (_chosesALettre.contains(plie) &&
                (motFrancais || plie != 'dossier' && plie != 'fiche') ||
            motFrancais && _chiffres.hasMatch(avant) ||
            particule == 'dos' &&
                'GD'.contains(text[m.start]) &&
                _cotesDuCorps.contains(plie)) {
          continue;
        }
      }
      if (_siglesDeSoin.contains(m.group(2))) continue;
      if (particule == 'ter' &&
          (communesGrandes.contains(nom.toUpperCase()) ||
              _communes.contains(normName(nom).replaceAll('-', ' ')))) {
        continue;
      }
      yield _nom(text, m.start, m.end);
    }
  }

  static final RegExp _chiffres = RegExp(r'^[0-9]+$');

  /// « Appui côté G. DOS Calé », « Escarre hanche D. DOS Rougeur » : G. et D.
  /// sont la gauche et la droite (sonde de #1705). Sans accents.
  static const Set<String> _cotesDuCorps = {
    'cote', 'flanc', 'hanche', 'epaule', 'bras', 'avant-bras', 'jambe', //
    'pied', 'main', 'genou', 'coude', 'cuisse', 'talon', 'fesse', 'cheville', //
    'poignet', 'rachis', 'appui', 'lateral', 'oeil', 'sein', 'poumon', //
  };

  /// Étiquettes et sigles qui suivent une phrase, jamais un patronyme.
  static const Set<String> _siglesDeSoin = {
    'DDN', 'GIR', 'IBAN', 'BIC', 'SIRET', 'SIREN', 'NIR', 'IPP', 'RPPS', //
    'HAD', 'ARS', 'IMC', 'EHPAD', 'SSIAD', 'CHU', //
  };

  /// « ÅKESSON-QUORVAUX » en « Åkesson-Quorvaux » : les listes de mots
  /// écartés attendent l'écriture ordinaire d'un nom.
  static String _enCasseDeNom(String mot) => mot.toLowerCase().replaceAllMapped(
      RegExp(r'(?<![\p{L}\p{M}])\p{L}', unicode: true),
      (m) => m[0]!.toUpperCase());

  /// Lettres qu'aucun mot français ne porte : « Åkesson », « Wróblicz ».
  static final RegExp _lettreEtrangere = RegExp(
    '[åøšžčćńłğışřěůőűąęśźżñáíóúìòãõäöřßăȚțȘș]',
    caseSensitive: false,
    unicode: true,
  );

  /// Particules qu'un nom français d'usage ne porte pas entre l'initiale et le
  /// patronyme (« de », « le » et « du » n'en sont pas : « Salle B. de Réunion »).
  static final RegExp _particuleEtrangere = RegExp(
    r'\.[ \t\u00A0\u202F]*(?:van|von|der|den|bin|bint|ibn|ze|zu|lo|ten|ter|da|'
    r'dos|das|af)(?![\p{L}])',
    unicode: true,
  );

  /// [_particuleEtrangere] tout en capitales. Un mot doit suivre, hors article :
  /// ni « B. DOS » ni « J. DOS DE CABILLAUD » ne sont des particules.
  static final RegExp _particuleEtrangereCapitales = RegExp(
    r'\.[ \t\u00A0\u202F]*(?:VAN|VON|DER|BIN|BINT|IBN|ZE|ZU|LO|TEN|TER|DA|'
    r'DOS|DAS|AF)[ \t\u00A0\u202F]+(?!(?:DE|DU|LA|LE|LES)(?!\p{L}))\p{Lu}{2}',
    unicode: true,
  );

  /// [valeur] porte-t-elle une lettre ou une particule étrangère (P2-1040) ?
  static bool porteUnSigneEtranger(String valeur) =>
      _lettreEtrangere.hasMatch(valeur) ||
      _particuleEtrangere.hasMatch(valeur) ||
      _particuleEtrangereCapitales.hasMatch(valeur);

  /// Mots qui n'annoncent qu'une personne (« à », « de », « par », « pour »
  /// annoncent aussi des choses et n'y sont pas). Derrière eux, un mot à
  /// majuscule devant le prénom n'écarte pas la lecture. Les titres en sont
  /// (P2-1085) : « Vu Dr Anna K. Wróbel » laissait « Wróbel » en clair.
  static final RegExp _annonceUnePersonne = RegExp(
    r'(?<![\p{L}\p{N}])(?:[Vv]ue?|[Rr]evue?|[Aa]vec|[Cc]hez|[Rr]eçue?|'
    r'[Rr]encontrée?|[Cc]ontacter|[Aa]ppeler|[Rr]appeler|[Pp]révenir|'
    r'[Ii]nformer|(?:Dr|Dre|Pr|Prof|Mme|Mlle|Mr)\.?|M\.|Docteur|Professeur|'
    r'Madame|Mademoiselle|Monsieur)[ \t\u00A0\u202F]+$',
    unicode: true,
  );

  /// Civilité ou titre qui touche le prénom (P2-1120) : « Vu Dr Margit G. Le
  /// Brumel ». Elle annonce une personne, pas seulement un prénom inconnu.
  static final RegExp _civiliteDevant = RegExp(
    r'(?<![\p{L}\p{N}])(?:(?:Dr|Dre|Pr|Prof|Mme|Mlle|Mr)\.?|M\.|Docteure?|'
    r'Professeure?|Madame|Mademoiselle|Monsieur)[ \t\u00A0\u202F]+$',
    unicode: true,
  );

  /// Confiance d'une lecture que seule la civilité justifie : ni 0,6 ni 0,9,
  /// le dossier n'en apprend donc aucun patronyme (« Dr Margit B. La Poste »).
  static const double _confianceSousCiviliteSeule = 0.55;

  static final RegExp _motCapitaliseDevant = RegExp(
    r'(?<![\p{L}])\p{Lu}[\p{L}\p{M}\u0027’-]*\.?[ \t\u00A0\u202F]+$',
    unicode: true,
  );

  /// Lieux, documents et classements qu'on numérote par une lettre : jamais le
  /// prénom d'un « Prénom I. Nom ».
  static const Set<String> _chosesALettre = {
    'salle', 'lot', 'batiment', 'zone', 'annexe', 'aile', 'porte', 'poste', //
    'parking', 'escalier', 'unite', 'bureau', 'niveau', 'secteur', 'quai', //
    'hall', 'bloc', 'pavillon', 'etage', 'chambre', 'pole', 'ilot', 'local', //
    'entree', 'sortie', 'couloir', 'box', 'module', 'atelier', 'magasin', //
    'formulaire', 'dossier', 'ligne', 'colonne', 'tableau', 'article', //
    'chapitre', 'grille', 'fiche', 'modele', 'option', 'type', 'categorie', //
    'section', 'tranche', 'phase', 'plan', 'rang', 'classe', 'groupe', //
    'partie', 'volet', 'cahier', 'casier', 'document', 'contrat', 'tome', //
    'procedure', 'protocole', 'rubrique', 'titre', 'point', 'regime', //
    'echelle', 'classeur', 'hepatite', 'vitamine', 'service', 'equipe', //
    // Titres : « Prof L. Durand » est déjà lu comme une civilité.
    'prof', 'maitre', 'docteur', 'madame', 'monsieur', 'mme', 'mlle', //
    'pr', 'dr', 'me', 'mr', //
  };

  /// Mots de la langue qui, devant « B. ter » ou « X. Röntgen », ne sont pas
  /// un prénom (P2-1108) : « PRENDRE B. TER BESANÇON ». Liste fermée écrite
  /// par famille d'après la langue ; elle ne couvre que ce qu'elle nomme.
  /// Aucune règle plus large (verbes, terminaisons) : elle rendait lisibles des
  /// patronymes répandus (« Lemaitre », « Serre »). Minuscules sans accents.
  static const Set<String> _motsCourantsDevantSigne = {
    // Trajets.
    'prendre', 'partir', 'arriver', 'revenir', 'rentrer', 'rejoindre', //
    'attendre', 'reserver', 'annuler', 'descendre', 'monter', 'train', //
    'car', 'bus', 'vol', 'navette', 'voie', 'quai', 'gare', 'arret', //
    'ligne', 'ticket', 'billet', 'trajet', 'retour', 'depart', 'arrivee', //
    'horaire', 'itineraire', 'correspondance', 'terminus', 'taxi', 'colis', //
    // Documents et administration.
    'signaler', 'verifier', 'classer', 'ranger', 'signer', 'envoyer', //
    'remplir', 'imprimer', 'archiver', 'relire', 'trier', 'preparer', //
    'alinea', 'paragraphe', 'piece', 'courrier', 'facture', 'devis', //
    'convention', 'avenant', 'attestation', 'bordereau', 'registre', //
    'classeur', 'planning', 'agenda', 'note', 'circulaire', 'reglement', //
    'enquete', 'budget', 'audit', 'subvention', 'inscription', 'releve', //
    'transmission', 'consigne', 'compte-rendu', 'badge', 'examen', //
    'antecedent', 'activite', 'sortie', 'reunion', 'inventaire', 'stock', //
    'livraison', 'commande', //
    // Soins.
    'radio', 'cliche', 'scanner', 'bilan', 'ecg', 'test', 'maladie', //
    'syndrome', 'facteur', 'cure', 'soin', 'pansement', 'perfusion', //
    'toilette', 'tension', 'temperature', 'kine', 'vaccination', //
    'prelevement', 'transfert', 'ordonnance', 'pilulier', 'protocole', //
    'douleur', 'allergie', 'regime', 'traitement', 'dose', 'injection', //
    // Repas, lieux, matériel et activités.
    'menu', 'cuisine', 'plat', 'produit', 'repas', 'gouter', 'collation', //
    'dessert', 'entree', 'soupe', 'salade', 'sauce', 'recette', 'potage', //
    'servir', 'cuire', 'commander', 'livrer', 'nettoyer', 'chariot', //
    'frigo', 'four', 'lit', 'fauteuil', 'jeu', 'atelier', 'chorale', //
    'cinema', 'lecture', 'loto', 'visite', 'excursion', 'exposition', //
    'marche', 'soir', 'matin', 'midi', //
  };

  /// Nom à initiale centrale (P2-1040) : « Vu Margit G. Åkesson lundi » sortait
  /// en clair. Deux mots à majuscule autour d'une initiale ne suffisent pas
  /// (« Annexe B. Protocole ») : il faut un premier mot connu comme prénom ou
  /// à lettre étrangère sans être un mot d'usage, ou un second à lettre ou
  /// particule étrangère. Sinon le nom reste en clair, comme avant.
  ///
  /// Hors de [detect] : `Ecluse` ajoute ces empans au RÉSULTAT FINAL. Dans la
  /// chaîne, l'empan plus long absorbait un nom sûr (« … Saint-Claude
  /// R. Allard ») et le dossier ne l'apprenait plus.
  Iterable<DetectedEntity> initialeCentrale(String text) sync* {
    yield* _initialeParticule(text);
    final abrege = <({DetectedEntity lu, String? patronyme})>[];
    for (final lecture in _lecturesCentrales(text)) {
      yield lecture.lu;
      if (lecture.abregee) {
        abrege.add((lu: lecture.lu, patronyme: lecture.patronyme));
      }
    }
    yield* _mentionsAbregees(text, abrege);
  }

  Iterable<({DetectedEntity lu, bool abregee, String? patronyme})>
      _lecturesCentrales(String text) sync* {
    yield* _initialeCentrale(text, _motifInitialeCentrale, capitales: false);
    yield* _initialeCentrale(text, _motifInitialeCentraleCapitales,
        capitales: true);
    yield* _initialeCentrale(text, _motifInitialeCentraleParticuleMajuscule,
        capitales: false);
  }

  /// Les autres mentions du patronyme d'une lecture abrégée (P2-1108) :
  /// `Ecluse` reprend un patronyme dans le même texte à partir du nom entier
  /// « Prénom I. Nom », que « I. Nom » seul ne lui donne plus.
  Iterable<DetectedEntity> _mentionsAbregees(String text,
      List<({DetectedEntity lu, String? patronyme})> abrege) sync* {
    final patronymes = <String>{
      for (final a in abrege)
        if (a.patronyme != null && !estMotNeutre(a.patronyme!.toLowerCase()))
          a.patronyme!.toLowerCase(),
    };
    if (patronymes.isEmpty) return;
    bool dejaLu(int i) => abrege.any((a) => a.lu.start <= i && i < a.lu.end);
    final occurrences = [
      for (final m in _motCapitalise.allMatches(text))
        if (patronymes.contains(m[0]!.toLowerCase()) && !dejaLu(m.start))
          m.start,
    ];
    if (occurrences.isEmpty) return;
    for (final lu in NameDetector(knownSurnames: patronymes).detect(text)) {
      if (lu.type == EntityType.nom &&
          occurrences.any((i) => lu.start <= i && i < lu.end)) {
        yield lu;
      }
    }
  }

  /// Trait d'union et apostrophe compris : « Hartzen-Quorvaux », « O’Hartzen ».
  static final RegExp _motCapitalise = RegExp(
      r"(?<![\p{L}\p{M}\p{N}])\p{Lu}[\p{L}\p{M}]*(?:['’\-][\p{L}\p{M}]+)*",
      unicode: true);

  static final RegExp _blancsOuPas = RegExp(r'[^ \u00A0\u202F]');

  /// Patronyme que la lecture abrégée laisse établir (P2-1108) : le même que
  /// pour le nom entier, sauf une commune derrière un trajet et « ter », qui est
  /// un train : « Toilette J. ter Morre » nomme une personne.
  static String? _patronymeAbrege(String premier, String lu, String nom) {
    final dernier = lu.split(_blancsEntreMots).last.split('.').last;
    if (!NameDetector.peutSuivreInitialeCentrale(nom.split(' ').last)) {
      return null;
    }
    if (_trajets.contains(premier) &&
        _terDevant.hasMatch(lu) &&
        (communesGrandes.contains(dernier.toUpperCase()) ||
            _communes.contains(normName(dernier).replaceAll('-', ' ')))) {
      return null;
    }
    return dernier;
  }

  static const Set<String> _trajets = {
    'prendre', 'partir', 'arriver', 'revenir', 'rentrer', 'rejoindre', //
    'attendre', 'reserver', 'annuler', 'descendre', 'monter', 'train', //
    'navette', 'voie', 'quai', 'gare', 'arret', 'ligne', 'ticket', //
    'billet', 'trajet', 'retour', 'depart', 'arrivee', 'horaire', //
    'itineraire', 'correspondance', 'terminus', //
  };

  static final RegExp _terDevant =
      RegExp(r'\.[ \t\u00A0\u202F]*(?:ter|Ter|TER)[ \t\u00A0\u202F]+');

  Iterable<({DetectedEntity lu, bool abregee, String? patronyme})>
      _initialeCentrale(String text, RegExp motif,
          {required bool capitales}) sync* {
    for (final m in motif.allMatches(text)) {
      final prenom = m.group(1)!;
      final initiale = m.group(2)!;
      final nom = capitales ? _enCasseDeNom(m.group(3)!) : m.group(3)!;
      final plie = _plie(prenom);
      // « Saint-Claude M. Lucie Blanc » : « M. » devant un prénom est une
      // civilité, pas une initiale.
      if (initiale == 'M' && estPrenom(normName(nom))) continue;
      // Jamais à la suite d'un autre mot à majuscule (« Rose Martin C. Nguyen »)
      // ni sur une commune en « Saint- » : allonger un nom déjà lu lui faisait
      // perdre son patronyme dans le dossier.
      // En capitales, tout mot porte une majuscule : celui de devant ne dit
      // rien.
      final avant = text.substring(m.start < 40 ? 0 : m.start - 40, m.start);
      if ((!capitales &&
              !_annonceUnePersonne.hasMatch(avant) &&
              _motCapitaliseDevant.hasMatch(avant)) ||
          plie.startsWith('saint-') ||
          plie.startsWith('sainte-')) {
        continue;
      }
      if (exclus.contains(plie) ||
          motsEtiquette.contains(plie) ||
          _chosesALettre.contains(plie) ||
          !NameDetector.peutSuivreInitialeCentrale(nom)) {
        continue;
      }
      // P2-1098 : derrière « Le », « La »…, seuls sont lus les cas dont le
      // dossier n'apprend rien de neuf (prénom de la liste écrite, prudence de
      // P2-1029) ou dont le nom porte lui-même le signe. Sinon « Soline B. La
      // Poste » apprenait « Poste », masqué dans toute la pièce suivante.
      var sousCiviliteSeule = false;
      if (!capitales &&
          (_porteUneParticuleFrancaise.hasMatch(m.group(0)!) ||
              identical(motif, _motifInitialeCentraleParticuleMajuscule)) &&
          !_lettreEtrangere.hasMatch(nom)) {
        // « Vu Claude B. La MSA est à revoir. » : une phrase neuve.
        if (nom == nom.toUpperCase() || nomsCommunsSujet.contains(_plie(nom))) {
          continue;
        }
        if (_lettreEtrangere.hasMatch(prenom) ||
            !prenom.split('-').any((segment) =>
                frenchFirstNames.contains(segment.toLowerCase()) ||
                frenchFirstNames.contains(_plie(segment)))) {
          if (!_civiliteDevant.hasMatch(avant)) continue;
          sousCiviliteSeule = true;
        }
      }
      // Seconde reprise (décision 284) : le mot qui annonce une personne ne
      // suffit plus (« Vu Compte B. Rendu »). Le signe porté par le second mot
      // reste un indice, sinon « Margit G. Åkesson » repartait en clair.
      final prenomEnCasse = capitales ? _enCasseDeNom(prenom) : prenom;
      final prenomSigne = prenom.split('-').any((segment) =>
              frenchFirstNames.contains(segment.toLowerCase()) ||
              estPrenom(normName(segment))) ||
          (_lettreEtrangere.hasMatch(prenom) &&
              NameDetector.peutSuivreInitialeCentrale(prenomEnCasse));
      if (sousCiviliteSeule) {
        yield (
          lu: _nom(text, m.start, m.end,
              confiance: _confianceSousCiviliteSeule),
          abregee: false,
          patronyme: null
        );
        continue;
      }
      if (!prenomSigne &&
          !_lettreEtrangere.hasMatch(nom) &&
          !_particuleEtrangere.hasMatch(m.group(0)!) &&
          !_particuleEtrangereCapitales.hasMatch(m.group(0)!)) {
        continue;
      }
      // P2-1108 : quand seul le second mot fait signe et que le premier est
      // courant, celui-ci sort de l'empan (« Bilan [NOM_1] »). L'initiale et
      // le patronyme restent masqués.
      // Un mot de moins de trois lettres (« Li », « Bo ») n'est pas dans la
      // liste : il reste dans l'empan.
      if (!prenomSigne && _motsCourantsDevantSigne.contains(plie)) {
        final debut =
            m.start + m.group(0)!.indexOf(_blancsOuPas, prenom.length);
        final lu = _nom(text, debut, m.end);
        yield (
          lu: lu,
          abregee: true,
          patronyme: _patronymeAbrege(plie, lu.value, nom),
        );
        continue;
      }
      yield (lu: _nom(text, m.start, m.end), abregee: false, patronyme: null);
    }
  }

  static const Set<String> _etiquettesCapitales = {'patient', 'prenom'};

  /// Étiquettes qui annoncent une date et jamais une personne (P2-967) : un
  /// mois suivi d'une année derrière elles n'est pas un prénom. « PATIENTE »
  /// ou « USAGER » n'y sont pas : derrière elles, « Mai » reste masqué.
  static const Set<String> _etiquettesDeDate = {
    'date', 'objet', 'visite', 'sortie', 'admission', 'hospitalisation', //
    'réunion', 'reunion', 'planning',
  };

  static const Set<String> _mois = {
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
    'septembre', 'octobre', 'novembre', 'decembre',
  };

  static final RegExp _annee =
      RegExp(r'[ \t\u00A0\u202F]+(?:19|20)[0-9]{2}(?![0-9])');

  /// Fin du mot entier qui commence en [debut] : les lettres (tiret au milieu
  /// admis) puis les chiffres collés. [_motifNomEtiquette] peut s'arrêter au
  /// milieu d'un mot, devant une lettre accentuée (« Sol » de « Solène2 »).
  static final RegExp _resteDeMot =
      RegExp('(?:[$_majuscule$_minuscule]|-(?=[$_majuscule$_minuscule]))*');
  static final RegExp _chiffresColles = RegExp('[0-9]*');

  /// Ce qui suit l'étiquette « Mél » : deux-points ou adresse de courriel.
  static final RegExp _suiteCourriel =
      RegExp(r'[ \t\u00A0\u202F]*(?::|[^ \t\n\u00A0\u202F]*@)');

  Iterable<DetectedEntity> _nomPrenom(String text) sync* {
    for (final m in _motifNomPrenom.allMatches(text)) {
      final nom = m.group(1)!;
      final prenom = m.group(3)!;
      final dernier = nom.split(RegExp(r'[ \t\u00A0]+')).last;
      // « PATIENTE Solène » : pas un nom, mais le prénom derrière est masqué.
      final personne = _etiquettesDePersonne.contains(dernier.toLowerCase());
      if (!personne) {
        if (dernier.length < 2 || pasUnNom.contains(dernier.toLowerCase())) {
          continue;
        }
        if (!_patronymePlausible(dernier)) continue;
      }
      final fin = m.end + m.group(2)!.length + prenom.length;
      if (!_prenomRetenu(prenom) || !_patronymePlausible(prenom)) continue;
      // « PASA Mél contact@… » : « Mél » est ici l'étiquette du courriel.
      if (_plie(prenom) == 'mel' &&
          _suiteCourriel.matchAsPrefix(text, fin) != null) {
        continue;
      }
      // « DATE Mai 2026 » : une date, pas une personne (P2-967).
      if (_etiquettesDeDate.contains(dernier.toLowerCase()) &&
          _mois.contains(_plie(prenom)) &&
          _annee.matchAsPrefix(text, fin) != null) {
        continue;
      }
      // « PRÉNOM Josiane », « LE PATIENT Solène », « ALLERGIES Solène » :
      // l'étiquette reste lisible, le prénom est masqué.
      final etiquette = personne ||
          _etiquettesCapitales.contains(_plie(dernier)) ||
          etiquettesDeDonnee.contains(dernier.toLowerCase());
      yield _nom(text, etiquette ? fin - prenom.length : m.start, fin);
    }
  }

  /// Mots qui appellent un complément : derrière eux, « DE » est la
  /// préposition et non la particule (P2-992, « À LA DEMANDE DE LORET »).
  /// Minuscules sans accents. Liste fermée : hors d'elle, « DE » reste masqué.
  /// « nom », « prenom » ou « patient » n'y sont pas : ce sont des libellés,
  /// derrière lesquels la particule commence la valeur.
  static const Set<String> _appellentUnComplement = {
    'demande', 'dossier', 'courrier', 'presence', 'absence', //
    'fille', 'fils', 'mere', 'pere', 'soeur', 'frere', //
  };

  static final RegExp _motJusteAvant =
      RegExp('(?<![\\w$_minuscule$_majuscule\'’-])'
          '([$_minuscule$_majuscule]+)[ \\t\u00A0\u202F]+\$');

  static final RegExp _prepositionEnTete =
      RegExp('DE[ \\t\u00A0\u202F]+(?!(?:LA|LE|L)(?![$_majuscule]))');

  /// Où commence le nom [_motifNomEtiquette] placé en [debut] : derrière
  /// « DE » quand le mot d'avant appelle un complément, sinon en [debut].
  /// « DE LA » n'est pas rogné.
  static int _sansPreposition(String text, int debut) {
    final de = _prepositionEnTete.matchAsPrefix(text, debut);
    if (de == null) return debut;
    final avant = _motJusteAvant
        .firstMatch(text.substring(debut > 24 ? debut - 24 : 0, debut));
    return avant != null &&
            _appellentUnComplement.contains(_plie(avant.group(1)!))
        ? de.end
        : debut;
  }

  Iterable<DetectedEntity> _nomEtiquette(String text) sync* {
    for (final m in _motifNomEtiquette.allMatches(text)) {
      final nom = m.group(1)!;
      final dernier = nom.split(RegExp(r'[ \t\u00A0\u202F]+')).last;
      if (dernier.length < 2 ||
          pasUnNom.contains(dernier.toLowerCase()) ||
          _estEtiquette(dernier) ||
          patronymesExclus.contains(_plie(dernier)) ||
          !_patronymePlausible(dernier) ||
          NameDetector.estSigleExclu(dernier)) {
        continue;
      }
      final mots = _mot.allMatches(m.group(2)!).toList();
      for (var i = 1; i < mots.length; i++) {
        if (!_estEtiquette(mots[i - 1].group(0)!)) break;
        final prenom = mots[i].group(0)!;
        if (_estEtiquette(prenom)) continue;
        final debut = m.end + mots[i].start;
        // Jamais un prénom à moitié (P2-967) : le mot entier est masqué, avec
        // les chiffres collés.
        final lettres = _resteDeMot.matchAsPrefix(text, debut)!.end;
        if (!_estPrenomConnu(prenom) &&
            !_estPrenomConnu(text.substring(debut, lettres))) {
          continue;
        }
        yield _nom(text, _sansPreposition(text, m.start), m.end);
        yield _nom(
            text, debut, _chiffresColles.matchAsPrefix(text, lettres)!.end);
        break;
      }
    }
  }

  /// Prénom en casse de titre ou en capitales, de la liste écrite à la main ou
  /// de l'INSEE. La liste écrite à la main est aussi lue sans accents (P2-978) :
  /// elle porte « helene », et « Hélène » laissait le patronyme en clair.
  bool _estPrenomConnu(String mot) {
    if (!(_prenomEnTitre.hasMatch(mot) || _prenomEnCapitales.hasMatch(mot)) ||
        !_patronymePlausible(mot)) {
      return false;
    }
    return _prenomRetenu(mot) ||
        mot.toLowerCase().split('-').any((s) =>
            frenchFirstNames.contains(s) ||
            frenchFirstNames.contains(_plie(s)));
  }

  Iterable<DetectedEntity> _prenomArticleNom(String text,
      [bool Function(String mot)? estUnPrenom]) sync* {
    for (final m in _motifArticle.allMatches(text)) {
      final prenom = m.group(1)!;
      final article = m.group(3)!;
      final nom = m.group(4)!;
      final bas = nom.toLowerCase();
      if (!(estUnPrenom ?? _prenomRetenu)(prenom) ||
          !_patronymePlausible(nom)) {
        continue;
      }
      if (_momentsApresArticle.contains(bas) ||
          patronymesExclus.contains(bas)) {
        continue;
      }
      // « LE CMP », « LA MDPH » : un sigle, pas un patronyme.
      if (nom == nom.toUpperCase() &&
          (pasUnNom.contains(bas) ||
              etiquettesDeDonnee.contains(bas) ||
              _siglesApresArticle.contains(bas) ||
              NameDetector.estSigleExclu(nom))) {
        continue;
      }
      // « LE HAVRE », « Le Mans » : la commune entière.
      if (communesGrandes.contains(
          '${article.toUpperCase()} ${nom.toUpperCase().replaceAll('-', ' ')}')) {
        continue;
      }
      final fin = m.end + m.group(2)!.length + nom.length;
      final debut =
          motsEtiquette.contains(_plie(prenom)) ? fin - nom.length : m.start;
      yield _nom(text, debut, fin);
    }
  }

  Iterable<DetectedEntity> _prenomParticuleNom(String text,
      [bool Function(String mot)? estUnPrenom]) sync* {
    for (final m in _motifParticule.allMatches(text)) {
      final prenom = m.group(1)!;
      final nom = m.group(3)!;
      final bas = nom.toLowerCase();
      if (!(estUnPrenom ?? _prenomRetenu)(prenom) ||
          !_patronymePlausible(nom)) {
        continue;
      }
      if (_pasUnPrenomDevantParticule.contains(_plie(prenom)) ||
          _pasUnNomApresParticule.contains(_plie(nom)) ||
          _communes.contains(normName(nom).replaceAll('-', ' '))) {
        continue;
      }
      // « DU SERVICE », « DE GARDE MATIN », « DU CMP », « VAN DER » : un mot du
      // service, un sigle, une commune ou une autre particule.
      if (pasUnNom.contains(bas) ||
          etiquettesDeDonnee.contains(bas) ||
          _siglesApresArticle.contains(bas) ||
          _jamaisEtablis.contains(_plie(nom)) ||
          _momentsApresArticle.contains(bas) ||
          patronymesExclus.contains(_plie(nom)) ||
          exclus.contains(_plie(nom)) ||
          NameDetector.estSigleExclu(nom)) {
        continue;
      }
      final fin = m.end + m.group(2)!.length + nom.length;
      final debut =
          motsEtiquette.contains(_plie(prenom)) ? fin - nom.length : m.start;
      yield _nom(text, debut, fin);
    }
  }

  /// Paires « Prénom van NOM » de [text] (P2-1048). Pour `Ecluse.redact`,
  /// ajoutées au résultat final comme [mentionsALiaison].
  List<DetectedEntity> particulesEtrangeres(String text) =>
      _prenomParticuleEtrangere(text, _estPrenomConnu).toList();

  Iterable<DetectedEntity> _prenomParticuleEtrangere(
      String text, bool Function(String mot) estUnPrenom) sync* {
    for (final m in _motifParticuleEtrangere.allMatches(text)) {
      final prenom = m.group(1)!;
      final nom = m.group(3)!;
      final bas = nom.toLowerCase();
      if (!estUnPrenom(prenom) ||
          !_patronymePlausible(nom) ||
          _pasUnPrenomDevantParticule.contains(_plie(prenom)) ||
          motsEtiquette.contains(_plie(prenom))) {
        continue;
      }
      // Derrière une civilité, `NameDetector` lit le nom et ses réserves
      // (« M. Paul VAN DER CODE ») : on ne les défait pas.
      if (_finitParUneCivilite
          .hasMatch(text.substring(m.start > 16 ? m.start - 16 : 0, m.start))) {
        continue;
      }
      // « EL BUREAU », « DI Service » : un mot du service ou un sigle.
      if (_pasUnNomApresParticule.contains(_plie(nom)) ||
          pasUnNom.contains(bas) ||
          etiquettesDeDonnee.contains(bas) ||
          _siglesApresArticle.contains(bas) ||
          _jamaisEtablis.contains(_plie(nom)) ||
          _momentsApresArticle.contains(bas) ||
          patronymesExclus.contains(_plie(nom)) ||
          exclus.contains(_plie(nom)) ||
          NameDetector.estSigleExclu(nom)) {
        continue;
      }
      yield _nom(text, m.start, m.end + m.group(2)!.length + nom.length);
    }
  }

  /// Patronymes que les paires « Prénom van NOM » de [text] établissent pour un
  /// dossier (P2-1048), avec la position de chacun. S'y ajoutent ceux des
  /// lectures abrégées de « Mot I. Nom » (P2-1108), que `Ecluse` n'apprend pas
  /// d'un nom entier.
  static Iterable<({String nom, int start, int end})>
      patronymesAParticuleEtrangere(String text) sync* {
    for (final e in _lecteur.particulesEtrangeres(text)) {
      final nom = e.value.split(_blancsEntreMots).last;
      if (nom.length < 3 || _nomCommunSeul(nom)) continue;
      yield (nom: nom, start: e.end - nom.length, end: e.end);
    }
    for (final lecture in _lecteur._lecturesCentrales(text)) {
      final nom = lecture.patronyme;
      if (nom == null) continue;
      yield (nom: nom, start: lecture.lu.end - nom.length, end: lecture.lu.end);
    }
  }

  /// P2-1142 : « J. von Hartzen consulte. Hartzen part. » — les patronymes de
  /// [_initialeParticule] qu'une autre mention peut reprendre. Une particule
  /// toute en capitales est aussi un mot ou un sigle (« A. VAN UTILITAIRE »,
  /// « B. DA SILICE ») : rien n'est repris derrière elle, sauf « VON », « IBN »,
  /// « BINT » ou deux particules. Une commune n'est pas reprise non plus.
  static Iterable<({String nom, int start, int end})>
      patronymesAInitialeParticule(String text) sync* {
    for (final e in _lecteur._initialeParticule(text)) {
      final mots = e.value
          .substring(e.value.indexOf('.') + 1)
          .trim()
          .split(_blancsEntreMots);
      final nom = mots.removeLast();
      if (nom.length < 3 || _nomCommunSeul(nom)) continue;
      if (mots.length == 1 &&
          mots.single == mots.single.toUpperCase() &&
          !_particulesSansHomographe.contains(mots.single)) {
        continue;
      }
      if (communesGrandes.contains(nom.toUpperCase()) ||
          _communes.contains(normName(nom).replaceAll('-', ' '))) {
        continue;
      }
      // « G. dos », « D. dos » : la gauche, la droite et le dos.
      if (mots.length == 1 &&
          mots.single.toLowerCase() == 'dos' &&
          'GD'.contains(e.value[0])) {
        continue;
      }
      yield (nom: nom, start: e.end - nom.length, end: e.end);
    }
  }

  static const Set<String> _particulesSansHomographe = {'VON', 'IBN', 'BINT'};

  /// Paires « Prénom LE NOM » et « Prénom de NOM » de [text], que le prénom
  /// vienne de la liste écrite à la main ou de l'INSEE (P2-960) : la liaison
  /// (« LE », « de la »…) et le patronyme.
  Iterable<({String liaison, String nom})> _nomsALiaison(String text,
      [bool Function(int position)? estMasque]) sync* {
    Set<int>? masques;
    for (final paires in [
      _prenomArticleNom(text, _estPrenomConnu),
      _prenomParticuleNom(text, _estPrenomConnu),
      _prenomParticuleEtrangere(text, _estPrenomConnu),
    ]) {
      for (final e in paires) {
        final mots = e.value.split(_blancsEntreMots);
        var debut = mots.length - 1;
        while (debut > 0 && _liaisons.contains(mots[debut - 1].toLowerCase())) {
          debut--;
        }
        if (debut == mots.length - 1) continue;
        // Prénom de la liste écrite à la main : `NameDetector` écarte des
        // lieux et des services (« Claire LA GARE ») ; on ne propage que ce
        // qu'il masque lui-même.
        // Lu sur le texte entier : « LA ROCHE » seul serait un nom,
        // « LA ROCHE SUR YON » ne l'est pas.
        if (!_prenomRetenu(mots.first) &&
            !(estMasque?.call(e.end - 1) ??
                (masques ??= _masquesParNom(text)).contains(e.end - 1))) {
          continue;
        }
        yield (
          liaison: mots.sublist(debut, mots.length - 1).join(' '),
          nom: mots.last,
        );
      }
    }
  }

  /// Positions de [text] que `NameDetector` masque.
  static Set<int> _masquesParNom(String text) => {
        for (final e in const NameDetector().detect(text))
          for (var i = e.start; i < e.end; i++) i,
      };

  /// Un patronyme qui est aussi un mot courant, un temps, un lieu ou une
  /// commune : seul, il n'est pas rattrapé.
  static bool _nomCommunSeul(String nom) {
    final plie = _plie(nom);
    return motsHomonymesDePatronymes.contains(plie) ||
        _jamaisEtablis.contains(plie) ||
        _pasUnNomApresParticule.contains(plie) ||
        communesGrandes.contains(nom.toUpperCase()) ||
        _communes.contains(normName(nom).replaceAll('-', ' '));
  }

  /// [_mentionsDesNomsALiaison], pour `Ecluse.redact` : ajoutées au résultat
  /// final, où elles ne complètent que ce qui reste en clair. Rendues par
  /// [detect], elles disputaient un empan voisin à la résolution des
  /// chevauchements.
  ///
  /// [estMasque] dit si la lecture finale masque déjà cette position comme un
  /// nom : relancer `NameDetector` ici, hors du sas, levait sur un tableau
  /// qu'il lit autrement.
  List<DetectedEntity> mentionsALiaison(
          String text, bool Function(int position) estMasque) =>
      _mentionsDesNomsALiaison(text, estMasque);

  /// Mentions suivantes, dans le même texte, des noms lus avec leur liaison
  /// (P2-960) : après « Tymea LE MALVAUX », « LE MALVAUX », « MALVAUX » et
  /// « Malvaux » partaient en clair (200 / 200). Le patronyme est repris en
  /// capitales et en casse de titre, avec ou sans sa liaison ; un mot courant
  /// (« LE BUREAU ») ne l'est qu'avec elle. Jamais en minuscules.
  List<DetectedEntity> _mentionsDesNomsALiaison(
      String text, bool Function(int position) estMasque) {
    // Forme cherchée -> liaisons lues devant elle, et si le mot seul suffit.
    final formes = <String, ({Set<String> liaisons, bool seul})>{};
    // Premier segment de lettres -> formes : un seul parcours du texte, quel
    // que soit le nombre de noms.
    final parSegment = <String, List<String>>{};
    for (final (:liaison, :nom) in _nomsALiaison(text, estMasque)) {
      final enTitre = nom
          .split('-')
          .map((m) => m.isEmpty ? m : m[0] + m.substring(1).toLowerCase())
          .join('-');
      for (final forme in {nom, nom.toUpperCase(), enTitre}) {
        final lue = formes.putIfAbsent(forme, () {
          final segment = _segment.matchAsPrefix(forme)![0]!;
          (parSegment[segment] ??= []).add(forme);
          return (liaisons: <String>{}, seul: !_nomCommunSeul(nom));
        });
        lue.liaisons.add(liaison.toLowerCase());
      }
    }
    if (formes.isEmpty) return const [];
    final sortie = <DetectedEntity>[];
    var couvert = 0;
    for (final m in _segment.allMatches(text)) {
      for (final forme in parSegment[m[0]] ?? const <String>[]) {
        final fin = m.start + forme.length;
        if (m.start < couvert ||
            !text.startsWith(forme, m.start) ||
            _lettreOuChiffre.matchAsPrefix(text, fin) != null) {
          continue;
        }
        final lue = formes[forme]!;
        // La liaison se lit dans une fenêtre bornée devant le nom.
        final depuis = m.start > 24 ? m.start - 24 : 0;
        final devant =
            _liaisonDevant.firstMatch(text.substring(depuis, m.start));
        final avecLiaison = devant != null &&
            lue.liaisons.contains(
                devant[1]!.toLowerCase().replaceAll(_blancsEntreMots, ' '));
        if (!avecLiaison && !lue.seul) continue;
        sortie.add(
            _nom(text, avecLiaison ? depuis + devant.start : m.start, fin));
        couvert = fin;
      }
    }
    return sortie;
  }

  /// Suite de lettres qui n'est pas la fin d'un mot plus long.
  static final RegExp _segment = RegExp('(?<![\\w$_minuscule$_majuscule])'
      '[$_minuscule$_majuscule]+');

  static final RegExp _lettreOuChiffre = RegExp('[\\w$_minuscule$_majuscule]');

  static final RegExp _liaisonDevant = RegExp('(?<![\\w$_minuscule$_majuscule])'
      '((?:[Dd][Ee]$_entreMots)?[Ll][Aa]|[Ll][Ee]|[Dd][EeUu]'
      '|[Vv][Aa][Nn](?:$_entreMots[Dd][Ee][Rr])?|[Vv][Oo][Nn]|[Dd][Ii]|[Ee][Ll])'
      '$_entreMots\$');

  static const Set<String> _liaisons = {
    'le', 'la', 'de', 'du', 'van', 'der', 'von', 'di', 'el', //
  };

  static const String _entreMots = '[ \\t\\u00A0\\u202F]+';

  static final RegExp _blancsEntreMots = RegExp(_entreMots);

  static final PrenomInseeDetector _lecteur =
      PrenomInseeDetector(PrenomsInsee.integre());

  /// Patronyme que [valeur], entité « Prénom LE NOM » ou « Prénom de NOM »
  /// entière, établit pour un dossier (P2-960), ou `null` : un mot courant
  /// établi à tort serait masqué dans toutes les pièces suivantes.
  static String? patronymeALiaison(String valeur) {
    // « Paul van MALVAUX » est lu par deux motifs (P2-960 et P2-1048) : deux
    // lectures du même nom n'en font qu'une.
    final noms = {
      for (final (liaison: _, :nom) in _lecteur._nomsALiaison(valeur)) nom
    };
    if (noms.length != 1) return null;
    final nom = noms.single;
    if (!valeur.endsWith(nom) || _nomCommunSeul(nom) || nom.length < 3) {
      return null;
    }
    return nom;
  }

  /// Ajoute à [paires] (rendues telles quelles) ce que les paires à patronyme
  /// en « -é » ([enE], P2-877), puis les paires « NOM Prénom » (P2-878),
  /// couvrent **en plus**.
  ///
  /// Pourquoi ne pas les rendre entières : dans « Josiane Santé Allard »,
  /// « Josiane Santé » chevauche « Santé Allard », la résolution des
  /// chevauchements n'en garderait qu'une et « Allard », masqué jusque-là,
  /// repartirait en clair. Les deux listes sont dans l'ordre du texte, débuts
  /// et fins croissants : un seul parcours suffit.
  List<DetectedEntity> _completees(
      String text, List<DetectedEntity> paires, List<DetectedEntity> enE) {
    final sortie = [...paires];
    var i = 0;
    var couvert = 0;
    void ajoute(int debut, int fin, double confiance) {
      while (debut < fin && _espaces.contains(text[debut])) {
        debut++;
      }
      while (debut < fin && _espaces.contains(text[fin - 1])) {
        fin--;
      }
      if (debut < fin) {
        sortie.add(_nom(text, debut, fin, confiance: confiance));
      }
    }

    for (final paire in enE) {
      var debut = paire.start > couvert ? paire.start : couvert;
      while (i < paires.length && paires[i].end <= debut) {
        i++;
      }
      for (var j = i; j < paires.length && paires[j].start < paire.end; j++) {
        ajoute(debut, paires[j].start, paire.confidence);
        if (paires[j].end > debut) debut = paires[j].end;
      }
      ajoute(debut, paire.end, paire.confidence);
      if (paire.end > couvert) couvert = paire.end;
    }
    return sortie..sort((a, b) => a.start - b.start);
  }

  static const String _espaces = ' \t\u00A0\u202F';

  static final RegExp _finEnE = RegExp(r'(?:ée|ées|é|és)$');

  static DetectedEntity _nom(String text, int debut, int fin,
          {double confiance = 0.6}) =>
      DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: confiance,
      );

  /// Patronyme établi par la paire « Prénom Nom » de [valeur] (P2-879), ou
  /// `null`. Pourquoi : la paire était masquée, mais « Vu Allard hier. »
  /// restait en clair (299 / 300, `agent/specs/P2-847.md`).
  ///
  /// Prudence, car le patronyme établi est cherché dans tout le texte : deux
  /// mots seulement, un premier mot que seul ce détecteur connaît comme prénom
  /// (la liste écrite à la main établit déjà les siens), et un second mot que
  /// [motCourant] ne reconnaît pas, qui n'est ni un prénom de cette liste, ni
  /// un mot outil, un participe, un mot d'établissement ou un sigle.
  String? patronymeDePaire(String valeur, bool Function(String) motCourant) {
    final mots = valeur.trim().split(RegExp(r'[ \t\u00A0\u202F]+'));
    if (mots.length != 2) return null;
    final [prenom, nom] = mots;
    if (!_prenomEnTitre.hasMatch(prenom) || !_prenomRetenu(prenom)) return null;
    if (nom.length < 3 || !_initialeMajuscule.hasMatch(nom)) return null;
    final bas = nom.toLowerCase();
    if (!_patronymePlausible(nom) || motCourant(nom) || _estParticipe(bas)) {
      return null;
    }
    if (patronymesExclus.contains(_plie(nom)) ||
        motsEtiquette.contains(_plie(prenom)) ||
        pairesExclues.contains('${_plie(prenom)} ${_plie(nom)}')) {
      return null;
    }
    for (final segment in bas.split('-')) {
      if (frenchFirstNames.contains(segment)) return null;
    }
    // Ces exclusions ne découvrent rien : le mot reste traité comme avant.
    final plie = _plie(nom);
    if (motsHomonymesDePatronymes.contains(plie) ||
        _jamaisEtablis.contains(plie) ||
        communesGrandes.contains(nom.toUpperCase())) {
      return null;
    }
    if (nom == nom.toUpperCase() &&
        (pasUnNom.contains(bas) || NameDetector.estSigleExclu(nom))) {
      return null;
    }
    return nom;
  }

  /// Temps, lieux et mots d'un service qui sont aussi des patronymes : un
  /// patronyme établi à tort les masquerait dans tout le texte. Sans accent.
  static const Set<String> _jamaisEtablis = {
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'fevrier', 'mars', 'mai', 'juin', 'juillet', 'septembre', //
    'octobre', 'novembre', 'decembre', 'matin', 'soir', 'midi', 'nuit', //
    'jour', 'semaine', 'sante', 'france', 'europe', 'national', 'nationale', //
    'travail', 'emploi', 'famille', 'maison', 'mairie', 'accueil', 'bureau', //
    'service', 'chambre', 'table', 'porte', 'salle', 'repas', 'soin', //
    'conseil', 'bilan', 'projet', 'dossier', 'courrier',
  };

  static final RegExp _prenomEnTitre = RegExp('^[$_majuscule][$_minuscule]+'
      '(?:-[$_majuscule][$_minuscule]+)?\$');

  static final RegExp _prenomEnCapitales =
      RegExp('^[$_majuscule]{2,}(?:-[$_majuscule]{2,})?\$');

  static final RegExp _initialeMajuscule = RegExp('^[$_majuscule]');

  bool _prenomRetenu(String mot) {
    final bas = mot.toLowerCase();
    if (exclus.contains(_plie(mot))) return false;
    // Déjà connu de la liste écrite à la main : affaire de `NameDetector`.
    for (final segment in bas.split('-')) {
      if (frenchFirstNames.contains(segment) ||
          frenchFirstNames.contains(_plie(segment))) {
        return false;
      }
    }
    return estPrenom(normName(mot));
  }

  static final RegExp _elisionEnTete = RegExp('^$_elisionDeNom');

  static final RegExp _motColleAvant = RegExp(
      '([$_majuscule][$_minuscule$_majuscule\'’-]*)[ \\t\u00A0\u202F]+\$');

  static final RegExp _motColleApres =
      RegExp('[ \\t\u00A0\u202F]+([$_majuscule][$_minuscule$_majuscule\'’-]*)');

  /// P2-1586 : la paire « Prénom N’Nom » n'est lue que seule, et dans une seule
  /// cellule. Prise dans « Nadia Nguyen N’Diaye », « Solène N’Diaye Karim » ou
  /// « Paris⇥N’DIAYE Jean », elle évinçait la lecture qui apprend le nom au
  /// dossier, et la pièce suivante le laissait en clair.
  bool _paireIsolee(String text, int debut, String entre, int fin) {
    bool prenom(String? mot) =>
        mot != null &&
        (frenchFirstNames.contains(mot.toLowerCase()) ||
            estPrenom(normName(mot)));
    return !entre.contains('\t') &&
        !prenom(_motColleAvant
            .firstMatch(text.substring(debut > 40 ? debut - 40 : 0, debut))
            ?.group(1)) &&
        !prenom(_motColleApres.matchAsPrefix(text, fin)?.group(1));
  }

  bool _patronymePlausible(String mot) {
    final bas = mot.toLowerCase();
    if (mot.length < 2) return false;
    if (estMotNeutre(bas)) return false;
    if (_motsEtablissement.contains(bas)) return false;
    return true;
  }

  static bool _estParticipe(String bas) =>
      formesEnE.contains(bas) ||
      motsEnE.contains(bas.replaceFirst(_accord, ''));

  static String _plie(String s) => normName(s).toLowerCase();
}
