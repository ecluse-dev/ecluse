import 'package:ecluse_core/ecluse_core.dart';

import 'casse.dart';
import 'introducteur_nom_detector.dart';
import 'metier_patronyme_detector.dart';
import 'mot_courant.dart';
import 'name_detector.dart';
import 'prenom_insee_detector.dart';

/// Initiale et patronyme après un libellé qui annonce une personne (P2-147) :
/// « Présent : T. Lefèvre », « Présents : S. Verdier, K. Perrot et
/// A. Chevrier », « Rédacteur : É. Mérieux ».
///
/// Pourquoi un détecteur à part : `NameDetector` ne reconnaît une initiale
/// suivie d'un patronyme que si ce patronyme a déjà été établi par une mention
/// complète. Dans un compte rendu de réunion, la liste des présents est
/// souvent la seule mention. Mesure P2-89 : 402 caractères de noms en clair
/// sur le corpus adversarial, premier angle mort des heuristiques.
///
/// Prudence : le libellé doit figurer dans [_libelles] (« Annexe : A.
/// Introduction » ou « Article : L. 1110-4 » ne donnent rien), et le mot qui
/// suit l'initiale doit commencer par une majuscule et ne pas être un mot
/// outil (« Présent : A. Le reste… »). Casse ordinaire seulement : en
/// minuscules ou en capitales, `NomMinusculesDetector` couvre déjà ce cas
/// (P2-139).
final class InitialeLibelleDetector implements EntityDetector {
  const InitialeLibelleDetector();

  @override
  EntityType get type => EntityType.nom;

  /// Libellés de personne, sans accent obligatoire sur la première lettre.
  static const String _libelles =
      r'(?:Pr[ée]sente?s?|Excus[ée]e?s?|Absente?s?|R[ée]dacteur|R[ée]dactrice|'
      r'R[ée]dig[ée] par|Sign[ée]|Signataire|Auteur|Autrice|R[ée]f[ée]rente?s?|'
      r'Destinataires?|Interlocut(?:eur|rice)|Valid[ée] par|Vu par|'
      r'Copie [àa]|Participants?|Participantes?)';

  /// Libellés de signature ou d'envoi (P2-1235) : « Visa : A. du Plessac »,
  /// « Signature salarié : H. X », « À : S. X ». Trop courants sans leur
  /// deux-points (« De », « À ») : il est exigé. « Signature » admet jusqu'à
  /// trois mots en minuscules (« du responsable »).
  static const String _libellesAvecDeuxPoints =
      r"(?:Visa|Signature(?:[ \t]+(?:l['’])?[a-zà-öø-ÿ]+){0,3}|À|De)"
      r'(?=[ \t\u00A0\u202F]*:)';

  /// Rôles de la personne concernée (P2-1608, mesure P2-1600) : « Patient :
  /// J. Nom » partait en clair alors que « Patient : Nom » est masqué.
  static const String _rolesDeLaPersonne =
      r'(?:Patiente?|R[ée]sidente?|Usag(?:er|[èe]re)|Salari[ée]e?|Assur[ée]e?|'
      r'Allocataire|B[ée]n[ée]ficiaire|Demandeur|Demanderesse|D[ée]fendeur|'
      r'D[ée]fenderesse|Intim[ée]e?|Requ[ée]rante?|Appelante?|Pr[ée]venue?|'
      r'Plaignante?|Victime|T[ée]moin|Bailleur|Bailleresse|Locataire|'
      r'H[ée]riti(?:er|[èe]re)|Cr[ée]anci(?:er|[èe]re)|D[ée]bit(?:eur|rice)|'
      r'Tut(?:eur|rice)|Curat(?:eur|rice)|Mandataire)';

