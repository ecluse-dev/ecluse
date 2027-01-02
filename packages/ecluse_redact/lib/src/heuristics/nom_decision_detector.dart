import 'package:ecluse_core/ecluse_core.dart';

import 'adresse_detector.dart';
import 'mot_courant.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';

/// P2-1857 : un relevé de décisions nomme une personne sans civilité ni prénom
/// (« Zelgof propose », « Responsable : Zelgof ») ; la mesure P2-1848 la
/// trouvait en clair 2 800 fois sur 3 000.
///
/// Seules des tournures qui annoncent une personne sont lues, et seul un mot
/// absent du vocabulaire courant et de [_sujetsDeService] est pris ; devant un
/// verbe de décision, il doit en plus revenir dans le texte. La règle
/// « Nom : » en tête de ligne n'est pas retenue : elle masquait des dizaines
/// d'étiquettes.
///
/// **Rien n'est appris** : la confiance est faible et l'appelant tient ces
/// entités à l'écart du dossier, un service pris à tort (« Lingerie ») ne le
/// suit donc pas. Les autres mentions du mot sont masquées dans le même texte.
///
/// **Limites** (`LIMITES.md`) : un patronyme du vocabulaire courant, écrit tout
/// en capitales (les sigles de service ont la même forme) ou à particule
/// séparée (« Le Goff ») reste en clair.
List<DetectedEntity> nomsDeDecision(String texte) {
  final lus = <(int, String)>[
    for (final (i, tournure) in _tournures.indexed)
      for (final m in tournure.allMatches(texte))
        if (_peutEtreUnPatronyme(m.namedGroup('nom')!) &&
            (_tournuresDePersonne.contains(i) ||
                !AdresseDetector.estNomDeCommune(m.namedGroup('nom')!)))
          (i, m.namedGroup('nom')!),
  ];
  if (lus.isEmpty) return const [];
  final mentions = _motCapitalise.allMatches(texte).toList();
  final occurrences = <String, int>{};
  for (final m in mentions) {
    occurrences[m[0]!] = (occurrences[m[0]!] ?? 0) + 1;
  }
  // Devant un verbe de décision, le mot seul ne suffit pas (arbitrage du
  // pilote) : « Vaguemestre confirme » resterait sinon pris pour une personne.
  final noms = <String>{
    for (final (i, nom) in lus)
      if (i != _devantUnVerbe || (occurrences[nom] ?? 0) > 1) nom,
  };
  return [
    for (final m in mentions)
      if (noms.contains(m[0]))
        DetectedEntity(
          type: EntityType.nom,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.5,
        ),
  ];
}

/// Majuscule puis minuscules, en une ou plusieurs parties (« Ben-Zelgof »,
/// « O’Zelgof »). Trois caractères au moins.
const String _nom = r"(?<nom>(?=[\p{L}'’-]{3})"
    r"\p{Lu}(?:['’]\p{Lu})?\p{Ll}+(?:-\p{Lu}\p{Ll}+)*)";

const String _h = r'[ \t\u00A0\u202F]';

/// Début de texte, de ligne, de phrase ou de puce.
const String _debut = '(?:^|(?<=[.!?…]$_h)|(?<=[\\n•]))$_h*(?:[-–*•]$_h*)?';

const String _finDeMot = r'(?![\p{L}\p{N}_@-])';

/// Rangs, dans [_tournures], de « Responsable : » et « À faire ( » : ils
/// annoncent une personne. Ailleurs, une commune connue reste lisible
/// (arbitrage du pilote) : « Dole confirme la salle. » ; coût, un patronyme
/// homonyme d'une commune (« Roux propose ») y reste en clair.
const Set<int> _tournuresDePersonne = {2, 3};

/// Rang, dans [_tournures], de « X propose » : le nom n'est pris que s'il
/// revient ailleurs dans le texte. Connu du dossier, il est masqué avant cette
/// passe.
const int _devantUnVerbe = 0;

