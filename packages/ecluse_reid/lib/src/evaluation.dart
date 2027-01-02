import 'package:ecluse_reference/ecluse_reference.dart';

import 'birth_dates.dart';
import 'estimator.dart';
import 'honesty.dart';
import 'indices_medico_social.dart';
import 'labels.dart';
import 'qi.dart';
import 'qi_extraction.dart';
import 'pathologie_extraction.dart';
import 'risk_band.dart';

/// Issue d'une évaluation (P2-03b). Trois états explicites, jamais confondus :
/// l'absence d'évaluation n'est pas un risque faible (règle 4 de CLAUDE.md).
enum EvaluationStatut {
  /// F a pu être estimé : voir [Evaluation.estimate].
  evalue,

  /// Aucun quasi-identifiant détecté. **Ce n'est pas un risque faible** : rien
  /// n'a été évalué.
  aucunQi,

  /// Des QI sont présents mais F ne peut pas être estimé : voir
  /// [Evaluation.motifs] (motifs lisibles).
  nonEvaluable,
}

/// Indice resté dans le texte que l'estimation ne compte pas (P2-1452). Seul
/// le type sort, jamais la valeur.
enum TypeNonCompte {
  codePostal,
  lieuDit,
  anneeDeNaissance,
  metier,
  metierPasse,
  maladie,
  medicoSocial;

  /// Nom du type, à l'usage des notes.
  String get libelle => switch (this) {
        codePostal => 'code postal',
        lieuDit => 'lieu-dit',
        anneeDeNaissance => 'année de naissance',
        metier => 'métier hors liste',
        metierPasse => 'ancien métier',
        maladie => 'maladie rare ou désignée par un nom propre',
        medicoSocial => 'fonction ou mesure du médico-social',
      };
}

/// Résultat **total** d'une évaluation : produit pour toute entrée, sans
/// exception.
///
/// Se distingue de [estimate] et de `ReidLoop`, qui lèvent `ArgumentError`
/// pour les entrées qu'ils ne savent pas traiter et dont le comportement n'a
/// pas changé.
class Evaluation {
  const Evaluation({
    required this.statut,
    required this.notes,
    this.qis = const [],
    this.spans = const [],
    this.estimate,
    this.motifs = const [],
    this.avertissements = const [],
    this.indicesNonChiffres = const [],
    this.indicesNonComptes = const [],
    this.metiersNonComptes = const [],
  });

  final EvaluationStatut statut;

  /// QI retenus pour l'estimation (dédoublonnés : une même commune citée deux
  /// fois compte une fois).
  final List<Qi> qis;

  /// QI repérés dans le texte, avec position. Vide pour [evaluateQis].
  final List<QiSpan> spans;

  /// L'estimation, seulement si [statut] est [EvaluationStatut.evalue].
  final ReidEstimate? estimate;

  /// Pourquoi l'évaluation est impossible, seulement si [statut] est
  /// [EvaluationStatut.nonEvaluable].
  final List<String> motifs;

  /// Avertissements sur une évaluation faite (lieux ambigus).
  final List<String> avertissements;

  /// Indices du médico-social (fonctions de la liste fermée, mesure de
  /// protection) repérés dans le texte (P2-471). **Non chiffrés** : aucune
  /// donnée d'effectifs, ils n'entrent ni dans [qis] ni dans [estimate] et ne
  /// changent pas [statut] ; un texte « aucun QI » peut donc en porter. Type
  /// et position seulement, jamais le texte. Vide pour [evaluateQis].
  final List<IndiceMedicoSocial> indicesNonChiffres;

  /// Types d'indices vus dans le texte et absents de l'estimation (P2-1452).
  /// Tant qu'il y en a, [estimate] n'est jamais « faible » : au mieux
  /// « moyen », et la dernière des [notes] le dit.
  final List<TypeNonCompte> indicesNonComptes;