  /// Trente autres rôles (P2-1624, mesure P2-1622) : entourage, soignants,
  /// travail et droit.
  static const String _autresRoles =
      r'(?:Personne[ \t]+de[ \t]+confiance|Personne[ \t]+[àa][ \t]+pr[ée]venir|'
      r'M[ée]decin[ \t]+(?:traitant|coordonnateur)|Repr[ée]sentant[ \t]+l[ée]gal|'
      r'(?:Proche[ \t]+a|A)idant|Conjointe?|Enfant|P[èe]re|M[èe]re|Candidate?|'
      r'Agent|Stagiaire|Int[ée]rimaire|Employeur|[ÉE]l[èe]ve|B[ée]n[ée]vole|'
      r'Adh[ée]rent|Client|Avocat|Notaire|Infirmi[èe]re[ \t]+r[ée]f[ée]rente|'
      r'Aide-soignante|Assistante[ \t]+sociale|Chef[ \t]+de[ \t]+service|'
      r'Accompagnant|D[ée]funt)';

  /// En tête de ligne ou de puce, deux-points exigé : « Le patient : J. Nom »
  /// au fil d'une phrase n'est pas un champ.
  static RegExp _champ(String roles) => RegExp(
      '(?:^|\\n)[ \\t]*(?:[-–•*][ \\t]*)?$roles'
      '[ \\t\\u00A0\\u202F]*:[ \\t\\u00A0\\u202F]*'
      '((?:$_nom)(?:[ \\t]*(?:,|et)[ \\t]*$_nom)*)',
      multiLine: true);

  /// « J. Petit ZELGOF » (P2-1722) : quand le mot derrière l'initiale est une
  /// commune ou un mot courant, rien ne lisait le patronyme en capitales qui
  /// suit, et il partait en clair. Quatre capitales au moins : à trois, les
  /// sigles de soin sont trop nombreux pour une liste (19 masqués sur 40).
  /// Sur la même ligne seulement.
  static final RegExp _capitalesDerriere = RegExp(
      r"[ \t\u00A0\u202F]+((?:(?:DE[ \t]+LA|DE|DU|DES|LE|LA|VAN|VON)[ \t]+|[DL]['’])?"
      "([A-ZÀ-ÖØ-ÞŒ]{2,}(?:[-'’][A-ZÀ-ÖØ-ÞŒ]{2,})+|[A-ZÀ-ÖØ-ÞŒ]{4,}))"
      // « ZELGOF@exemple.fr » appartient au courriel.
      r'(?![\p{L}\p{N}@_]|[.+-][\p{L}\p{N}])',
      unicode: true);

  /// Patronyme en capitales qui suit [fin] (début, valeur), ou `null` : un
  /// sigle, une fonction, un mot courant ou une mention reste lisible.
  ///
  /// Rendu à part, jamais ajouté au nom qui précède : les gardes et la
  /// résolution des chevauchements, qui écartent une détection entière,
  /// emporteraient sinon ce qui était déjà masqué (« J. Petit MAIRE »).
  static (int, String)? _enCapitalesDerriere(String text, int fin) {
    final m = _capitalesDerriere.matchAsPrefix(text, fin);
    if (m == null) return null;
    final mot = m.group(2)!;
    final minuscules = mot.toLowerCase();
    if (NameDetector.estSigleExclu(mot) ||
        _motOutil(mot) ||
        _fonctions.contains(minuscules) ||
        estMotCourant(minuscules, aussiEs: true) ||
        _classements.contains(minuscules) ||
        _mentions.contains(minuscules) ||
        _etiquettes.contains(minuscules) ||
        // « CHAMBRE », « AOÛT » : les listes fermées de P2-1231.
        MetierPatronymeDetector.estOrdinaireDerriereRole(minuscules)) {
      return null;
    }
    final valeur = m.group(1)!;
    return (m.end - valeur.length, valeur);
  }

  /// Étiquettes de fiche et sigles de soin ou d'aide de quatre lettres ou
  /// plus, en capitales derrière un nom : « J. Petit RPPS ».
  static const Set<String> _etiquettes = {
    'rpps', 'mail', 'chambre', 'sexe', 'motif', 'aomi', 'dnid', 'mapa', //
  };