final List<RegExp> _tournures = [
  // « Zelgof propose », « Zelgof est d’accord ».
  '$_debut$_nom$_h+(?:propose|valide|demande|confirme|signale|'
      'indique|précise|annonce|suggère|prépare|'
      'est$_h+d[’\']accord)$_finDeMot',
  // « Zelgof s’en charge ».
  '$_debut$_nom$_h+s[’\']en$_h+charge$_finDeMot',
  // « Responsable : Zelgof ».
  '(?<![\\p{L}])[Rr]esponsable$_h*:$_h*$_nom$_finDeMot',
  // « À faire (Zelgof) ».
  '(?<![\\p{L}])[ÀAàa]$_h+faire$_h*\\($_h*$_nom$_h*\\)',
  // « (Zelgof, avant le 12/03) ».
  '\\($_h*$_nom$_h*,$_h*avant$_h+(?:le$_h+)?(?=\\p{N})',
  // « Pour Zelgof : … ».
  '${_debut}Pour$_h+$_nom$_h*:',
].map((m) => RegExp(m, unicode: true, multiLine: true)).toList();

final RegExp _motCapitalise = RegExp(
    r"(?<![\p{L}\p{M}\p{N}_@.-])\p{Lu}(?:['’]\p{Lu})?\p{Ll}+(?:-\p{Lu}\p{Ll}+)*"
    r'(?![\p{L}\p{M}\p{N}_@-])',
    unicode: true);

bool _peutEtreUnPatronyme(String mot) {
  final plat = _sansAccents(mot.toLowerCase());
  return !estMotNeutre(mot.toLowerCase()) &&
      !NameDetector.estGrammatical(mot.toLowerCase()) &&
      !_sujetsDeService.contains(plat) &&
      !NameDetector.estMotDuSoinOuDUsage(plat) &&
      !_specialite.hasMatch(plat) &&
      // « Aide-Soignante » : toutes les parties sont des mots courants.
      !plat.split('-').every((p) => estMotCourant(p, aussiEs: true));
}

String _sansAccents(String mot) => mot
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ùûü]'), 'u')
    .replaceAll('ç', 'c')
    .replaceAll('œ', 'oe');

/// « Néphrologie », « Cardiologue », « Pédopsychiatrie », « Ergothérapie ».
final RegExp _specialite =
    RegExp(r'(?:logie|logue|iatrie|iatre|therapie|graphie|phonie)$');

/// Services, fonctions, liens et sigles qui font, comme une personne, le sujet
/// d'une décision et que le vocabulaire courant ne porte pas (ils sont aussi au
/// fichier des noms). Sans accent, liste fermée.
final Set<String> _sujetsDeService =
    ('accueil agence aidant amicale autonomie cognition mobilite surveillance '
            'assurance avocat banque bilan blanchisserie bureau cadre caisse '
            'celle centre chacun chef commune conseil coordinateur creche cuisine '
            'curateur docteur docteure ecole economat equipe ergo fils fille '
            'foyer fratrie frere gendarmerie gouvernante greffe hopital huissier '
            'intendance jardin juge kine logistique madame mairie maison '
            'mandataire medecin mere merci meme monsieur notaire nouveau nul '
            'objectif parquet patient pere personne podologue pole police '
            'prefecture premier president professeur qualite radiologie '
            'residence rien seul soeur syndicat taxi tous tresorier tribunal '
            'tuteur universite vacataire voisin '
            'aes amp ars ash avs caf chsct cmp cmpp cpam csapa cse cvs dg dsi '
            'ehpad esat fam had ide idec iem ime itep mas mdph msa rh samsah samu '
            'sessad ssiad ssr udaf usld '
            'lundi mardi mercredi jeudi vendredi samedi dimanche '
            'janvier fevrier mars avril mai juin juillet aout septembre octobre '
            'novembre decembre noel paques '
            'elle elles lui eux nous vous ils '
            'cela ceci matin soir courrier compte devis douche chambre '
            'aile salle couloir ascenseur chaudiere panne stock linge '
            'draps chariot lit imprimante ordinateur mail message appel '
            'fiche note tableau calendrier agenda reservation retour '
            'depart conge audit avenant antenne collectif comite garde '
            'roulement conducteur jardinier cuisinier cuisiniere agent '
            'agente veilleur moniteur psychomotricien ouvrier gardien '
            'gardienne intervenant beneficiaire pensionnaire assureur '
            'rectorat academie urssaf inspection autorite partenaire '
            'transporteur traiteur boulanger opticien audioprothesiste '
            // Autres services et fonctions, valeurs qui ne sont personne,
            // rubriques, fêtes et organismes (sonde de #2544).
            'imagerie sterilisation reanimation hygieniste biomedical geriatre '
            'dietetique tutrice curatrice neant vacant vacante inconnu '
            'inconnue idem aucun aucune avis resumer information rappel '
            'memoire suite carnaval halloween toussaint ascension pentecote '
            'armistice aout carsat enedis grdf engie')
        .split(' ')
        .toSet();