  /// Les métiers restés hors du calcul ([TypeNonCompte.metier],
  /// [TypeNonCompte.metierPasse]), « ancien » compris, pour les citer avec les
  /// indices restés visibles (P2-1822). Même forme que [spans], sans QI ; vide
  /// hors d'une évaluation faite.
  final List<QiSpan> metiersNonComptes;

  /// Contrat d'honnêteté (spec §6), **toujours en premier**, quel que soit le
  /// statut.
  final List<String> notes;
}

const String _noteAucunQi =
    'Aucun quasi-identifiant (profession de santé, lieu, âge) détecté : ce '
    "n'est pas un risque faible, c'est une absence d'évaluation. Un texte peut "
    'rester ré-identifiant par des indices que cette estimation ne couvre pas.';

/// Motif de P2-1454. Fixe : aucune valeur du texte.
const String motifPlusieursPersonnes =
    'indices répartis entre plusieurs personnes (la personne décrite et un '
    'proche) : l\'estimation suppose une seule personne';

String _libelles(EcluseReference ref, Iterable<Qi> qis) =>
    qis.map((q) => qiValueLabel(ref, q)).join(', ');

/// Évalue le risque de ré-identification d'un texte : extrait les QI avec
/// leur position ([extractQiSpans]) puis les estime ([evaluateQis]).
///
/// Un indice visible mais non compté ([TypeNonCompte]) interdit la bande
/// « faible » (P2-1452) : F est alors surestimé, et le dire « faible » serait
/// promettre ce qui n'a pas été vérifié. F, lui, n'est pas modifié.
///
/// Avec [dateDeReference] (fournie par l'appelant, jamais l'horloge), une
/// année de naissance donne une tranche d'âge (P2-1514). Sans elle, elle n'est
/// pas comptée et le résultat le dit.
///
/// Ne lève jamais pour une entrée de l'utilisateur (texte quelconque).
Evaluation evaluateText(EcluseReference ref, String text,
    {ReferenceDate? dateDeReference}) {
  var base = _evaluerTexte(ref, text, dateDeReference);
  final sansDate = dateDeReference == null;
  if (sansDate &&
      base.statut == EvaluationStatut.aucunQi &&
      ditUneAnneeDeNaissance(text)) {
    base = Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      spans: base.spans,
      motifs: const [_motifSansDate],
      avertissements: base.avertissements,
      notes: honestyNotes(upperBound: false),
    );
  }
  if (base.statut == EvaluationStatut.evalue &&
      _repartisEntrePersonnes(text, base.spans)) {
    base = Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      qis: base.qis,
      spans: base.spans,
      motifs: const [motifPlusieursPersonnes],
      avertissements: base.avertissements,
      notes: honestyNotes(upperBound: false),
    );
  }
  final indices = extraireIndicesMedicoSocial(text);
  final metiers = <QiSpan>[];
  final nonComptes = base.statut == EvaluationStatut.evalue
      ? _nonComptes(ref, text, base.spans, indices, metiers)
      : const <TypeNonCompte>[];
  if (indices.isEmpty && nonComptes.isEmpty && metiers.isEmpty) return base;
  return Evaluation(
    statut: base.statut,
    qis: base.qis,
    spans: base.spans,
    estimate: nonComptes.isEmpty ? base.estimate : _sansFaible(base.estimate),
    motifs: base.motifs,
    avertissements: base.avertissements,
    indicesNonChiffres: indices,
    indicesNonComptes: nonComptes,
    metiersNonComptes: metiers,
    notes: [
      ...base.notes,
      if (indices.isNotEmpty) noteIndicesNonChiffres(indices),
      if (nonComptes.isNotEmpty)
        'Resté dans le texte et ce n\'est pas compté : '
            '${nonComptes.map((t) => t.libelle).join(', ')}. Le risque est '
            'au mieux « moyen », jamais « faible ».'
            '${sansDate && nonComptes.contains(TypeNonCompte.anneeDeNaissance) ? ' Aucune date de référence fournie : '
                'aucun âge n\'est tiré d\'une année de naissance.' : ''}',
    ],
  );
}