  static final RegExp _champDeRole = _champ(_rolesDeLaPersonne);
  static final RegExp _champAutreRole = _champ(_autresRoles);

  /// Mentions de formulaire (« Agent : N. Néant », « Aidant : R. Actif »),
  /// derrière les seuls [_autresRoles] : les appliquer aux rôles de P2-1608
  /// démasquerait un patient nommé « Connu » ou « Voir ». « M. Idem » est lu
  /// comme une civilité par ailleurs.
  static const Set<String> _mentions = {
    'néant', 'connu', 'actif', 'domicile', 'objet', 'définir', 'cours', //
    'voir', 'idem', 'préciser',
  };

  /// « Patient : E. Coli », « Victime : A. Grippe » : derrière un champ, ce
  /// qui suit l'initiale peut être un germe ou un virus. Liste fermée : un mot ordinaire (« Noir », « Petit ») y reste un patronyme.
  static const Set<String> _germesEtMaladies = {
    'aeruginosa', 'agalactiae', 'albicans', 'aureus', 'baumannii', //
    'catarrhalis', 'cloacae', 'coli', 'diff', 'difficile', 'enterica',
    'epidermidis', 'faecalis', 'faecium', 'fragilis', 'fumigatus', 'glabrata',
    'gondii', 'gonorrhoeae', 'influenzae', 'jejuni', 'jirovecii',
    'maltophilia', 'marcescens', 'meningitidis', 'mirabilis',
    'monocytogenes', 'oxytoca', 'perfringens', 'pertussis', 'pneumoniae',
    'pneumophila', 'pylori', 'pyogenes', 'saprophyticus', 'tetani',
    'tuberculosis', 'viridans', 'capitis', 'freundii', 'hominis', //
    'lamblia', 'morganii', 'mutans', 'vulgaris', //
    'grippe', 'covid', 'rougeole', 'varicelle', //
    // Groupe sanguin : « A. Positif ».
    'positif', 'négatif',
  };

  static final PrenomInseeDetector _prenomsInsee =
      PrenomInseeDetector(PrenomsInsee.integre());

  static final RegExp _unAutreMot =
      RegExp(r'[ \t\u00A0\u202F]+\p{L}', unicode: true);

  /// « J. France QUORVAUX » : « France » est le prénom d'un nom complet. Lu
  /// comme « initiale, patronyme », il faisait perdre « QUORVAUX », qui
  /// repartait en clair plus loin (sonde de #2264). La ligne est alors laissée
  /// aux détecteurs de noms.
  static bool _prenomDUnNom(String text, int debutMot, int finBloc) {
    if (_unAutreMot.matchAsPrefix(text, finBloc) == null) return false;
    final debutLigne = text.lastIndexOf('\n', debutMot) + 1;
    var finLigne = text.indexOf('\n', debutMot);
    if (finLigne < 0) finLigne = text.length;
    final ligne = text.substring(debutLigne, finLigne);
    return [
      ..._prenomsInsee.detect(ligne),
      ...const NameDetector().detect(ligne),
    ].any((e) =>
        // Le nom peut commencer après une particule : « J. de France X ».
        e.start >= debutMot - debutLigne &&
        e.start < finBloc - debutLigne &&
        e.end > finBloc - debutLigne);
  }

  /// Particule d'un nom derrière l'initiale (« A. du Plessac », « J. Le
  /// Gall »). Sans elle, la ligne n'était pas lue.
  static const String _particule =
      r'(?:(?:(?:de|De)[ \t]+(?:la|La)|du|Du|DU|de|De|DE|des|Des|le|Le|LE|la|La|LA|El|EL|Al|van|'
      r"Van|von|Von|Ben)[ \t]+|[dD]['’])";