/// Un proche **sujet** de sa phrase : « Son fils habite… », « , et sa femme,
/// elle, a… ». En tête de phrase ou après « et », « mais », « tandis que »,
/// puis un verbe de résidence, de métier ou d'âge. « vit avec son fils », « son
/// fils vit avec elle », « son fils a signalé » ou « voit son fils à Dole » n'en
/// sont pas : l'indice qui suit peut être celui de la
/// personne décrite (P2-1454).
final RegExp _procheSujet = _motif(
  r'(?:^|[.!?;\n]|,[ \t\u00A0]*(?:et|mais|tandis[ \t\u00A0]+que|alors'
  r'[ \t\u00A0]+que))[ \t\r\u00A0]*'
  r'(?:[Ss]on|[Ss]a|[Ll]eur|[Mm]on|[Mm]a)[ \t\u00A0]+'
  r'(?:fils|fille|mari|femme|[ée]pouse|[ée]poux|conjointe?|compagnon|compagne|'
  r'p[èe]re|m[èe]re|fr[èe]re|s(?:œ|oe)ur|petit-fils|petite-fille|neveu|'
  r'ni[èe]ce|voisine?)'
  r'(?:[ \t\u00A0]+(?:\[[^\]\n]{1,40}\]|\p{Lu}[\p{L}-]{0,40})){0,2}'
  r'(?:[ \t\u00A0]*,[^,.;!?\n]{1,30},)?'
  r'[ \t\u00A0]+(?:(?:habite|vit|r[ée]side|demeure|travaille|exerce)'
  r'(?![ \t\u00A0]+(?:avec|chez)(?![\p{L}]))'
  r'|a(?=[ \t\u00A0]+\d{1,3}[ \t\u00A0]+ans)'
  r'|est(?=[ \t\u00A0]+(?:[aâ]g[ée]e?|domicili[ée]e?|install[ée]e?|'
  r'pharmacien|m[ée]decin|infirmi|aide-soignant|kin[ée]|dentiste|sage-femme|'
  r'p[ée]diatre|cardiologue|pneumologue|psychiatre)))'
  r'(?![\p{L}\p{N}-])',
  casse: true,
);

/// Ce qui rend la parole à une autre personne : la fin de la phrase, ou
/// « et elle », « , il ».
final RegExp _finDuProche = _motif(
  r'[.!?;\n]|(?:,|[ \t\u00A0]et)[ \t\u00A0]+(?:elle|il)(?![\p{L}\p{N}])',
);

/// Des indices dans la phrase d'un proche **et** d'autres en dehors : ils ne
/// décrivent pas une seule personne. Cas sûr seulement : tout du côté du
/// proche, ou tout de l'autre, reste évalué.
bool _repartisEntrePersonnes(String text, List<QiSpan> spans) {
  final segments = <(int, int)>[];
  for (final m in _procheSujet.allMatches(text)) {
    if (segments.isNotEmpty && m.end <= segments.last.$2) continue;
    final suite = _finDuProche.allMatches(text, m.end).iterator;
    segments
        .add((m.start, suite.moveNext() ? suite.current.start : text.length));
  }
  if (segments.isEmpty) return false;
  var dedans = false;
  var dehors = false;
  var i = 0;
  // Les QI sont triés par position, les segments aussi : une seule passe.
  for (final s in spans) {
    while (i < segments.length && segments[i].$2 <= s.start) {
      i++;
    }
    if (i < segments.length && s.start >= segments[i].$1) {
      dedans = true;
    } else {
      dehors = true;
    }
    if (dedans && dehors) return true;
  }
  return false;
}

ReidEstimate? _sansFaible(ReidEstimate? e) =>
    e == null || e.band != RiskBand.faible
        ? e
        : ReidEstimate(e.f, RiskBand.moyen, e.dominant, e.upperBound, e.notes);

const _avantMot = r'(?<![\p{L}\p{N}])';
const _apresMot = r'(?![\p{L}\p{N}])';

RegExp _motif(String corps, {bool casse = false}) =>
    RegExp(corps, unicode: true, caseSensitive: casse);

/// Cinq chiffres dont les deux premiers sont un département, ni collés à un
/// autre nombre, ni suivis d'une unité, ni précédés d'un numéro de pièce.
final RegExp _codePostal = _motif(
  r'(?<![\p{L}\p{N}.,/-])(?:0[1-9]|[1-8]\d|9[0-5]|97[1-6]|98\d)\d{2,3}'
  r'(?<=(?<!\d)\d{5})(?![\p{N}\p{L}]|[.,/-]\d)'
  '(?![ \\t\\u00A0]*(?:€|(?:euros?|eur|ui|mg|g|kg|ml|cl|l|km|m|h|pas|'
  'personnes|habitants|exemplaires)$_apresMot))',
);

final RegExp _numeroDePiece = _motif(
  r'(?:n°|num[ée]ro|r[ée]f(?:\.|[ée]rence)?|dossier|facture|matricule)'
  r'[ \t\u00A0:]*$',
);

final RegExp _lieuDit = _motif(
  '$_avantMot(?:hameau|lieu[- ]?dit)$_apresMot',
);

/// « né en 1944 ». Une structure « née en 1987 » n'est pas une personne.
final RegExp _anneeNaissance = _motif(
  '$_avantMot(?:née?|né\\(e\\))[ \\t\\u00A0]+en[ \\t\\u00A0]+'
  '(?:19|20)\\d\\d$_apresMot',
);

final RegExp _structure = _motif(
  '(?:association|soci[ée]t[ée]|entreprise|structure|fondation|maison|'
  'coop[ée]rative|marque)(?:[ \\t\\u00A0]+(?:est|a[ \\t\\u00A0]+[ée]t[ée]))?'
  '[ \\t\\u00A0]*\$',
);

/// Liste **fermée** de métiers. Ceux que l'extraction compte déjà (treize
/// spécialités, quatre professions) y sont aussi : ils ne sont signalés que
/// s'ils sont anciens, ou si l'extraction ne les a pas retenus.
final RegExp _metiers = _motif(
  '$_avantMot(?:'
  'pharmacien(?:ne)?|boulang(?:er|ère)|instituteur|institutrice|professeure?|'
  'enseignante?|notaire|avocate?|fact(?:eur|rice)|agricult(?:eur|rice)|'
  'maçonne?|menuisi(?:er|ère)|plombi(?:er|ère)|[ée]lectricien(?:ne)?|'
  'bouch(?:er|ère)|coiffeu(?:r|se)|cuisini(?:er|ère)|'
  'infirmi(?:er|ère)|aide-soignante?|m[ée]decin|chirurgien(?:ne)?|dentiste|'
  'sage-femme|kin[ée]sith[ée]rapeute|psychologue|orthophoniste|'
  'ambulanci(?:er|ère)|brancardi(?:er|ère)|gendarme|polici(?:er|ère)|'
  'pompi(?:er|ère)|maire|cur[ée]|pr[êe]tre|ouvri(?:er|ère)|artisane?|'
  'commerçante?|comptable|chauffeu(?:r|se)|v[ée]t[ée]rinaire|architecte|'
  'ing[ée]nieure?|garagiste|m[ée]canicien(?:ne)?|horlog(?:er|ère)|'
  'fromag(?:er|ère)|vigneronne?|posti(?:er|ère)'
  ')s?$_apresMot',
);

/// Le métier d'un tiers (« son médecin », « chez le dentiste »).
final RegExp _metierDAutrui = _motif(
  '$_avantMot(?:son|sa|ses|mon|ma|mes|votre|vos|leur|leurs|'
  '(?:chez|voir|voit|vu|avec)[ \\t\\u00A0]+(?:le|la|un|une|l[’\']))'
  '[ \\t\\u00A0]*\$',
);