  static const String _nom = r'[A-ZÀ-ÖØ-Ý]\.(?:-?[A-ZÀ-ÖØ-Ý]\.)?'
      r'[ \t\u00A0\u202F]?'
      '(?:$_particule){0,2}'
      r'[A-ZÀ-ÖØ-Ý](?:[a-zà-öø-ÿ]+|[A-ZÀ-ÖØ-Ý]{2,}(?![a-zà-öø-ÿ]))'
      r"(?:[-'’][A-ZÀ-ÖØ-Ý]?[a-zà-öø-ÿ]+)*";

  static final RegExp _ligne = RegExp(
      '(?:^|\\n)[ \\t]*(?:$_libelles|$_libellesAvecDeuxPoints)'
      '[ \\t\\u00A0\\u202F]*:?[ \\t\\u00A0\\u202F]*((?:$_nom)'
      '(?:[ \\t]*(?:,|et)[ \\t]*$_nom)*)',
      multiLine: true);

  static final RegExp _unNom = RegExp(_nom);

  /// P2-1697 (mesure `agent/specs/P2-1648.md`) : « Référent : ZELGOF J », le
  /// patronyme en capitales puis l'initiale, derrière un libellé et son
  /// deux-points. La valeur doit finir le champ.
  static final RegExp _nomPuisInitialeEnChamp = RegExp(
      '(?:^|\\n)[ \\t]*(?:[-–•*][ \\t]*)?'
      r'(?:Patiente?|R[ée]sidente?|Usag(?:er|[èe]re)|Nom|Salari[ée]e?|'
      r'R[ée]f[ée]rente?|Contact|Demandeur|Demanderesse)'
      '[ \\t\\u00A0\\u202F]*:[ \\t\\u00A0\\u202F]*'
      "((?:(?:DE[ \\t]+LA|DE|DU|LE|LA|VAN|VON)[ \\t]+|[DL]['’])?"
      "([A-ZÀ-ÖØ-ÞŒ]{2,}(?:[-'’][A-ZÀ-ÖØ-ÞŒ]{2,})*)"
      r'[ \t\u00A0]+[A-ZÀ-ÖØ-Þ](?:\.?-[A-ZÀ-ÖØ-Þ])?\.?)'
      r'(?=[ \t\u00A0]*(?:$|[\r\n,;(|\t]|[–—-][ \t]))',
      multiLine: true);

  /// Derrière un libellé, un mot en capitales suivi d'une lettre désigne aussi
  /// un classement : « BAT C », « CLASSE A ».
  static const Set<String> _classements = {
    'bat', 'bât', 'gr', 'grp', 'cat', 'bloc', 'uf', 'usld', 'ehpad', 'gir', //
    'aile', 'secteur', 'type', 'classe', 'niveau', 'gpe', 'ser', 'serv',
  };

  Iterable<(int, String)> _champsEnCapitales(String text) sync* {
    for (final m in _nomPuisInitialeEnChamp.allMatches(text)) {
      final valeur = m.group(1)!;
      final patronyme = m.group(2)!;
      final mot = patronyme.toLowerCase();
      if (mot.split(RegExp("[-'’]")).any((p) =>
              _classements.contains(p) || estMotCourant(p, aussiEs: true)) ||
          NameDetector.estSigleExclu(patronyme) ||
          MetierPatronymeDetector.pasUnNom.contains(mot) ||
          // Sans la particule : « DE ZELGOF J ».
          !IntroducteurNomDetector.nomDevantInitiale(
              '$patronyme ${valeur.substring(valeur.lastIndexOf(' ') + 1)}')) {
        continue;
      }
      yield (m.end - valeur.length, valeur);
    }
  }