/// « la cuisinière à gaz », « l'infirmière passe », « l'infirmière de
/// l'équipe » : un objet, ou un intervenant.
final RegExp _pasUnePersonneDecrite = _motif(
  '^[ \\t\\u00A0]+(?:à|au|[àa][ \\t\\u00A0]+gaz|passe|passera|vient|'
  'viendra|intervient|de[ \\t\\u00A0]+l[’\']équipe)$_apresMot',
);

final RegExp _metierAncien = _motif(
  '$_avantMot(?:ancien(?:ne)?|retrait[ée]e?|ex-)[ \\t\\u00A0]*\$',
);

/// Éponymes courants qui ne désignent pas une maladie rare.
const _eponymesCourants = {'alzheimer', 'parkinson', 'crohn'};

final RegExp _maladieNommee = _motif(
  r'(?<![\p{L}\p{N}])(?:[Mm]aladie|[Ss]yndrome|[Mm]yopathie|[Cc]hor[ée]e|'
  r'[Aa]taxie|[Dd]ystrophie)[ \t\u00A0]+(?:de[ \t\u00A0]+|d'
  "[’'])"
  r'(\p{Lu}[\p{L}-]+)',
  casse: true,
);

/// Quand citer un métier (P2-1822). Citer à tort est pire que ne rien citer :
/// le métier n'est cité que s'il est **dit de la personne** : « Profession :
/// X », « métier : X », « ancien·ne X », « X retraité·e », « X à la
/// retraite », « travaille comme X ». Un métier seul derrière un âge, un
/// domicile ou un nom est le plus souvent celui d'un intervenant. Le score,
/// lui, compte le métier comme avant.
final RegExp _etiquetteMetier = _motif(
  r'(?:^|[.;,][ \t]*)(?:[-•*][ \t]*)?(?:[Pp]rofession|[Mm][ée]tier)[ \t]*:'
  r'[ \t]*$',
  casse: true,
);

final RegExp _travailleComme = _motif(
  r'(?<![\p{L}])[Tt]ravaill(?:e|ait|é)[ \t]+comme[ \t]+$',
  casse: true,
);

/// Devant « ancien·ne X » ou « X retraité·e » : le début de la phrase ou une
/// virgule. « un ancien maire », « son ancienne infirmière » n'en sont pas.
final RegExp _apposition = _motif(r'(?:^|,[ \t]*)$');

final RegExp _retraite = _motif(
  r'^[ \t]+(?:à la retraite|retraitée?)(?![\p{L}])',
);

final RegExp _finDuMetier = _motif(r'^[ \t\r]*(?:$|[.,;)\n])');

final RegExp _suiteDeTravaille = _motif(
  r'^[ \t]+(?:à|au|aux|dans|chez|depuis|en)(?![\p{L}])',
);

/// Un proche dans la phrase : le métier peut être le sien.
final RegExp _procheCite = _motif(
  '$_avantMot(?:son|sa|ses|mon|ma|mes|leur|leurs|fils|fille|mari|[ée]pouse|'
  '[ée]poux|conjointe?|compagnon|compagne|p[èe]re|m[èe]re|fr[èe]re|'
  's(?:œ|oe)ur|voisine?|aidante?|neveu|ni[èe]ce|gendre)$_apresMot',
);

/// Une personne nommée : avec deux dans la phrase, on ne sait pas de qui est
/// le métier.
final RegExp _personneNommee = _motif(
  r'(?:(?<![\p{L}])(?:M\.|Mme|Mlle|Monsieur|Madame|Dr|Pr\.?) ?)?'
  r'\[NOM[^\]\n]{0,30}\](?: \[NOM[^\]\n]{0,30}\])*'
  r'|(?<![\p{L}])(?:M\.|Mme|Mlle|Monsieur|Madame|Dr) ',
  casse: true,
);

/// « M. X, ancien maire, a vu la patiente » : le métier est celui de M. X.
final RegExp _patient = _motif(
  '$_avantMot(?:[Pp]atiente?|[Rr][ée]sidente?)$_apresMot',
  casse: true,
);