  /// P2-1429 : « Élus présents : F. Zelgof (maire), S. Quorvaux ». Un libellé
  /// de liste précédé de trois mots au plus, en tête de ligne ; le deux-points
  /// est exigé. Entre deux noms, une parenthèse et le point-virgule sont admis.
  /// « Germes présents : E. Coli » n'annonce pas des personnes.
  static final RegExp _listeQualifiee = RegExp(
      '(?:^|\\n)[ \\t]*(?:[-–•*][ \\t]*)?'
      '(?!(?:[Gg]ermes?|[Bb]actéries?|[Ss]ouches?|[Ll]evures?|[Pp]arasites?|'
      '[Vv]accins?|[Vv]itamines?)[ \\t\\u00A0])'
      '(?:[A-Za-zÀ-ÖØ-öø-ÿ’\'-]+[ \\t\\u00A0]+){0,3}'
      '(?:[Pp]r[ée]sente?s?|[Ee]xcus[ée]e?s?|[Aa]bsente?s?|'
      '[Pp]articipante?s?|[Dd]estinataires?)'
      '(?:[ \\t]+excus[ée]e?s?)?'
      '[ \\t\\u00A0\\u202F]*:[ \\t\\u00A0\\u202F]*'
      '((?:$_nom)(?:$_entreDeuxNoms$_nom)*)',
      multiLine: true);

  static const String _entreDeuxNoms =
      r'(?:[ \t\u00A0\u202F]*\([^()\n]{0,40}\))?'
      r'[ \t\u00A0\u202F]*(?:,|;|et)[ \t\u00A0\u202F]*';

  // P2-1321 : compte rendu de réunion. Hors des libellés ci-dessus, « J. Nom »
  // restait en clair en puce, derrière un rôle, « Responsable : » ou « → ».

  /// Titre qui fait d'un texte un compte rendu.
  static final RegExp _compteRendu = RegExp(
      r'^[ \t]*(?:Compte[- ]rendu|COMPTE[- ]RENDU|Proc[èe]s-verbal|'
      r'Relev[ée] de (?:la r[ée]union|d[ée]cisions)|Pr[ée]sente?s?|'
      r'Excus[ée]e?s?|Absente?s? excus[ée]e?s?)\b',
      multiLine: true);

  /// Titre seul sur sa ligne : les lignes qui le suivent, jusqu'à la ligne
  /// vide, sont des places de personne.
  static final RegExp _titreDeListe =
      RegExp(r'^[ \t]*(?:Pr[ée]sente?s?|Excus[ée]e?s?|Absente?s? excus[ée]e?s?|'
          r'Relev[ée] de d[ée]cisions)[ \t\u00A0\u202F]*:?[ \t]*$');

  /// « J. Nom » en tête de ligne, de puce ou de cellule, suivi de ce qui suit
  /// une personne et non d'un autre mot.
  static final RegExp _enListe =
      RegExp('(?:^[ \\t]*(?:[-–•*][ \\t]*)?|[\\t|][ \\t]*)($_nom)'
          r'(?=[ \t\u00A0\u202F]*(?:$|[,(:;|\t—–]|\.[ \t]*$))');

  static final RegExp _lettreEnTete =
      RegExp(r'^[ \t]*(?:[-–•*][ \t]*)?([A-Z])\.');

  /// Derrière un rôle, « Responsable : », « Absents excusés : » ou « → ».
  static final RegExp _apresRole = RegExp(
      '(?:(?:^[ \\t]*(?:[-–•*][ \\t]*)?'
      '(?:(?:Vice-)?[Pp]r[ée]sidente?|Directeur|Directrice|Tr[ée]sori(?:er|[èe]re)|'
      'Secr[ée]taire|Charg[ée]e? de mission|Coordinat(?:eur|rice)|'
      'Infirmi(?:er|[èe]re)|Comptable|Cheffe?|R[ée]f[ée]rente?|Stagiaire|'
      'Animat(?:eur|rice|ion)|Rapporteure?|M[ée]decin|Psychologue|'
      'Pr[ée]sid[ée] par|Absente?s? excus[ée]e?s?)'
      // « Responsable de site », « Secrétaire de séance ».
      '(?:[ \\t]+[a-zà-öø-ÿ’\']+){0,3}'
      '[ \\t\u00A0\u202F]*:'
      '|Responsables?[ \\t\u00A0\u202F]*:|→)'
      '[ \\t\u00A0\u202F]*)($_nom)',
      multiLine: true);