/// Fin d'une phrase ; le point de « M. » n'en est pas une.
final RegExp _finDePhrase = _motif(
  r'(?<!(?<![\p{L}])M)[.!?;\n]',
  casse: true,
);

/// Au-delà, la phrase n'est pas relue : le coût reste celui du texte, et non
/// « métiers × longueur de la ligne ».
const _porteeCitation = 120;

/// Vrai si le métier en [start]..[end] ([start] à « ancien » s'il y en a un)
/// est dit de la personne.
bool _citable(String text, int start, int end, {required bool ancien}) {
  final debut = start > _porteeCitation ? start - _porteeCitation : 0;
  final fin =
      end + _porteeCitation < text.length ? end + _porteeCitation : text.length;
  final avantBrut = text.substring(debut, start).replaceAll('\u00A0', ' ');
  var coupe = -1;
  for (final m in _finDePhrase.allMatches(avantBrut)) {
    coupe = m.end;
  }
  if (coupe < 0 && debut > 0) return false;
  final avant = avantBrut.substring(coupe < 0 ? 0 : coupe).trimLeft();
  final apres = text.substring(end, fin).replaceAll('\u00A0', ' ');
  final suite = _finDePhrase.firstMatch(apres);
  final phrase = '$avant${text.substring(start, end)}'
      '${apres.substring(0, suite?.start ?? apres.length)}';
  final nommees = _personneNommee.allMatches(phrase).length;
  if (_procheCite.hasMatch(phrase) ||
      nommees > 1 ||
      (nommees == 1 && _patient.hasMatch(phrase))) {
    return false;
  }
  final retraite = _retraite.firstMatch(apres);
  final reste = apres.substring(retraite?.end ?? 0);
  final clos = _finDuMetier.hasMatch(reste);
  if (_etiquetteMetier.hasMatch(avant)) return clos;
  if (_travailleComme.hasMatch(avant)) {
    return clos || _suiteDeTravaille.hasMatch(reste);
  }
  // Derrière « Présents : » ou « Aidant : », ce n'est pas la personne.
  return (ancien || retraite != null) &&
      clos &&
      !avantBrut.substring(avantBrut.lastIndexOf('\n') + 1).contains(':') &&
      _apposition.hasMatch(avant);
}

String _avant(String text, int fin) =>
    text.substring(fin > 40 ? fin - 40 : 0, fin);