  /// Une liste lettrée (« A. Budget », « B. Travaux ») n'est pas une liste de
  /// personnes : ces mots de document restent lisibles.
  static const Set<String> _motsDeDocument = {
    'annexe', 'annexes', 'introduction', 'conclusion', 'budget',
    'calendrier', //
    'planning', 'travaux', 'finances', 'divers', 'synthèse', 'objectifs',
    'contexte', 'devis', 'bilan', 'formation', 'sécurité', 'communication',
    'organisation', 'logistique', 'effectifs', 'horaires', 'inventaire',
  };

  static final RegExp _parenthese = RegExp(r'\([^()\n]*\)');

  List<(int, String)> _placesDeCompteRendu(String text) {
    if (!_compteRendu.hasMatch(text)) return const [];
    final places = <(int, String)>[];
    for (final m in _apresRole.allMatches(text)) {
      final nom = m.group(1)!;
      places.add((m.end - nom.length, nom));
    }
    var debut = 0;
    var dansLaListe = false;
    var decisions = false;
    final bloc = <(int, String)>[];
    // Lues sur toutes les lignes, même celles qui ne sont pas des noms : « - A.
    // Achat du four », « - B. Peinture ».
    final lettres = <String>[];
    void ferme() {
      // « - A. … », « - B. … » sous un relevé : une liste lettrée.
      final lettree = decisions &&
          lettres.length > 1 &&
          lettres[0] == 'A' &&
          lettres[1] == 'B';
      if (!lettree) places.addAll(bloc);
      bloc.clear();
      lettres.clear();
    }

    for (final ligne in text.split('\n')) {
      final nue = ligne.replaceFirst(RegExp(r'\r$'), '');
      if (_titreDeListe.hasMatch(nue)) {
        ferme();
        dansLaListe = true;
        decisions = nue.trimLeft().startsWith('Relev');
      } else if (nue.trim().isEmpty) {
        ferme();
        dansLaListe = false;
      } else if (dansLaListe) {
        final lettre = _lettreEnTete.firstMatch(nue);
        if (lettre != null) lettres.add(lettre.group(1)!);
        for (final m in _enListe.allMatches(nue)) {
          final nom = m.group(1)!;
          bloc.add((debut + m.start + m.group(0)!.length - nom.length, nom));
        }
      }
      debut += ligne.length + 1;
    }
    ferme();
    return places;
  }

  /// Mots outils écartés derrière une initiale. Lecture seule : sert au
  /// signalement des homonymes de patronymes (P2-316, `NameDetector`).
  static Set<String> get outilsEcartes => _outils;

  static const Set<String> _outils = {
    'Le', 'La', 'Les', 'Un', 'Une', 'De', 'Du', 'Des', 'Et', 'Ou', 'En', //
    'Au', 'Aux', 'Ce', 'Ces', 'Cette', 'Il', 'Elle', 'On', 'Par', 'Pour', //
  };

  static final RegExp _blancOuApostrophe = RegExp(r"[ \t\u00A0\u202F'’]+");

  /// « LE » vaut « Le » : le mot en capitales est admis derrière l'initiale.
  static bool _motOutil(String mot) =>
      _outils.contains(mot[0] + mot.substring(1).toLowerCase());

  static const Set<String> _fonctions = {
    'directeur', 'directrice', 'commission', 'président', 'présidente', //
    'secrétaire', 'chef', 'cheffe', 'gérant', 'gérante', 'trésorier',
    'trésorière', 'comptable', 'maire', 'juge', 'greffier', 'cadre', 'médecin',
  };