List<TypeNonCompte> _nonComptes(
    EcluseReference ref,
    String text,
    List<QiSpan> spans,
    List<IndiceMedicoSocial> indices,
    List<QiSpan> metiers) {
  final vus = <TypeNonCompte>{
    if (indices.isNotEmpty) TypeNonCompte.medicoSocial,
  };
  if (_codePostal
      .allMatches(text)
      .any((m) => !_numeroDePiece.hasMatch(_avant(text, m.start)))) {
    vus.add(TypeNonCompte.codePostal);
  }
  if (_lieuDit.hasMatch(text)) vus.add(TypeNonCompte.lieuDit);
  // Avec un âge compté, l'année de naissance n'apprend presque rien de plus.
  if (!spans.any((s) => s.type == QiType.age) &&
      _anneeNaissance
          .allMatches(text)
          .any((m) => !_structure.hasMatch(_avant(text, m.start)))) {
    vus.add(TypeNonCompte.anneeDeNaissance);
  }
  // Triés une fois et parcourus avec les métiers : un long texte ne coûte pas
  // « métiers × quasi-identifiants ».
  final professions = [
    for (final s in spans)
      if (s.type == QiType.profession) s,
  ]..sort((a, b) => a.start.compareTo(b.start));
  // « cure » est un soin, pas un curé.
  void cite(int start, RegExpMatch m, {bool ancien = false}) {
    if (m[0]!.toLowerCase().startsWith('cure') ||
        !_citable(text, start, m.end, ancien: ancien)) {
      return;
    }
    metiers.add(QiSpan(
        type: QiType.profession,
        start: start,
        end: m.end,
        text: text.substring(start, m.end)));
  }

  var i = 0;
  for (final m in _metiers.allMatches(text)) {
    final avant = _avant(text, m.start);
    if (_metierDAutrui.hasMatch(avant)) continue;
    final ancien = _metierAncien.firstMatch(avant);
    while (i < professions.length && professions[i].end <= m.start) {
      i++;
    }
    final compte = i < professions.length && professions[i].start < m.end;
    if (ancien != null) {
      vus.add(TypeNonCompte.metierPasse);
      // Compté parmi les indices : pas cité une seconde fois.
      if (!compte) {
        cite(m.start - (avant.length - ancien.start), m, ancien: true);
      }
      continue;
    }
    final fin = m.end + 20 < text.length ? m.end + 20 : text.length;
    if (_pasUnePersonneDecrite.hasMatch(text.substring(m.end, fin))) {
      // « à la retraite », « travaille comme X à » : dit de la personne,
      // cité sans rien changer à la bande.
      if (!compte) cite(m.start, m);
      continue;
    }
    if (!compte) {
      vus.add(TypeNonCompte.metier);
      cite(m.start, m);
    }
  }
  final catalogue = ref.rareDiseases.isLoaded ? ref.rareDiseases : null;
  if (_maladieNommee
          .allMatches(text)
          .any((m) => !_eponymesCourants.contains(m.group(1)!.toLowerCase())) ||
      extrairePathologies(text, catalogue: catalogue)
          .any((p) => p.rattachee && p.source == 'orphanet')) {
    vus.add(TypeNonCompte.maladie);
  }
  return [
    for (final t in TypeNonCompte.values)
      if (vus.contains(t)) t,
  ];
}

const String _motifSansDate =
    'année de naissance repérée, sans date de référence : aucun âge n\'en est '
    'tiré';

Evaluation _evaluerTexte(
    EcluseReference ref, String text, ReferenceDate? dateDeReference) {
  final extraction =
      extractQiSpans(ref, text, dateDeReference: dateDeReference);
  final inutilisables = extraction.spans.where((s) => s.qi == null).toList();
  return _evaluer(
    ref,
    extraction.spans,
    [
      for (final s in extraction.spans)
        if (s.qi != null) s.qi!
    ],
    extraction.avertissements,
    [
      for (final s in inutilisables)
        'lieu « ${s.text} » ambigu (${s.candidats.length} communes de ce nom) '
            "et aucune n'a de population connue : le cas prudent est "
            'indéterminable',
    ],
  );
}

/// Évalue une combinaison de QI **structurés** (sans texte). Mêmes règles et
/// mêmes statuts que [evaluateText].
Evaluation evaluateQis(
  EcluseReference ref,
  List<Qi> qis, {
  List<String> avertissements = const [],
}) =>
    _evaluer(ref, const [], qis, avertissements, const []);

Evaluation _evaluer(
  EcluseReference ref,
  List<QiSpan> spans,
  List<Qi> qisBruts,
  List<String> avertissements,
  List<String> motifsPrealables,
) {
  // Une même valeur citée deux fois n'est pas un doublon.
  final qis = <Qi>[];
  for (final q in qisBruts) {
    if (!qis.contains(q)) qis.add(q);
  }

  if (qis.isEmpty && motifsPrealables.isEmpty) {
    return Evaluation(
      statut: EvaluationStatut.aucunQi,
      spans: spans,
      avertissements: avertissements,
      notes: honestyNotes(upperBound: false, extra: const [_noteAucunQi]),
    );
  }

  final motifs = <String>[...motifsPrealables];

  // L'estimation suppose UNE personne (une profession, un lieu, un âge).
  const pluriel = {
    QiType.profession: 'professions',
    QiType.lieu: 'lieux',
    QiType.age: 'âges',
  };
  for (final type in QiType.values) {
    final dumeme = qis.where((q) => q.type == type).toList();
    if (dumeme.length > 1) {
      motifs.add('plusieurs ${pluriel[type]} détectés '
          '(${_libelles(ref, dumeme)}) : l\'estimation suppose une seule '
          'personne');
    }
  }

  final lieux = qis.where((q) => q.type == QiType.lieu).toList();
  final aProfession = qis.any((q) => q.type == QiType.profession);
  final lieuUtile = lieux.any((q) => q.level == 0 || q.level == 1);
  if (aProfession && !lieuUtile) {
    motifs.add('profession sans lieu : une commune ou un département est '
        'requis pour retrouver les effectifs de la profession');
  }

  if (motifs.isNotEmpty) {
    return Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      qis: qis,
      spans: spans,
      motifs: motifs,
      avertissements: avertissements,
      notes: honestyNotes(upperBound: false),
    );
  }

  final ReidEstimate e;
  try {
    e = estimate(ref, qis);
  } on ArgumentError catch (err) {
    // Filet : tout refus de l'estimateur devient un motif, jamais une
    // exception (population absente, niveau de lieu non calculable, code de
    // profession inconnu…).
    return Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      qis: qis,
      spans: spans,
      motifs: [_motifRefus(ref, qis, err)],
      avertissements: avertissements,
      notes: honestyNotes(upperBound: false),
    );
  }
  if (e.f <= 0) {
    final nulle = _lieuxSansPopulation(ref, qis).where((c) => c.pmun == 0);
    return Evaluation(
      statut: EvaluationStatut.nonEvaluable,
      qis: qis,
      spans: spans,
      motifs: [
        if (nulle.isNotEmpty)
          'lieu « ${nulle.first.libelle} » : population légale nulle, F '
              "n'est pas défini"
        else
          "l'effectif estimé est nul (${_libelles(ref, qis)}) : âge, lieu ou "
              "profession hors des données de référence, F n'est pas défini",
      ],
      avertissements: avertissements,
      notes: honestyNotes(upperBound: false),
    );
  }
  // Le plafond « population du lieu » est ignoré quand elle est indisponible
  // (profession + commune agrégée ou Mayotte) : le dire.
  final sansPlafond =
      _lieuxSansPopulation(ref, qis).where((c) => c.pmun == null);
  return Evaluation(
    statut: EvaluationStatut.evalue,
    qis: qis,
    spans: spans,
    estimate: e,
    avertissements: [
      ...avertissements,
      for (final c in sansPlafond)
        'Lieu « ${c.libelle} » : population absente des données de référence ; '
            "l'effectif du département n'est pas plafonné à la population du "
            'lieu.',
    ],
    notes: e.notes,
  );
}

/// Communes (niveau 0) des QI dont la population est absente (`null`) ou
/// nulle (`0`).
Iterable<Commune> _lieuxSansPopulation(
    EcluseReference ref, List<Qi> qis) sync* {
  for (final q in qis.where((q) => q.type == QiType.lieu && q.level == 0)) {
    final c = ref.geo.communeByCode(q.value);
    if (c != null && (c.pmun == null || c.pmun == 0)) yield c;
  }
}

/// Motif lisible d'un refus de l'estimateur. Le message d'un `ArgumentError`
/// est écrit pour le développeur : on le remplace quand la cause est connue.
String _motifRefus(EcluseReference ref, List<Qi> qis, ArgumentError err) {
  final absentes = _lieuxSansPopulation(ref, qis).where((c) => c.pmun == null);
  if (absentes.isNotEmpty) {
    final c = absentes.first;
    final agregee = {'75', '69', '13'}.contains(c.dep);
    return 'lieu « ${c.libelle} » : population absente des données de '
        'référence '
        '${agregee ? "(commune agrégée, arrondissements non modélisés)" : "(Mayotte : recensement non intégré)"}'
        ' ; F ne peut pas être estimé sans profession';
  }
  return 'estimation impossible : ${err.message}';
}