  @override
  List<DetectedEntity> detect(String text) {
    // P2-1697 : lu avant la garde de casse, « Patient : D'ALVOREC J » est en
    // capitales à lui seul.
    final out = <DetectedEntity>[
      for (final (debut, valeur) in _champsEnCapitales(text))
        DetectedEntity(
          type: EntityType.nom,
          start: debut,
          end: debut + valeur.length,
          value: valeur,
          confidence: 0.6,
        ),
    ];
    if (casseDuTexte(text) != CasseTexte.ordinaire) return out;
    final places = <(int, String)>[];
    for (final ligne in _ligne.allMatches(text)) {
      final liste = ligne.group(1)!;
      final base = ligne.end - liste.length;
      for (final m in _unNom.allMatches(liste)) {
        places.add((base + m.start, m.group(0)!));
      }
    }
    final autres = <(int, String)>[..._placesDeCompteRendu(text)];
    // Patronymes en capitales (P2-1722), rangés par début du nom qui précède.
    final capitales = <int, (int, String)>{};
    for (final champ in [
      ..._champDeRole.allMatches(text),
      ..._champAutreRole.allMatches(text),
    ]) {
      final autreRole = champ.pattern == _champAutreRole;
      final liste = champ.group(1)!;
      final base = champ.end - liste.length;
      for (final m in _unNom.allMatches(liste)) {
        final nom = m.group(0)!;
        final patronyme = nom.substring(nom.lastIndexOf('.') + 1).trimLeft();
        final fin = base + m.end;
        final mot = patronyme.trim().toLowerCase();
        if (!_germesEtMaladies.contains(mot) &&
            !(autreRole && _mentions.contains(mot)) &&
            !_prenomDUnNom(text, fin - patronyme.length, fin)) {
          autres.add((base + m.start, nom));
          final suite = _enCapitalesDerriere(text, fin);
          if (suite != null) capitales[base + m.start] = suite;
        }
      }
    }
    for (final ligne in _listeQualifiee.allMatches(text)) {
      final liste = ligne.group(1)!;
      final base = ligne.end - liste.length;
      // Une parenthèse est une fonction ou un service, pas un nom de la liste.
      final sans =
          liste.replaceAllMapped(_parenthese, (m) => ' ' * m.group(0)!.length);
      for (final m in _unNom.allMatches(sans)) {
        autres.add((base + m.start, m.group(0)!));
      }
    }
    for (final (debut, nom) in autres) {
      final mot = nom.substring(nom.lastIndexOf('.') + 1).trim().toLowerCase();
      if (!_motsDeDocument.contains(mot) && !places.any((p) => p.$1 == debut)) {
        places.add((debut, nom));
      }
    }
    places.sort((a, b) => a.$1.compareTo(b.$1));
    for (final (debut, nom) in places) {
      final patronyme = nom.substring(nom.lastIndexOf('.') + 1).trimLeft();
      if (_motOutil(patronyme)) continue;
      // « J. Le Directeur » : derrière une particule, un nom commun reste
      // lisible.
      final mots = patronyme.split(_blancOuApostrophe);
      if (mots.length > 1 &&
          (_motOutil(mots.last) ||
              _fonctions.contains(mots.last.toLowerCase()) ||
              MetierPatronymeDetector.pasUnNom
                  .contains(mots.last.toLowerCase()))) {
        continue;
      }
      out.add(DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: debut + nom.length,
        value: nom,
        confidence: 0.6,
      ));
      // Confiance 0,5 : masqué, jamais appris par le dossier.
      if (capitales[debut] case (final suite, final valeur)) {
        out.add(DetectedEntity(
          type: EntityType.nom,
          start: suite,
          end: suite + valeur.length,
          value: valeur,
          confidence: 0.5,
        ));
      }
    }
    return out;
  }
}
