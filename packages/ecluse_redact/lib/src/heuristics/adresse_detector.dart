import 'dart:math' show min;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;

import 'communes_grandes.dart';
import 'communes_nom_exact.dart';
import 'communes_par_departement.dart';
import 'email_detector.dart';
import 'initiale_libelle_detector.dart';
import 'date_naissance_detector.dart';
import 'etablissement_detector.dart';
import 'etablissement_keywords.dart';
import 'french_first_names.dart';
import 'identifiant_detector.dart';
import 'name_detector.dart';
import 'nom_minuscules_detector.dart';
import 'noms_communs_sujet.dart';
import 'mots_neutres.dart';
import 'telephone_detector.dart';

/// Détecteur heuristique d'adresses postales simples — **v0 de
/// démonstration**.
///
/// Reconnaît deux motifs :
///
/// 1. `numéro + type de voie + nom de voie + code postal (5 chiffres) +
///    commune`, par exemple `12 rue des Lilas, 75015 Paris` → confiance
///    modérée (0.7) : le numéro et le type de voie sont un indice fort.
/// 2. `code postal (5 chiffres) + commune` **seul**, sans numéro ni type de
///    voie devant (ex. adresse sur sa propre ligne dans un formulaire :
///    `70160 Saint Rémy en Comté`) → confiance plus faible (0.55) : sans le
///    numéro/type de voie, l'indice est moins spécifique. Un code postal
///    isolé, sans nom de commune qui suit, n'est **jamais** masqué à lui
///    seul (5 chiffres seuls n'identifient personne).
///
/// Aucune validation possible dans les deux cas (pas d'annuaire des voies ni
/// des communes embarqué). Ne couvre pas les adresses sans code postal, les
/// boîtes postales. Les formats étrangers (P2-1016) ne sont lus que derrière un
/// libellé d'adresse ou avec un mot de voie étranger courant et un numéro (voir
/// [_avecEtrangeres]). Sera affiné en phase 2 (NER + table INSEE).
final class AdresseDetector implements EntityDetector {
  const AdresseDetector();

  @override
  EntityType get type => EntityType.adresse;

  static const _voies = [
    'rue',
    'avenue',
    'boulevard',
    'chemin',
    'impasse',
    'allée',
    'allee',
    'place',
    'route',
    'quai',
    'square',
    'passage',
    'cours',
    'lotissement',
    'chaussée',
    'chaussee',
    'faubourg',
    'esplanade',
    'villa',
    'hameau',
    'cité',
    'cite',
    // Abréviations courantes (point facultatif, voir [_voieMotif]).
    'av',
    'ave',
    'bd',
    'bvd',
    'rte',
    'fbg',
    'r',
    'pl',
    'ch',
    'imp',
    'all',
    'sq',
    'crs',
    // Autres types de voie (P2-49).
    'sentier',
    'ruelle',
    'traverse',
    'venelle',
    'parvis',
    'promenade',
    'montée',
    'montee',
    'clos',
  ];

  /// `code postal (5 chiffres) + commune`, réutilisé tel quel comme fin du
  /// motif complet et comme motif autonome pour une adresse sans numéro ni
  /// type de voie. Le premier mot de la « commune » est capturé à part
  /// (groupe nommé `commune`) pour pouvoir l'écarter s'il ressemble à une
  /// unité de mesure plutôt qu'à un nom de lieu — voir [_looksLikeUnit].
  ///
  /// Deux garde-fous généraux, indépendants de tout document précis :
  /// - `(?<!\d)` avant les 5 chiffres : un code postal est le **début**
  ///   d'une séquence de chiffres, jamais une fenêtre choisie au milieu
  ///   d'un numéro plus long (RPPS, NIR non reconnu comme tel, etc.).
  /// - `[ \t]` au lieu de `\s` entre le code postal et la commune : un
  ///   code postal et sa commune sont toujours sur la **même ligne** dans
  ///   un document réel ; `\s` matche aussi le saut de ligne, ce qui
  ///   laissait un span avaler la ligne suivante en entier.
  static const _codePostalCommune = '(?<!\\d)\\d{5}$_h+(?<commune>$_motCommune)'
      '(?:[ \\u00A0\\u202F-]$_connecteurs*(?!$_titres$_finDeTitre)$_motCommune){0,3}'
      '$_suiteDevantCedex'
      '$_suffixeCedex';

  /// Suite du nom de la commune **devant « CEDEX »** (P2-181). Le nom accepté
  /// ci-dessus s'arrête à quatre mots et à la liste courte [_connecteurs] :
  /// une commune de cinq mots en écriture postale (« SAINT LAURENT LES BAINS
  /// LAVAL D AURELLE ») ou liée par « et », « au », « à », « près »… (« Moliets
  /// et Maa ») laissait sa fin en clair, « CEDEX » et son numéro avec elle
  /// (mesure P2-178 : 132 et 604 communes du référentiel). Allonger le nom
  /// sans condition masquerait davantage le texte ordinaire qui suit une
  /// commune (« 70000 Vesoul et Besançon », « 70000 VESOUL SERVICE DES
  /// ADMISSIONS BATIMENT B » : témoin `generate_corpus_commune_suivie.py`).
  ///
  /// La borne retenue ne dépend donc pas d'une longueur : ce qui sépare un
  /// code postal du mot « CEDEX », **sur la même ligne**, est la localité.
  /// Jusqu'à cinq mots de plus (la plus longue commune du référentiel en a
  /// huit) sont pris **seulement si « CEDEX » les suit immédiatement** ; sans
  /// lui, le motif est celui d'avant, au caractère près. Une civilité arrête
  /// toujours le nom, comme plus haut.
  ///
  /// Trois formes de nom que le motif d'avant coupait, toutes **devant
  /// « CEDEX » seulement** (P2-201, classes 2 et 3 de `agent/specs/P2-196.md`) :
  /// un complément entre parenthèses du nom officiel (« CHATEAU CHINON
  /// (VILLE) »), un tiret entouré de blancs (« SARROUX - SAINT JULIEN ») et
  /// deux ou trois blancs de suite, ce que devient ce tiret quand l'écriture
  /// le retire (« SAINT PATERNE   LE CHEVAIN »). Sans « CEDEX » derrière, un
  /// tiret isolé ou une parenthèse sépare deux idées d'un texte ordinaire
  /// (« 70000 VESOUL - SERVICE DES ADMISSIONS », « 70000 VESOUL (VOIR PAGE 3) ») :
  /// le motif reste celui d'avant, au caractère près.
  static const _suiteDevantCedex =
      '(?:(?:$_separateurDevantCedex$_connecteursDevantCedex*'
      '(?!$_titres$_finDeTitre)$_motCommune|$_h*$_parentheseDevantCedex){1,5}'
      '(?=,?$_h*$_cedex))?';

  /// Séparateur de deux mots de la suite devant « CEDEX » : un blanc ou un
  /// tiret (comme avant), un tiret entouré de un à trois blancs, ou deux à trois
  /// blancs de suite. Jamais un saut de ligne ([_h] n'en contient pas).
  static const _separateurDevantCedex =
      '(?:$_h{1,3}-$_h{1,3}|$_h{2,3}|[ \\u00A0\\u202F-])';

  /// Complément du nom de commune entre parenthèses, sur la même ligne : des
  /// mots à majuscule initiale (ou nombre) et des liaisons, 41 caractères au
  /// plus. Pris seulement devant « CEDEX » ([_suiteDevantCedex]).
  static const _parentheseDevantCedex =
      "\\([A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÖØ-Þà-öø-ÿœŒ'’ \\u00A0\\u202F-]{0,40}\\)";

  /// « CEDEX » et son numéro de distribution (P2-164). Le mot « CEDEX » en
  /// capitales ou « Cedex » était déjà pris comme dernier mot de la commune ;
  /// le numéro qui suit (« CEDEX 9 », « Cedex 09 ») restait en clair, comme
  /// « cedex » en minuscules ou après une virgule (mesure P2-157 : 53
  /// adresses sur 155 du corpus flou adversarial). Le numéro n'est lu
  /// qu'**après le mot « CEDEX »** et sur la même ligne, 1 ou 2 chiffres
  /// (1 à 99 ; « CEDEX 2026 dossiers », « CEDEX 9e étage » : le nombre reste
  /// en clair) : un nombre qui suit une commune sans CEDEX n'est jamais
  /// absorbé (« 70000 VESOUL 3 agents »).
  static const _suffixeCedex = '(?:(?:,?$_h*$_cedex)?(?<=$_cedex)'
      '(?:$_h+\\d{1,2}(?![\\dA-Za-zÀ-ÿ]))?)?';

  /// « cedex » dans toutes les casses (le motif d'adresse est sensible à la
  /// casse), jamais collé à une lettre qui suit.
  static const _cedex = '[Cc][Ee][Dd][Ee][Xx](?![A-Za-zÀ-ÿ])';

  /// Blanc horizontal : espace, tabulation, espace insécable (U+00A0), espace
  /// fine insécable (U+202F). Jamais un saut de ligne.
  static const _h = '[ \\t\\u00A0\\u202F]';

  /// Mot de commune : majuscule initiale (le motif est sensible à la casse,
  /// voir [_pattern]). `\w` ne couvre que l'ASCII sans le drapeau `unicode`
  /// (Dart) : les classes `À-ÖØ-Þ`/`à-öø-ÿ` ajoutent les lettres accentuées
  /// latin-1, mais s'arrêtent à `ÿ` (U+00FF) et laissent dehors la ligature
  /// « œ »/« Œ » (U+0153/U+0152, hors Latin-1) — 109 communes du référentiel
  /// (« Annœullin », « Œuilly ») perdaient leur nom à partir de cette lettre
  /// ou, en initiale, n'étaient pas reconnues comme commune du tout
  /// (P2-180, § 1).
  static const _motCommune = "[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÖØ-Þà-öø-ÿœŒ'’-]*";

  /// Petits mots **en minuscules** qui lient les parties d'un nom de commune
  /// (« Saint-Rémy en Comté », « Neuilly sur Seine », « Villeneuve d'Ascq »).
  /// Tout autre mot en minuscules arrête la commune : sinon le span avale le
  /// texte qui suit (un email, un nom) et la résolution des chevauchements
  /// supprime l'entité voisine au lieu de la masquer (fuite).
  static const _connecteurs =
      "(?:(?:de|du|des|la|le|les|en|sur|sous|lès|lez|aux)[ -]|[dl]['’])";

  /// Mots de liaison en minuscules admis **seulement devant « CEDEX »**
  /// ([_suiteDevantCedex]) : ceux de [_connecteurs], plus ceux que le balayage
  /// des communes a trouvés absents (`agent/specs/P2-178.md` § 4 : « et »,
  /// « au », « près », « di », « devant », « à », « ès », « ez », « del »,
  /// « dels », « deux », « derrière », « dit », « entre », « las »). Hors de ce
  /// contexte ils restent refusés : « 70000 Vesoul et Besançon », « 70000
  /// Vesoul à 9 h » ne sont pas un nom de commune.
  static const _connecteursDevantCedex =
      '(?:(?:de|du|des|la|le|les|en|sur|sous|lès|lez|aux|et|au|près|di|'
      "devant|à|ès|ez|del|dels|deux|derrière|dit|entre|las)[ -]|[dl]['’])";

  /// Civilités et titres qui ne sont jamais le dernier mot d'une commune :
  /// ils annoncent un nom de personne, détecté à part.
  ///
  /// Le « M » isolé derrière SAINT n'est pas une civilité : c'est la commune
  /// « Saint-M'Hervé », dont l'apostrophe est perdue à la normalisation
  /// (« 35184 SAINT M HERVE CEDEX 3 », P2-208). Un « M » après un autre mot
  /// reste un titre.
  static const _titres =
      '(?:Mme|Mlle|Mr|Madame|Monsieur|Mademoiselle|Dr|Docteur|Pr|Professeur|Me|Maître|'
      'M(?<!(?:Saint|SAINT|Sainte|SAINTE|St|ST|Ste|STE)[ \\u00A0\\u202F-]+M))';

  /// Fin de mot après un titre (« M », « Pr »…), équivalent de `\b` mais qui
  /// tient compte des lettres accentuées : `\b` de Dart se fonde sur `\w`
  /// ASCII (sans drapeau `unicode`), qui ne voit pas « é » comme une lettre.
  /// « Pr\b » matchait donc déjà entre le « r » et le « é » de « Pré » : un
  /// nom de commune en un seul mot qui commence comme un titre abrégé
  /// (« Le Pré-Saint-Gervais », « Les Mées », « Le Mée-sur-Seine ») était pris
  /// pour une civilité annonçant un nom et n'était jamais inclus dans la
  /// commune (P2-180, § 1). Une vraie civilité est toujours suivie d'un
  /// espace ou d'un point avant le nom (« Mme Durand », « M. Durand ») : la
  /// différence ne change donc rien aux civilités réelles.
  static const _finDeTitre = "(?![\\wÀ-ÖØ-Þà-öø-ÿœŒ'’-])";

  /// Sépare le nom de voie du `CP_COMMUNE` qui suit : soit sur la **même
  /// ligne** (virgule optionnelle, comportement historique), soit via **un
  /// unique** saut de ligne (`SEP_LIGNE_UNIQUE` de la spec adresse
  /// multiligne). Un second saut de ligne consécutif (ligne vide) fait
  /// naturellement échouer les deux alternatives : `\d{5}` ne suit alors
  /// plus immédiatement (aux espaces horizontaux près), donc le span
  /// s'interrompt — pas de logique de garde séparée à écrire.
  static const _voieVersCpCommune =
      '(?:,?[ \\t\\u00A0\\u202F]*|[ \\t]*\\r?\\n[ \\t]*)';

  /// Rend une chaîne insensible à la casse lettre par lettre (`rue` devient
  /// `[Rr][Uu][Ee]`). Dart ne propose pas de drapeau local : le motif entier
  /// ne peut pas être `caseSensitive: false` sans rendre la commune
  /// insensible à la casse aussi.
  static String _ci(String word) => word.split('').map((c) {
        final up = c.toUpperCase();
        final low = c.toLowerCase();
        return up == low ? c : '[$up$low]';
      }).join();

  /// Type de voie, avec point facultatif pour les abréviations (`av.`, `bd.`).
  static final String _voieMotif = '(?:${_voies.map(_ci).join('|')})\\.?';

  /// Numéro de voie : 1 à 4 chiffres, suffixe facultatif `bis`, `ter`… ou une
  /// lettre A-F (« 12 bis rue », « 12B rue », « 12 b rue »). La lettre doit
  /// être isolée : le type de voie qui suit reste obligatoire, ce qui écarte
  /// « Annexe 12 B : voir page 3 ». En minuscule, « e » est exclu (« la 2e
  /// rue »), comme une lettre élidée (« d’ ») (P2-1667).
  ///
  /// La forme à lettre minuscule ne commence pas dans un autre nombre : « SIRET
  /// … 00013 b rue » prenait « 0013 b » pour un numéro, et l’adresse, mordant
  /// sur l’identifiant, se perdait. Sinon, lecture inchangée.
  static final String _numero = '(?:(?<![0-9](?:$_h|[./-])?)\\d{1,4}$_h*'
      '[a-df](?![A-Za-zÀ-ÿ0-9\'’])'
      '|\\d{1,4}(?:$_h*(?:${[
    'bis',
    'ter',
    'quater',
    'quinquies'
  ].map(_ci).join('|')}|[A-F](?![A-Za-zÀ-ÿ])))?)';

  /// Nom de voie borné à 80 caractères : le quantificateur paresseux non
  /// borné rendait le motif quadratique quand « N rue » se répète sans code
  /// postal (16 Ko = plus de 5 s). Un nom de voie plus long n'est plus
  /// reconnu en entier : seul « code postal + commune » est alors masqué.
  static const String _nomVoie = "[A-ZÀ-ÖØ-Þa-zà-öø-ÿ0-9'’\\- ]{1,80}?";

  /// Blancs entre le type de voie et son nom (P2-1405). [_nomVoie] admet
  /// l'espace : devant une longue suite de blancs, chaque partage entre ce
  /// séparateur, le nom (80 caractères) et les blancs qui le suivent était
  /// essayé — « 12 rue » + 2 000 espaces bloquait la lecture 53 s. Le
  /// séparateur ne s'arrête plus devant une espace suivie, après des
  /// tabulations ou des insécables seulement, d'une autre espace : le nom
  /// commencé là ne serait que cette espace, ou un reste que le partage suivant
  /// lit aussi, avec la même fin. Celui-là est essayé avant (le séparateur est
  /// gourmand) : aucune lecture ne change. Reste une croissance quadratique,
  /// faible, si plus de 80 tabulations ou insécables séparent les espaces.
  static const _blancsAvantNom = '$_h+(?! [\\t\\u00A0\\u202F]{0,80} )';

  static final RegExp _pattern = RegExp(
    '$_numero$_h*(?:,$_h*)?$_voieMotif'
    '$_blancsAvantNom$_nomVoie'
    '$_voieVersCpCommune'
    '$_codePostalCommune',
  );

  /// Variante sans numéro (« rue des Lilas, 75015 Paris ») : exige que le
  /// type de voie ne soit pas collé à un mot qui précède, et un code postal
  /// + commune derrière. Confiance plus faible (0.6) que la forme numérotée.
  static final RegExp _patternSansNumero = RegExp(
    '(?<![\\wÀ-ÿ])$_voieMotif'
    '$_blancsAvantNom$_nomVoie'
    '$_voieVersCpCommune'
    '$_codePostalCommune',
  );

  static final RegExp _codePostalCommuneOnly = RegExp(_codePostalCommune);

  /// Adjectifs qui précèdent un type de voie (P2-925) : « 18 Grande Rue », « 4
  /// petite rue » restaient en clair, le numéro devant toucher le type.
  static const _adjectifsDeVoie = [
    'grande', 'grand', 'petite', 'petit', 'vieille', 'vieux', 'vieil', //
    'ancienne', 'ancien', 'haute', 'haut', 'basse', 'bas', 'neuve', 'neuf',
    'nouvelle', 'nouveau',
  ];

  /// Types de voie qui ont un autre sens courant derrière un adjectif (« 1
  /// nouvelle place en ESAT », « un petit passage à 8 h », « 3 nouveau cours »).
  static const _voiesAAutreSens = ['place', 'passage', 'cours'];

  /// Numéro, adjectif, type de voie. Blanc, trait d'union ou apostrophe entre
  /// les deux derniers (« Grand-Rue », « Grand'Rue »). Un type de
  /// [_voiesAAutreSens] écrit en minuscules et séparé par un blanc n'est pris que
  /// devant une ponctuation, une fin de ligne, un chiffre ou un nom à majuscule :
  /// « 18 grande place depuis mai » reste donc lisible.
  static final String _numeroAdjectifVoie = () {
    String majuscule(String t) => '${t[0].toUpperCase()}${_ci(t.substring(1))}';
    final surs = [
      for (final t in _voiesSansCodePostal)
        if (!_voiesAAutreSens.contains(t)) _ci(t),
    ].join('|');
    final capitalises = _voiesAAutreSens.map(majuscule).join('|');
    final tous = _voiesSansCodePostal.map(_ci).join('|');
    final minuscules = _voiesAAutreSens.map(_ci).join('|');
    const fin = '(?![\\wÀ-ÿ])';
    return '(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?'
        '(?:${_adjectifsDeVoie.map(_ci).join('|')})'
        "(?:[-'’](?:$tous)$fin"
        '|$_h+(?:(?:$surs|$capitalises)$fin'
        '|(?:$minuscules)$fin'
        '(?=$_h*(?:[,.;:!?)\\n\\r]|\$|[0-9]|'
        "(?:(?:de[ \\t]+(?:la[ \\t]+)?|du[ \\t]+|des[ \\t]+|d['’])?)[A-ZÀ-ÖØ-Þ]))))";
  }();

  /// [_numeroAdjectifVoie] suivi d'un code postal et de sa commune : le
  /// contexte suffit, le nom de voie peut être en minuscules.
  static final RegExp _patternAdjectifCp = RegExp(
    '$_numeroAdjectifVoie(?:$_blancsAvantNom$_nomVoie)??'
    '$_voieVersCpCommune'
    '$_codePostalCommune',
  );

  /// Le même sans code postal. La suite du nom n'est prise que derrière une
  /// particule (« Grande Rue de la Gare ») : sans elle, le mot qui suit est
  /// souvent une personne (« 79 Grande Rue M. Untel »), laissée à son détecteur.
  static final RegExp _patternAdjectif = () {
    // [_particuleVoie], capitales admises (« GRANDE RUE DE LA GARE »).
    final particule = '(?:(?:'
        '${[
      'de', 'du', 'des', 'la', 'le', 'les', 'aux', 'sur', 'en', //
    ].map(_ci).join('|')}'
        ")[ \\t]+|[dDlL]['’])";
    const mot = '(?!(?:M|Mr|Mme|Mlle|Dr|Pr)\\b)$_motVoie';
    return RegExp('$_numeroAdjectifVoie'
        '(?:$_h+(?:$particule)+$mot(?:[ \\t-]+(?:$particule)*$mot){0,2})?');
  }();

  /// Ajoute à [results] les voies à adjectif (P2-925). Passe à part, **après**
  /// toutes les autres : une voie déjà reconnue n'est jamais écartée ni
  /// raccourcie ; deux empans qui se chevauchent n'en font plus qu'un, leur
  /// union.
  void _ajouteVoiesAAdjectif(
      String text, List<DetectedEntity> results, bool capitales) {
    DetectedEntity adresse(int start, int end, double confiance) =>
        DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: confiance,
        );
    final ajouts = <DetectedEntity>[];
    for (final match in _patternAdjectifCp.allMatches(text)) {
      if (_looksLikeUnit(match)) continue;
      if (!_communeStartsWithUppercase(match)) continue;
      final exact = _nomExact(text, match, capitales, seul: false);
      final neutre = capitales && _communeNeutre(match);
      if (neutre && exact == null) continue;
      ajouts.add(
          adresse(match.start, _finRetenue(text, match, exact, neutre), 0.7));
    }
    for (final m in _patternAdjectif.allMatches(text)) {
      if (_finVoieLettreMinuscule(m.group(0)!) case final fin?) {
        ajouts.add(adresse(m.start, m.start + fin, 0.55));
      }
    }
    if (ajouts.isEmpty) return;

    final tous = [...results, ...ajouts]..sort((a, b) => a.start - b.start);
    final nouveaux = Set<DetectedEntity>.identity()..addAll(ajouts);
    results.clear();
    var i = 0;
    while (i < tous.length) {
      var j = i + 1;
      var fin = tous[i].end;
      while (j < tous.length && tous[j].start < fin) {
        if (tous[j].end > fin) fin = tous[j].end;
        j++;
      }
      final groupe = tous.sublist(i, j);
      final anciens = [
        for (final e in groupe)
          if (!nouveaux.contains(e)) e
      ];
      final debut = tous[i].start;
      // Rien de neuf, ou une adresse déjà reconnue couvre tout : inchangé.
      if (anciens.length == groupe.length ||
          anciens.any((e) => e.start == debut && e.end == fin)) {
        results.addAll(anciens);
      } else {
        var confiance = 0.0;
        for (final e in groupe) {
          if (e.confidence > confiance) confiance = e.confidence;
        }
        results.add(adresse(debut, fin, confiance));
      }
      i = j;
    }
  }

  /// Types de voie reconnus **sans code postal** (P2-56) : en toutes lettres
  /// ou abréviations d'au moins deux lettres sans autre sens courant. « r »,
  /// « pl », « ch », « all », « sq », « crs », « imp » en sont exclus : après un
  /// nombre, ils désignent des chambres, des places ou des chapitres.
  static const _voiesSansCodePostal = [
    'rue', 'avenue', 'boulevard', 'chemin', 'impasse', 'allée', 'allee',
    'place', 'route', 'quai', 'square', 'passage', 'cours', 'lotissement',
    'chaussée', 'chaussee', 'faubourg', 'esplanade', 'villa', 'hameau', //
    'cité', 'cite', 'av', 'bd', 'bvd', 'rte', 'fbg', 'sentier', 'ruelle',
    'traverse', 'venelle', 'parvis', 'promenade', 'montée', 'montee', 'clos',
  ];

  /// Mot d'un nom de voie : majuscule initiale ou nombre (« rue du 8 Mai »).
  static const String _motVoie = "(?:[A-ZÀ-ÖØ-Þ][\\wÀ-ÿ'’-]*|\\d{1,4})";

  static const String _particuleVoie =
      "(?:(?:de|du|des|la|le|les|aux|sur|en|von|van)[ \\t]+|[dl]['’])";

  /// Adresse sans code postal : numéro + type de voie + nom de voie de 1 à 5
  /// mots en majuscule initiale (particules en minuscules tolérées). Le nom en
  /// minuscules (« 12 place disponible », « 3 chemin de fer ») n'est jamais une
  /// adresse. Confiance 0.55 : aucune validation possible.
  static final RegExp _patternSansCodePostal = RegExp(
    '(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?'
    '(?:${_voiesSansCodePostal.map(_ci).join('|')})\\.?$_h+'
    '(?:$_particuleVoie)*$_motVoie'
    '(?:[ \\t-]+(?:$_particuleVoie)*$_motVoie){0,4}',
  );

  /// Types d'établissement qui peuvent être le nom d'une voie (P2-521) : « rue
  /// de la clinique Pasteur », « avenue de l'hôpital Nord ». Liste fermée,
  /// minuscules (la forme capitalisée est déjà lue par [_patternSansCodePostal]).
  static const _typesEtablissementDansVoie = [
    'clinique', 'hôpital', 'hopital', 'foyer', 'résidence', 'residence',
    'centre hospitalier', 'centre', 'maison de retraite', 'institut', 'lycée',
    'lycee', 'ehpad', //
  ];

  /// Mot à majuscule initiale (nom propre) : sans le nombre admis par
  /// [_motVoie], qui ferait lire « 12 rue de la clinique 2025 » comme une voie.
  static const String _motPropreVoie = "[A-ZÀ-ÖØ-Þ][\\wÀ-ÿ'’-]*";

  /// Voie en minuscules devant un type d'établissement (P2-521) : numéro + type
  /// de voie + particule(s) + type d'établissement en minuscules + nom propre.
  /// [_patternSansCodePostal] exige une majuscule dès le mot qui suit la
  /// particule : « 12 rue de la clinique Pasteur » restait entièrement en clair
  /// (mesure de la fiche, `main` avant P2-521), alors que la même rue suivie d'un
  /// code postal était masquée. Règle qui n'AJOUTE que des entités : elle ne lit
  /// que ce que l'autre motif laisse, et les empans déjà pris par une adresse
  /// plus complète priment (`claimed`). Le groupe 1 porte le nom propre (jusqu'à
  /// trois mots) ; [_finNomVoieEtablissement] en garde le début seulement.
  static final RegExp _patternVoieEtablissement = RegExp(
    '(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?'
    '(?:${_voiesSansCodePostal.map(_ci).join('|')})\\.?$_h+'
    '(?:$_particuleVoie)+'
    '(?:${_typesEtablissementDansVoie.map((t) => t.replaceAll(' ', '$_h+')).join('|')})'
    '$_h+($_motPropreVoie(?:[ \\t]+$_motPropreVoie){0,2})',
  );

  /// Premiers mots d'un nom d'établissement qui en appellent un second (« Les
  /// Tilleuls », « Saint Joseph », « Jean Moulin »).
  static const Set<String> _liensDeNomVoie = {
    'les', 'le', 'la', 'saint', 'sainte', 'jean', 'notre', 'val', 'clos',
    'grand', 'grande', 'petit', 'petite', //
  };

  /// Seconds mots admis derrière n'importe quel premier mot (« Bellevue Nord »).
  static const Set<String> _pointsCardinauxVoie = {
    'nord', 'sud', 'est', 'ouest', 'centre', //
  };

  /// Longueur du nom propre de [nom] (groupe 1 de [_patternVoieEtablissement])
  /// que l'adresse peut absorber. Le premier mot est toujours pris. Un mot
  /// suivant ne l'est que s'il ne peut pas commencer le nom d'une personne :
  /// ni civilité, ni prénom connu, et seulement derrière un lien de nom
  /// (« Les », « Saint »…) ou comme point cardinal. Raison (contrôle de P2-521) :
  /// avec trois mots libres, « résidence Les Glycines Mme Nadia Verdot » laissait
  /// « Verdot » en clair, que `main` masquait avec « Mme Nadia ». Dans le doute
  /// on s'arrête : le mot suivant reste à son détecteur.
  static int _finNomVoieEtablissement(String nom) {
    final mots = RegExp(r'\S+').allMatches(nom).toList();
    var fin = mots.first.end;
    for (var k = 1; k < mots.length; k++) {
      final mot = mots[k].group(0)!;
      final cle = normName(mot).toLowerCase();
      if (_civilitesDeVoie.contains(cle) || frenchFirstNames.contains(cle)) {
        break;
      }
      final precedent = normName(mots[k - 1].group(0)!).toLowerCase();
      final admis = k == 1
          ? _liensDeNomVoie.contains(precedent) ||
              _pointsCardinauxVoie.contains(cle)
          : _liensDeNomVoie.contains(normName(mots[0].group(0)!).toLowerCase());
      if (!admis) break;
      fin = mots[k].end;
    }
    return fin;
  }

  static final RegExp _numeroLettreMinuscule =
      RegExp('^\\d{1,4}$_h*[a-df](?![A-Za-zÀ-ÿ])');

  static final RegExp _typeDeVoieLu = RegExp(
    '(?<![\\wÀ-ÿ])(?:${_voiesSansCodePostal.map(_ci).join('|')})\\.?(?![\\wÀ-ÿ])',
  );

  /// Longueur que garde la voie sans code postal [lu] ; `null` : pas d’adresse.
  /// Seule la forme à lettre minuscule (P2-1667) est rognée.
  ///
  /// Sans code postal, rien ne dit où finit le nom de la voie : « 9289d allée B
  /// Petit Dr Saint-Aubin Lucie » prenait la personne avec l’adresse, et le
  /// `Dossier` ne l’apprenait plus — elle repartait en clair dans la pièce
  /// suivante (sonde de #2346). L’adresse ne prend donc les mots derrière le
  /// type de voie que s’ils sont à eux seuls toute la suite à capitale : un
  /// mot, ou deux liés. Sinon elle s’arrête au type, et le détecteur de noms
  /// lit le reste comme sans cette règle. Une civilité juste derrière le type :
  /// pas d’adresse.
  static int? _finVoieLettreMinuscule(String lu) {
    if (!_numeroLettreMinuscule.hasMatch(lu)) return lu.length;
    final voie = _typeDeVoieLu.firstMatch(lu);
    if (voie == null) return lu.length;
    final mots = <({String cle, int fin})>[];
    for (final m in RegExp(r'[^ \t\u00A0\u202F]+').allMatches(lu, voie.end)) {
      final mot = m[0]!.replaceFirst(RegExp("^[dlDL]['’]"), '');
      // Particules en minuscules, devant le premier mot.
      if (mots.isEmpty &&
          !_majuscule.hasMatch(mot) &&
          int.tryParse(mot) == null) {
        continue;
      }
      final cle = normName(mot).toLowerCase().replaceAll('.', '');
      mots.add((cle: cle, fin: m.end));
    }
    if (mots.isEmpty) return lu.length;
    final premier = mots.first.cle;
    if (_civilitesDeVoie.contains(premier)) return null;
    // Trois chiffres ou plus : le début d’un code postal (le nom de voie
    // n’admet que quatre chiffres), qui reste à sa commune.
    if (_debutCodePostal.hasMatch(premier)) return voie.end;
    // Un mot, ou deux liés (« Saint Exupéry », « Grand Nord ») sans prénom :
    // le nom de la voie. Toute autre suite reste au détecteur de noms.
    final nomDeVoie = mots.length == 1 ||
        (mots.length == 2 &&
            !frenchFirstNames.contains(premier) &&
            !frenchFirstNames.contains(mots[1].cle) &&
            !_civilitesDeVoie.contains(mots[1].cle) &&
            !_debutCodePostal.hasMatch(mots[1].cle) &&
            (_liensDeNomVoie.contains(premier) ||
                _pointsCardinauxVoie.contains(mots[1].cle)) &&
            // « Saint Saint-Aubin » : le nom composé peut être une personne
            // que le `Dossier` doit apprendre.
            !lu.substring(voie.end, mots.last.fin).contains('-'));
    return nomDeVoie ? mots.last.fin : voie.end;
  }

  static final RegExp _debutCodePostal = RegExp(r'^\d{3}');

  /// Civilités et titres (sans accent, sans point, en minuscules) : le mot qui
  /// les suit est une personne, jamais la suite d'un nom de voie.
  static const Set<String> _civilitesDeVoie = {
    'm', 'mr', 'mme', 'mlle', 'mmes', 'dr', 'pr', 'me', 'madame', 'monsieur',
    'mademoiselle', 'docteur', 'professeur', 'maitre', //
  };

  /// Unités de mesure courantes (SI et posologie clinique) — un nombre à 5
  /// chiffres suivi d'une unité (« 10000 UI », « 20000 ML ») a exactement
  /// la même forme syntaxique qu'un code postal suivi d'une commune, mais
  /// n'a rien d'une adresse : effacer une posologie serait une fuite de
  /// donnée clinique plus grave que le faux négatif évité. Liste générale,
  /// indépendante de tout document précis.
  static const _measurementUnits = {
    'ui', 'iu', 'mg', 'mcg', 'ng', 'pg', //
    'ml', 'cl', 'dl', 'kg', 'mol', 'mmol', 'meq', //
    'cm', 'mm', 'km', 'kcal', //
  };

  static final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
  static final RegExp _majuscule = RegExp(r'\p{Lu}', unicode: true);

  static bool _sansMinuscule(String text) =>
      !_minuscule.hasMatch(text) && _majuscule.hasMatch(text);

  /// Le texte reconnu **finit** par « CEDEX » (et son numéro) : le mot est sur
  /// la même ligne, juste derrière la commune ([_suffixeCedex] est la dernière
  /// pièce du motif).
  static final RegExp _finitParCedex = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])$_cedex'
    '(?:$_h+\\d{1,2})?\$',
    caseSensitive: false,
  );

  /// Vrai quand le premier mot de la commune est un mot neutre (P2-122) : en
  /// texte tout en capitales, « 70000 EUROS HORS TAXES » ne doit pas être une
  /// adresse. **Sauf devant « CEDEX »** (P2-201, décision du 15 novembre) :
  /// « 46090 VERS CEDEX 2 », « 09230 SOUS PARSAT CEDEX 1 » sont des communes
  /// (15 sur 34 875 du référentiel ont un mot neutre en tête, 61 adresses du
  /// balayage). Le coût est un nombre à cinq chiffres, un mot neutre et
  /// « CEDEX » à la suite (« VIREMENT DE 70000 EUROS CEDEX 3 »), masqué en trop :
  /// `LIMITES.md`. Sans « CEDEX », la règle reste entière.
  static bool _communeNeutre(RegExpMatch match) {
    final commune = match.namedGroup('commune');
    if (commune == null) return false;
    if (_finitParCedex.hasMatch(match.group(0)!)) return false;
    final premier = RegExp(r"^[^ \t\u00A0\u202F'’-]+").stringMatch(commune);
    if (premier == null || !estMotNeutre(premier.toLowerCase())) {
      return false;
    }
    return !_determinantDeCommune(match, premier);
  }

  /// Déterminants qui ouvrent un nom de commune (« La Boisse », « Le Plan »,
  /// « Les Mées », « L'Isle… ») : 2 222 communes, 6,4 % du référentiel
  /// (P2-183). En texte tout en capitales ils étaient écartés avec les mots
  /// neutres, et la commune n'était masquée ni avec son code postal ni avec
  /// son CEDEX (P2-185).
  static const Set<String> _determinants = {'le', 'la', 'les', 'l'};

  /// Mots qui, juste après un déterminant, ne confirment pas une commune.
  static final RegExp _separateursDeMot = RegExp(r"[ \t\u00A0\u202F'’-]+");

  /// Vrai si le premier mot (un déterminant) est suivi, dans le texte déjà
  /// reconnu comme « code postal + commune », d'**un second mot de commune**
  /// qui n'est ni un mot neutre ni « CEDEX » : « 01097 LA BOISSE » est une
  /// adresse, « 70000 LA » seul ou « 70000 LE DEVIS DES… » (second mot
  /// neutre) ne l'est pas. Le motif n'avale que des mots à initiale
  /// majuscule : « 70000 LES 3 PREMIERS » s'arrête après « LES ».
  static bool _determinantDeCommune(RegExpMatch match, String premier) {
    if (!_determinants.contains(premier.toLowerCase())) return false;
    final commune = match.namedGroup('commune')!;
    final brut = match.group(0)!;
    final depuis = brut.indexOf(commune, 5) + premier.length;
    if (depuis < premier.length) return false;
    final reste = brut.substring(depuis).split(_separateursDeMot);
    for (final mot in reste) {
      if (mot.isEmpty) continue;
      final bas = mot.toLowerCase();
      return !estMotNeutre(bas) && !RegExp(r'^cedex$').hasMatch(bas);
    }
    return false;
  }

  static bool _looksLikeUnit(RegExpMatch match) {
    final commune = match.namedGroup('commune');
    return commune != null && _measurementUnits.contains(commune.toLowerCase());
  }

  /// Règle CP_COMMUNE de la spec : « un token de commune commence par une
  /// majuscule ». Ne peut pas être imposé par la classe de caractères de
  /// `commune` elle-même : `_pattern` et `_codePostalCommuneOnly` sont
  /// `caseSensitive: false` (nécessaire pour matcher les types de voie en
  /// minuscules), ce qui rend `[A-ZÀ-ÖØ-Þ]` insensible à la casse par la
  /// même occasion et laissait passer des faux positifs comme
  /// « 70000 euros ». Vérification a posteriori, sur la sous-chaîne
  /// réellement matchée, indépendante du flag de casse du motif.
  static final RegExp _uppercaseFirstLetter = RegExp(r'^[A-ZÀ-ÖØ-ÞŒ]');

  static bool _communeStartsWithUppercase(RegExpMatch match) {
    final commune = match.namedGroup('commune');
    return commune != null && _uppercaseFirstLetter.hasMatch(commune);
  }

  /// Tournure de **quantité ou de référence** juste avant un nombre à cinq
  /// chiffres (P2-167) : « commande **de** 70000 unités », « **environ** 12345
  /// exemplaires », « **lot** 70000 », « **réf.** 54321 », « **n°** 17514 »,
  /// « **total :** 70000 ». Un code postal n'est pas introduit ainsi : il suit
  /// une voie, une virgule, un retour à la ligne, « à » ou une étiquette
  /// d'adresse. Mesure de départ (`bench/generate_corpus_cinq_chiffres.py`,
  /// 400 phrases sans adresse) : 132 adresses prédites à tort par
  /// `Ecluse.redact`.
  ///
  /// Les mots de la tournure sont des mots de grammaire (préposition de
  /// quantité, étiquettes de pièce ou de commande), pas des valeurs tirées d'un
  /// corpus. Les mots qui **suivent** le nombre ne sont pas jugés : « 70000
  /// Vesoul » et « 70000 Alpha » ont la même forme.
  ///
  /// « de » seul n'est **pas** une tournure de quantité (décision du
  /// 13 novembre) : « la mairie de 70000 Vesoul », « originaire de 25000
  /// Besançon » restent masqués. « de » ne compte qu'après un nom de pièce ou
  /// de quantité (« commande de 70000 unités », « un lot de 12345 pièces »).
  /// Mieux vaut un nombre masqué à tort qu'un code postal laissé en clair.
  static final RegExp _introduitParQuantite = RegExp(
    r'(?<![\p{L}])(?:(?:commande|lot|total|quantité|quantite|montant|facture|'
    r'dossier|stock|livraison|tirage)s?'
    r"(?:[ \t\u00A0\u202F]+(?:de|d['’]))?|"
    r'environ|n°|réf\.?|ref\.?|référence|reference)'
    r'[ \t\u00A0\u202F]*:?[ \t\u00A0\u202F]*$',
    caseSensitive: false,
    unicode: true,
  );

  /// Borne la partie du texte relue avant le nombre : le coût reste linéaire
  /// quand les nombres à cinq chiffres se répètent.
  static const int _fenetreQuantite = 40;

  static bool _estIntroduitParQuantite(String text, int debut) {
    final depart = debut > _fenetreQuantite ? debut - _fenetreQuantite : 0;
    return _introduitParQuantite.hasMatch(text.substring(depart, debut));
  }

  /// Ce qui précède, **sur la même ligne**, un type de voie qui est en
  /// réalité un mot d'un nom de commune (P2-213) : un code postal, puis zéro à
  /// six mots de commune. 52 communes du référentiel ont un mot de voie dans
  /// leur nom (« Graffigny-Chemin », « La Chaussée-Tirancourt », « Cours-la-
  /// Ville », « Saulon-la-Rue »). Suivies d'une ligne « code postal + mot »
  /// (une liste d'adresses), elles donnaient « 52417 GRAFFIGNY [ADRESSE_1] » :
  /// la voie était lue à partir de « CHEMIN », la ligne suivante en devenait le
  /// code postal, et le vrai code postal restait en clair avec le début du nom
  /// (641 documents sur 3 744 au balayage
  /// `bench/generate_corpus_commune_voie.py`).
  ///
  /// Les mots ont la forme d'un mot de commune (majuscule initiale, liaisons
  /// en minuscules de [_connecteursDevantCedex]) : « le lot 54321 livré rue des
  /// Lilas » n'est pas concerné, la voie y commence bien à « rue ».
  static final RegExp _codePostalAvantVoie = RegExp(
    '(?<!\\d)\\d{5}$_h+'
    '(?:$_connecteursDevantCedex*$_motCommune[ \\u00A0\\u202F-]+){0,6}'
    '$_connecteursDevantCedex*\$',
  );

  /// Un numéro de voie qui est la **fin d'un code postal** : « 80120 Rue
  /// Cedex 1 » (la commune de Rue) était lu « 0120 Rue », numéro 120, et le
  /// premier chiffre restait en clair. Vrai si [debut] est le deuxième chiffre
  /// d'un nombre d'exactement cinq chiffres que le type de voie suit.
  static final RegExp _quatreChiffresPuisVoie = RegExp('\\d{4}$_h*[A-Za-zÀ-ÿ]');

  /// Fenêtre relue avant un type de voie : un code postal et six mots de
  /// commune tiennent largement dans 80 caractères ; le coût reste linéaire.
  static const int _fenetreCommune = 80;

  /// Début réel d'une adresse reconnue à partir d'un type de voie
  /// ([debut]) : la position du code postal qui précède sur la même ligne si
  /// le « type de voie » est un mot du nom de la commune ; `null` sinon (cas
  /// ordinaire : la voie commence bien là).
  static int? _debutDepuisCodePostal(String text, int debut, bool numerote) {
    if (numerote) {
      // « 80120 Rue … » : seul cas pris pour une voie numérotée. Une commune
      // puis une vraie voie numérotée (« 70000 Vesoul 12 rue… ») sont deux
      // adresses et le restent.
      if (debut < 1 || !_estChiffre(text.codeUnitAt(debut - 1))) return null;
      if (debut >= 2 && _estChiffre(text.codeUnitAt(debut - 2))) return null;
      return _quatreChiffresPuisVoie.matchAsPrefix(text, debut) == null
          ? null
          : debut - 1;
    }
    // `debut` peut valoir 0 (le type de voie ouvre le texte) : rien ne le
    // précède (P2-372).
    if (debut < 1) return null;
    // Remontée bornée à la fenêtre (P2-373) : sur un texte d'une seule ligne
    // (la vue de détection recolle les fins de ligne), `lastIndexOf` remontait
    // jusqu'au début du texte à chaque adresse.
    final depart = _debutDeLigneBorne(text, debut, _fenetreCommune);
    final m = _codePostalAvantVoie.firstMatch(text.substring(depart, debut));
    return m == null ? null : depart + m.start;
  }

  static bool _estChiffre(int c) => c >= 0x30 && c <= 0x39;

  /// Début de la ligne qui contient [pos], sans remonter de plus de [max]
  /// caractères : `max(début de ligne, pos - max)` (P2-373).
  ///
  /// Pourquoi pas `lastIndexOf('\n', …)` : la vue de détection recolle les
  /// fins de ligne qui suivent un chiffre (« CEDEX 9⏎70000 » → « CEDEX 9
  /// 70000 »), si bien qu'une liste d'adresses devient une seule ligne ;
  /// `lastIndexOf` remonte alors jusqu'au début du texte à chaque adresse, et
  /// le coût devient quadratique (40 000 lignes en 122 s, P2-364). Chaque
  /// appelant n'utilise de toute façon que les [max] derniers caractères.
  static int _debutDeLigneBorne(String text, int pos, int max) {
    final plancher = pos > max ? pos - max : 0;
    for (var k = pos - 1; k >= plancher; k--) {
      if (text.codeUnitAt(k) == 0x0A) return k + 1;
    }
    return plancher;
  }

  /// Fin de la ligne qui contient [pos] (index du saut de ligne, ou fin du
  /// texte), sans avancer de plus de [max] caractères : `min(fin de ligne,
  /// pos + max)`. Pendant de [_debutDeLigneBorne] (P2-373).
  static int _finDeLigneBornee(String text, int pos, int max) {
    final plafond = text.length - pos > max ? pos + max : text.length;
    for (var k = pos; k < plafond; k++) {
      if (text.codeUnitAt(k) == 0x0A) return k;
    }
    return plafond;
  }

  /// Borne sûre : le début d'un autre « code postal + commune » (P2-344,
  /// décision du 3 décembre, point 26). Quand le « type de voie » est un mot de
  /// la commune (« 38567 LE PASSAGE CEDEX 8 », « 21320 CHEMIN D AISEY ») et que
  /// l'adresse est étendue jusqu'au vrai code postal ([_debutDepuisCodePostal]),
  /// le motif de voie emporte aussi **la ligne suivante** : « 38567 LE PASSAGE
  /// CEDEX 8⏎78726 AIGREMONT » ne faisait qu'un masquage (92 adresses de
  /// `commune_voie`, carte de P2-341). La vue de détection recolle « 8⏎78726 »
  /// (coupure d'identifiant, `_coupuresDeLigne`) : ici le saut de ligne n'est
  /// parfois plus visible, d'où une borne qui ne dépend pas de lui.
  ///
  /// L'adresse s'arrête alors devant le dernier « code postal + commune » **si
  /// et seulement si** celui-ci couvre tout le reste du motif et que le dernier
  /// passage de [_detecte] le retiendra de toute façon (ni la garde des unités
  /// ou des quantités, ni celle des confusions d'OCR ne l'écarte) : rien ne
  /// repasse en clair, il est masqué à part. Sinon le motif est gardé tel quel,
  /// au caractère près : sans référentiel des communes, une borne ailleurs qu'à
  /// un code postal serait un pari (`LIMITES.md`).
  static int _finAvantDernierCodePostal(
      String text, int debut, int fin, List<_Range> retenus) {
    _Range? dernier;
    for (final r in retenus) {
      if (r.start >= fin) break;
      if (r.end >= fin && r.start > debut) dernier = r;
    }
    if (dernier == null) return fin;
    if (_communeFaiteDeConfusables(
        text.substring(dernier.start, dernier.end))) {
      return fin;
    }
    var f = dernier.start;
    while (f > debut && _estSeparateur(text.codeUnitAt(f - 1))) {
      f--;
    }
    return f > debut ? f : fin;
  }

  /// Blancs, virgule et fin de ligne : ce qui peut séparer deux adresses
  /// sans être une valeur à masquer.
  static bool _estSeparateur(int c) =>
      c == 0x20 ||
      c == 0x09 ||
      c == 0x0A ||
      c == 0x0D ||
      c == 0x2C ||
      c == 0xA0 ||
      c == 0x202F;

  /// Les « code postal + commune » de [valides] qui, à eux seuls, couvrent
  /// tout `[debut, fin)` aux séparateurs près ; `null` s'il reste un
  /// caractère hors d'eux. [valides] est trié et sans chevauchement.
  static List<_Range>? _couvertPar(
      String text, List<_Range> valides, int debut, int fin) {
    final morceaux = <_Range>[];
    var i = debut;
    for (final r in valides) {
      if (r.end <= debut) continue;
      if (r.start >= fin) break;
      for (; i < r.start; i++) {
        if (!_estSeparateur(text.codeUnitAt(i))) return null;
      }
      morceaux.add(r);
      if (r.end > i) i = r.end;
    }
    for (; i < fin; i++) {
      if (!_estSeparateur(text.codeUnitAt(i))) return null;
    }
    return morceaux;
  }

  /// Un « code postal + commune » que le dernier passage de [detect]
  /// retiendrait : mêmes garde-fous, au même endroit.
  bool _codePostalCommuneRetenu(
      String text, RegExpMatch match, bool capitales) {
    if (_looksLikeUnit(match)) return false;
    if (!_communeStartsWithUppercase(match)) return false;
    if (capitales && _communeNeutre(match)) return false;
    return !_estIntroduitParQuantite(text, match.start);
  }

  /// Mot d'un nom de commune pour la règle « nom exact » : une suite de
  /// lettres ou de chiffres, accents compris.
  static final RegExp _motDeNom = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  /// Ce qui peut séparer deux mots d'un nom de commune du référentiel, sur la
  /// même ligne : blancs, tiret, apostrophe, parenthèses (« CHATEAU CHINON
  /// (VILLE) », « SARROUX - SAINT JULIEN »). Ni virgule, ni point, ni saut de
  /// ligne : ils ferment le nom.
  static final RegExp _entreMotsDeNom = RegExp("^[ \\t\\u00A0\\u202F'’()-]+\$");

  /// « ST » et « STE » lus « SAINT » et « SAINTE » (P2-244). Aucun nom de
  /// [communesNomExact] ne contient « ST » ni « STE » comme mot : le dépliement
  /// ne peut pas défaire un nom du référentiel.
  static const Map<String, String> _abreviationsSaint = {
    'ST': 'SAINT',
    'STE': 'SAINTE',
  };

  /// [communesNomExact] sans espaces : la clé de comparaison collée, calculée
  /// une fois (aucune donnée de plus dans le dépôt).
  static final Set<String> _nomsExactsCollesSet = {
    for (final nom in communesNomExact) nom.replaceAll(' ', '')
  };

  /// Portion de ligne relue derrière un code postal : le plus long nom de
  /// [communesNomExact] a huit mots et moins de 60 caractères.
  static const int _fenetreNomExact = 120;

  /// Règle « nom exact du référentiel » (P2-214, décision du 16 novembre) :
  /// fin du **plus long** nom de [communesNomExact] qui commence juste après
  /// le code postal placé en [codePostal], ou `null`.
  ///
  /// Pourquoi : le motif s'arrête au quatrième mot et à la première
  /// parenthèse ; en capitales sans « CEDEX », 252 adresses du balayage du
  /// référentiel gardaient la fin de leur nom en clair (« 02213 DHUYS ET MORIN
  /// EN [BRIE] », « 58120 CHATEAU CHINON [(VILLE)] », P2-206). Allonger le
  /// motif masquerait le texte ordinaire qui suit une commune ; le nom exact
  /// ne masque que ce qui **est** une commune connue, écrite en entier. Le
  /// texte est comparé sans accent ni ponctuation, comme la table.
  ///
  /// **Écritures postales hors référentiel** (P2-244, option 1 de
  /// `agent/specs/P2-215.md`, table réduite seulement) : « ST » et « STE » sont
  /// lus « SAINT » et « SAINTE », et les noms sont comparés **collés** (sans
  /// espace, des deux côtés), ce qui absorbe une apostrophe ou un tiret perdu
  /// sans espace (« DAURELLE », « CHATEAUCHINON »). La comparaison collée
  /// reste sur des fins de mot du texte : un nom ne se termine jamais au milieu
  /// d'un mot. Une faute de lettre ou une lettre omise n'est **pas** reconnue
  /// (pas de distance d'édition) : `LIMITES.md`.
  ///
  /// Le nom doit finir à une limite de mot ; une parenthèse fermante qui le
  /// suit immédiatement en fait partie.
  static int? _finNomExact(String text, int codePostal) {
    final i = codePostal + 5;
    if (i >= text.length) return null;
    // Fin de ligne cherchée dans la fenêtre seulement : `indexOf` parcourait
    // tout le reste du texte quand il ne contient plus de saut de ligne (la
    // vue de détection recolle « 9\n70000 » en une seule ligne), à chaque code
    // postal : coût quadratique sur une liste d'adresses.
    final borne =
        text.length - i > _fenetreNomExact ? i + _fenetreNomExact : text.length;
    var limite = i;
    while (limite < borne && text.codeUnitAt(limite) != 0x0A) {
      limite++;
    }
    final ligne = text.substring(i, limite);
    final cle = StringBuffer();
    var mots = 0;
    var precedent = 0;
    int? fin;
    for (final mot in _motDeNom.allMatches(ligne)) {
      final entre = ligne.substring(precedent, mot.start);
      // Avant le premier mot : des blancs seulement (le motif l'exige déjà).
      if (entre.isEmpty || !_entreMotsDeNom.hasMatch(entre)) break;
      if (++mots > communesNomExactMotsMax) break;
      // Collé : la clé n'a pas d'espace ; « ST »/« STE » sont dépliés.
      final normalise = normName(mot.group(0)!);
      cle.write(_abreviationsSaint[normalise] ?? normalise);
      precedent = mot.end;
      final collee = cle.toString();
      if (_nomsExactsCollesSet.contains(collee) || _aUneLettreDEcart(collee)) {
        var f = mot.end;
        if (f < ligne.length && ligne[f] == ')') f++;
        fin = i + f;
      }
    }
    return fin;
  }

  /// Plus petite longueur (lettres, nom collé) pour lire un nom à une lettre
  /// près : en deçà, une lettre d'écart rapproche trop de mots ordinaires d'un
  /// nom de la table (option 2 de `agent/specs/P2-215.md`, huit lettres).
  static const int _lettresMinUneLettreDEcart = 8;

  /// [collee] (nom collé, capitales) est-il à **une lettre** d'un nom de
  /// [communesNomExact] : une lettre fautive (« LA CEUVILLE ») ou une lettre
  /// omise (« SAINT LMBERT ») ? P2-688 (famille F8 de P2-660). Bornée à la
  /// donnée visée : le nom lu est celui de la table, jamais un mot voisin ; la
  /// table reste la réduite (261 noms) ; l'écart se cherche en fabriquant les
  /// variantes du texte (substitution, insertion) et non en parcourant la
  /// table. Une lettre en trop dans le texte, deux fautes ou un nom plus court
  /// que [_lettresMinUneLettreDEcart] ne sont pas lus (`LIMITES.md`).
  static bool _aUneLettreDEcart(String collee) {
    if (collee.length < _lettresMinUneLettreDEcart) return false;
    const lettres = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    for (var i = 0; i <= collee.length; i++) {
      final debut = collee.substring(0, i);
      for (var k = 0; k < lettres.length; k++) {
        final l = lettres[k];
        if (_nomsExactsCollesSet.contains('$debut$l${collee.substring(i)}')) {
          return true;
        }
        if (i < collee.length &&
            l != collee[i] &&
            _nomsExactsCollesSet
                .contains('$debut$l${collee.substring(i + 1)}')) {
          return true;
        }
      }
    }
    return false;
  }

  /// Fin de l'adresse quand la règle « nom exact » a parlé ([exact]). Cas
  /// ordinaire : la plus lointaine des deux fins (le nom exact prolonge un
  /// motif arrêté au quatrième mot ; « CEDEX n » prolonge le nom). Si la
  /// commune commence par un mot neutre ([neutre], « 70000 LES PLACES
  /// RESTANTES »), seul le nom exact justifie l'adresse : elle s'arrête à sa
  /// fin, le reste de la ligne n'est pas masqué.
  static int _finRetenue(
      String text, RegExpMatch match, int? exact, bool neutre) {
    final int fin;
    if (exact == null) {
      fin = _prolongeLiaison(text, match.end);
    } else if (neutre) {
      fin = exact;
    } else {
      fin = _prolongeLiaison(text, exact > match.end ? exact : match.end);
    }
    return _avantVoisinQuiDepasse(text, match.start, fin);
  }

  static final RegExp _premierMotDeCommune =
      RegExp('(?<!\\d)\\d{5}$_h+$_motCommune');

  /// P2-352 (principe 0) : un nom de commune qui contient une liaison (« LA
  /// CHAPELLE SUR », « SAINT ERME OUTRE ET ») prend le mot suivant comme
  /// dernier mot de commune même quand ce mot ouvre un nom de personne ou un
  /// établissement (« 12000 LA CHAPELLE SUR Sophie Verdier »). L'adresse plus
  /// longue l'emporte au chevauchement et la fin du nom reste en clair
  /// (« [ADRESSE_1] Verdier »). Quand un nom ou un établissement **dépasse** la
  /// fin de l'adresse en commençant dans ses mots de commune (après le
  /// premier), l'adresse s'arrête avant lui : l'entité voisine est alors
  /// masquée en entier. Sans liaison dans la commune, ou quand l'entité tient
  /// dans l'adresse, rien ne change (l'adresse la masque déjà).
  static int _avantVoisinQuiDepasse(String text, int debut, int fin) {
    final dernier = _premierMotDeCommune.allMatches(text.substring(debut, fin));
    if (dernier.isEmpty) return fin;
    final plancher = debut + dernier.last.end;
    final suite = text.substring(plancher, fin);
    var liaison = false;
    // Le premier mot peut porter lui-même la liaison derrière un trait
    // d'union (« Bourg-en », « Villeneuve-les ») : P2-361.
    final premier = dernier.last.group(0)!;
    final cp = premier.indexOf(RegExp(r'[\p{L}]', unicode: true));
    if (cp >= 0) {
      final segments = RegExp(r'\p{L}+', unicode: true)
          .allMatches(premier.substring(cp))
          .map((m) => m.group(0)!.toLowerCase())
          .skip(1);
      liaison = segments.any(_motsDeLiaison.contains);
    }
    for (final m in _motDeCommune.allMatches(suite)) {
      if (liaison) break;
      if (_motsDeLiaison.contains(m.group(0)!.toLowerCase())) {
        liaison = true;
        break;
      }
    }
    if (!liaison) return fin;
    var coupe = fin;
    final voisines = _entitesVoisines(text, debut, fin);
    for (final e in voisines) {
      // P2-365 : un candidat nom ou établissement qui chevauche un candidat
      // à format sûr (courriel, téléphone…) perd contre lui au chevauchement ;
      // couper devant lui laisserait le mot de commune sans entité
      // (« 12000 Bourg-en Bresse, Marie.Garnier@… »). L'adresse le garde.
      if (!e.structurel &&
          voisines
              .any((s) => s.structurel && s.start < e.end && s.end > e.start)) {
        continue;
      }
      if (e.end > fin &&
          e.start < fin &&
          e.start >= plancher &&
          e.start < coupe) {
        coupe = e.start;
      }
    }
    if (coupe == fin) return fin;
    while (coupe > plancher && RegExp(r'\s').hasMatch(text[coupe - 1])) {
      coupe--;
    }
    return coupe;
  }

  /// Mots de liaison qu'un nom de commune ne termine jamais (P2-344, décision
  /// du 3 décembre, point 26) : « BHUYS ET MORIN EN [BRIE] », « SAINT ERME
  /// OUTRE ET [RAMECOURT] », « LA CHAPELLE SUR MONT [BLANC] », « L [ILE] ». Le
  /// motif s'arrête au plafond de mots ; quand il tombe sur l'un de ceux-ci,
  /// la fin du nom est restée en clair (fuite partielle : 288 adresses du
  /// corpus des écritures hors référentiel, carte de P2-341). Le signal est
  /// structurel (aucun lexique de communes) : un nom ne finit pas sur « ET ».
  ///
  /// « DE », « DU », « DES », « AU » et « AUX » n'en font pas partie : ils
  /// ouvrent aussi du texte ordinaire (« BESANÇON ET ENVIRONS DU GRAND EST »,
  /// épinglé par `adresse_commune_longue_cedex_test.dart`). Leur cas reste une
  /// limite (`LIMITES.md`).
  static const Set<String> _motsDeLiaison = {
    'et', 'en', 'le', 'la', 'les', 'l', 'd', 'sur', 'sous', //
    'saint', 'sainte', 'st', 'ste', 'mont',
  };

  /// Mots de commune pris au plus après un mot de liaison (« L ILE » : un mot
  /// suffit ; deux liaisons de suite en demandent davantage).
  static const int _prolongationMax = 3;

  static final RegExp _motFinal = RegExp(r'\p{L}+$', unicode: true);
  static final RegExp _motApresLiaison =
      RegExp('[ \\u00A0\\u202F\'’-]{1,3}(?!$_titres$_finDeTitre)'
          '($_motCommune)');

  /// Liaison qui suit le plafond, avant un mot de commune (P2-351).
  static final RegExp _liaisonApresPlafond = RegExp(
      '[ \\u00A0\\u202F]+(?:et|en|sur|sous|les|le|la|l|d|de|du|des|au|aux)'
      "(?=[ \\u00A0\\u202F'’-])",
      caseSensitive: false);

  static final RegExp _codePostalEnFinDeLigne =
      RegExp('(?<!\\d)\\d{5}$_h+(?=[^\\n]*\$)');
  static final RegExp _motDeCommune =
      RegExp(r"[\p{L}\p{N}][\p{L}\p{N}'’]*", unicode: true);

  /// Vrai si le texte entre le dernier code postal de la ligne et [fin] compte
  /// quatre mots ou plus : le motif de commune prend un mot puis trois au plus
  /// (`_codePostalCommune`), le nom a donc touché son plafond (P2-351).
  static bool _communeAuPlafond(String text, int fin) {
    final debut = _debutDeLigneBorne(text, fin, 160);
    final segment = text.substring(debut, fin);
    Match? dernier;
    for (final m in _codePostalEnFinDeLigne.allMatches(segment)) {
      dernier = m;
    }
    if (dernier == null) return false;
    return _motDeCommune.allMatches(segment.substring(dernier.end)).length >= 4;
  }

  /// Candidats d'un autre type dont l'adresse ne coupe jamais un mot
  /// (P2-361) : noms et établissements (P2-351, P2-352), puis courriel,
  /// téléphone, identifiants et NIR/IBAN. Sans eux, « 02494 BHUYS ET MORIN EN
  /// Brie.Duprat@exemple.fr » prenait « Brie » comme mot de commune et le
  /// reste du courriel restait en clair.
  static const List<EntityDetector> _detecteursVoisins = [
    NameDetector(),
    EtablissementDetector(),
    EmailDetector(),
    TelephoneDetector(),
    IdentifiantDetector(),
    NirDetector(),
    IbanDetector(),
  ];

  /// Entités de noms ou d'établissements d'une fenêtre autour de `[debut, fin)`,
  /// avec leurs positions dans [text] (P2-351, P2-352). La fenêtre reste sur la
  /// ligne et ne déborde que de [_fenetreAvant] caractères avant et de
  /// [_fenetreApres] après : lire la ligne entière à chaque adresse rendait le
  /// coût quadratique sur une ligne très longue (`cout_casse_test`). Une entité
  /// qui chevauche `[debut, fin)` y est entière à la coupe près de sa fin, ce
  /// qui suffit : seul le chevauchement et le début comptent.
  static const int _fenetreAvant = 40;
  static const int _fenetreApres = 120;

  static List<({int start, int end, bool structurel})> _entitesVoisines(
      String text, int debut, int fin) {
    // Recherches bornées aux fenêtres (P2-373) : la ligne entière n'est jamais
    // lue, ce qui rendait le coût quadratique sur un texte d'une seule ligne.
    final a = _debutDeLigneBorne(text, debut, _fenetreAvant);
    final b = _finDeLigneBornee(text, fin, _fenetreApres);
    final fenetre = text.substring(a, b);
    final res = <({int start, int end, bool structurel})>[];
    for (var i = 0; i < _detecteursVoisins.length; i++) {
      // Les deux premiers détecteurs (noms, établissements) sont souples ;
      // les suivants lisent un format sûr.
      for (final e in _detecteursVoisins[i].detect(fenetre)) {
        res.add((start: e.start + a, end: e.end + a, structurel: i >= 2));
      }
    }
    return res;
  }

  /// Vrai si un détecteur de noms ou d'établissements trouve une entité qui
  /// chevauche `[debut, fin)` (P2-351). Appelée seulement quand la prolongation
  /// se déclenche ; la lecture est bornée à une fenêtre ([_entitesVoisines]).
  static bool _entiteVoisine(String text, int debut, int fin) {
    for (final e in _entitesVoisines(text, debut, fin)) {
      if (e.start < fin && e.end > debut) return true;
    }
    return false;
  }

  /// Fin de l'adresse prolongée sur la **même ligne** tant qu'elle finit sur
  /// un mot de liaison suivi d'un mot de commune à majuscule initiale (au plus
  /// [_prolongationMax] mots). Jamais au-delà d'un saut de ligne, d'une
  /// ponctuation ou d'un mot en minuscules : « 70000 Vesoul et Besançon »
  /// reste « [ADRESSE_1] et Besançon ». Le masquage ne peut que s'élargir.
  ///
  /// P2-351 : quand le nom a déjà atteint le plafond de quatre mots
  /// ([_communeAuPlafond]), la prolongation se poursuit aussi devant un mot de
  /// liaison qui **suit** le dernier mot (« SAINT FELIX DE EILLAC [ET
  /// MORTEMART] », « ESCUEILLENS ET IAINT JUST [DE BELENGARD] »). « DE », « DU »,
  /// « DES », « AU », « AUX » ne comptent que dans cette position, après le
  /// plafond : un nom qui **finit** sur l'un d'eux garde son comportement
  /// (« BESANÇON ET ENVIRONS DU GRAND EST », épinglé). Un mot qui n'est pas une
  /// liaison après le plafond (« LAVAL D AURELLE ») n'est jamais pris : sans
  /// référentiel des communes, ce serait un pari.
  static int _prolongeLiaison(String text, int fin) {
    final auPlafond = _communeAuPlafond(text, fin);
    var f = fin;
    for (var i = 0; i < _prolongationMax; i++) {
      final debut = f > 24 ? f - 24 : 0;
      final dernier = _motFinal.firstMatch(text.substring(debut, f));
      if (dernier == null) return f;
      final avantMot = debut + dernier.start;
      // Le mot final doit être un mot entier (précédé d'un non-lettre).
      if (avantMot > 0 &&
          RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(text[avantMot - 1])) {
        return f;
      }
      final mot = dernier.group(0)!.toLowerCase();
      if (!_motsDeLiaison.contains(mot)) {
        // Dernier mot sans liaison : seul un nom au plafond se poursuit, devant
        // une liaison suivie d'un mot de commune.
        if (!auPlafond) return f;
        final liaison = _liaisonApresPlafond.matchAsPrefix(text, f);
        if (liaison == null) return f;
        final suite = _motApresLiaison.matchAsPrefix(text, liaison.end);
        if (suite == null) return f;
        // Garde (P2-351, principe 0) : jamais avaler le début d'un nom ou d'un
        // établissement voisin. L'adresse plus longue l'emporterait au
        // chevauchement et la fin de l'entité resterait en clair.
        if (_entiteVoisine(text, f, suite.end)) return f;
        f = suite.end;
        continue;
      }
      final suite = _motApresLiaison.matchAsPrefix(text, f);
      if (suite == null) return f;
      // Garde (P2-352, principe 0), la même que pour la liaison après le
      // plafond : un nom qui finit sur une liaison (« LA CHAPELLE SUR ») ne
      // doit pas prendre le début d'un nom ou d'un établissement voisin
      // (« Sophie Verdier »). L'adresse plus longue l'emporterait au
      // chevauchement et « Verdier » resterait en clair. On s'arrête avant.
      if (_entiteVoisine(text, f, suite.end)) return f;
      f = suite.end;
    }
    return f;
  }

  /// Position du code postal dans une adresse reconnue par un motif de voie :
  /// le dernier nombre de cinq chiffres suivi d'un blanc (le nom de commune
  /// et « CEDEX n » n'en contiennent pas).
  static final RegExp _codePostalDansVoie = RegExp('(?<!\\d)\\d{5}$_h');

  // P2-911 : commune derrière « à », après une voie numérotée sans code postal.

  /// Mot à initiale capitale, entier, jamais le début d'un courriel ni une
  /// civilité, qui annonce une personne lue par son détecteur.
  static const String _motPropre = '(?!(?:$_titres|M)$_finDeTitre)'
      '(?![A-ZÀ-ÖØ-ÞŒ]\\.)'
      "[A-ZÀ-ÖØ-ÞŒ][A-Za-zÀ-ÖØ-öø-ÿœŒ'’-]*"
      "(?![\\wÀ-ÖØ-öø-ÿœŒ'’@+%-]|\\.[\\wÀ-ÿ])";

  /// « , à Commune » ou « à Commune » juste derrière une voie (groupe 1 : tous
  /// les mots à capitale qui se suivent, pour ne jamais couper un nom en deux),
  /// puis le code postal qui la suit (parenthèses, virgule ou tiret). Sans lui,
  /// l'adresse allongée priverait la lecture « commune + code postal » de sa
  /// commune et le code postal repasserait en clair.
  static final RegExp _aCommune = RegExp(
    ',?$_h+[àÀ]$_h+'
    '($_motPropre'
    '(?:(?:[ \\t\\u00A0\\u202F-]+(?:de|du|des|la|le|les|aux|sur|sous|en))*'
    "[ \\t\\u00A0\\u202F-]+(?:[dl]['’])?$_motPropre)*)"
    '(?:$_h*(?:[,–—-]$_h*)?(?:\\($_h*)?\\d{5}(?![\\wÀ-ÿ@+%]|[.-]\\d)'
    '(?:$_h*\\))?)?',
  );

  static final Set<String> _toutesLesCommunes = {
    for (final liste in communesParDepartement.values)
      for (final k in liste.split('\n'))
        if (k.isNotEmpty) k,
  };

  /// Vrai si [nom] est une commune du référentiel, en entier. Un mot seul qui
  /// est aussi un prénom est refusé : il peut désigner une personne.
  static bool _estCommuneConnue(String nom) =>
      _toutesLesCommunes.contains(_cleCommune(nom)) &&
      !frenchFirstNames.contains(normName(nom).toLowerCase());

  /// Voie au nom écrit en minuscules (« 87, rue des vieilles forges à
  /// Héricourt ») : seule la commune connue derrière « à » en fait une adresse.
  /// Types de voie sans autre sens courant (ni « cours », ni « place »).
  static final RegExp _patternVoieMinusculeCommune = RegExp(
    '(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?'
    '(?:${[
      'rue', 'avenue', 'boulevard', 'impasse', 'chemin', 'allée', //
    ].map(_ci).join('|')})$_h+'
    "(?:(?:de|du|des)$_h+(?:la$_h+|l['’])?|d['’])"
    "[a-zà-öø-ÿœ'’-]+(?:$_h+[a-zà-öø-ÿœ'’-]+){0,3}?"
    '(?=,?$_h+à$_h)',
  );

  static final RegExp _codePostalIsole = RegExp(r'(?<!\d)\d{5}(?!\d)');

  /// Agrandit les voies sans code postal jusqu'à la commune qui suit « à ».
  ///
  /// Passe **additive** : elle tourne après toutes les autres lectures, et une
  /// adresse agrandie absorbe en entier celles qu'elle touche. Aucun caractère
  /// masqué avant elle ne redevient visible.
  void _ajouteCommunesApresLaVoie(String text, List<DetectedEntity> results) {
    final voies = <({int start, int end})>[
      for (final e in results)
        if (!_codePostalIsole.hasMatch(e.value) &&
            _patternSansCodePostal.matchAsPrefix(text, e.start) != null &&
            _patternVoieEtablissement.matchAsPrefix(text, e.start) == null)
          (start: e.start, end: e.end),
      for (final m in _patternVoieMinusculeCommune.allMatches(text))
        (start: m.start, end: m.end),
    ];
    final agrandies = <({int start, int end})>[
      for (final voie in voies)
        if (_aCommune.matchAsPrefix(text, voie.end) case final m?
            when _estCommuneConnue(m.group(1)!))
          (start: voie.start, end: m.end),
    ];
    if (agrandies.isEmpty) return;

    // Une seule passe sur les empans triés : ceux qui se chevauchent forment un
    // groupe, remplacé par une adresse unique s'il contient une voie agrandie.
    final empans = <({int start, int end, DetectedEntity? entite})>[
      for (final e in results) (start: e.start, end: e.end, entite: e),
      for (final a in agrandies) (start: a.start, end: a.end, entite: null),
    ]..sort((a, b) => a.start - b.start);
    results.clear();
    for (var i = 0; i < empans.length;) {
      final debut = empans[i].start;
      var fin = empans[i].end;
      var agrandie = false;
      var j = i;
      for (; j < empans.length && empans[j].start < fin; j++) {
        if (empans[j].end > fin) fin = empans[j].end;
        agrandie |= empans[j].entite == null;
      }
      if (agrandie) {
        results.add(DetectedEntity(
          type: EntityType.adresse,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.55,
        ));
      } else {
        results.addAll([for (var k = i; k < j; k++) empans[k].entite!]);
      }
      i = j;
    }
  }

  /// Ce qui peut précéder le numéro d'une voie en minuscules (P2-953) : début
  /// de texte ou de ligne, ponctuation, ou mot qui annonce un lieu de vie ou de
  /// passage. Sans cela, le numéro d'un libellé (« fiche 7 chemin de
  /// l'autonomie ») était lu comme un numéro de rue. Liste fermée : un mot absent
  /// laisse l'adresse en clair, comme avant cette règle.
  static final RegExp _avantVoieBasse = RegExp(
    '(?:^|[\\n\\r,:;.!?()\\[\\]«»"|•·>–—-]|(?<![\\wÀ-ÿ])(?:${[
      'au', 'à', 'du', 'chez', 'habite', 'habitent', 'habitant', 'vit', //
      'vivant', 'réside', 'résidant', 'demeure', 'demeurant', 'loge', 'logé', //
      'logée', 'adresse', 'domicile', 'domicilié', 'domiciliée', //
      'actuellement', 'passe', 'passer', 'emménagé',
    ].map(_ci).join('|')}))[ \\t\\u00A0\\u202F]*\$',
  );

  /// Voie en minuscules **sans code postal** (P2-953) : « il habite 18 rue des
  /// lilas ». Numéro collé au type, puis particule et nom. Cinq types seulement,
  /// ceux de la fiche. Groupe `nu` : « de » ou « d' » sans article, la forme des
  /// expressions courantes (« 3 chemin de fer », « 1 boulevard de sortie »).
  static final RegExp _patternVoieBasse = RegExp(
    '(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?'
    '(?:${[
      'rue',
      'chemin',
      'impasse',
      'avenue',
      'boulevard'
    ].map(_ci).join('|')})'
    '$_h+'
    "(?:de$_h+la$_h+|de$_h+l['’]|du$_h+|des$_h+|(?<nu>de$_h+|d['’]))"
    '(?<mot>$_motBas)',
  );

  static const String _motBas = "[a-zà-öø-ÿœ][a-zà-öø-ÿœ'’-]*";

  static final RegExp _suiteBasse = RegExp(
    "$_h+(?<lien>(?:de$_h+(?:la$_h+|l['’])?|du$_h+|d['’]))?(?<mot>$_motBas)"
    '(?![\\wÀ-ÿ])',
  );

  /// Mots qui en appellent un autre (« vieilles forges », « trois frères »,
  /// « maréchal foch ») : sans le suivant, la fin du nom resterait en clair.
  static const Set<String> _amorcesDeNom = {
    'vieux', 'vieil', 'vieille', 'vieilles', 'grand', 'grande', 'grands', //
    'grandes', 'petit', 'petite', 'petits', 'petites', 'beau', 'beaux', //
    'belle', 'belles', 'deux', 'trois', 'quatre', 'cinq', 'sept', 'anciens', //
    'frères', 'sœurs', 'soeurs', 'général', 'maréchal', 'colonel', //
    'commandant', 'capitaine', 'docteur', 'professeur', 'président', 'abbé', //
    'saint', 'sainte',
  };

  /// Adjectifs qui terminent un nom de voie (« moulin neuf », « côte rouge »).
  static const Set<String> _epithetesDeVoie = {
    'neuf', 'neuve', 'vert', 'verte', 'verts', 'vertes', 'blanc', 'blanche', //
    'blancs', 'blanches', 'rouge', 'rouges', 'noir', 'noire', 'haut',
    'haute', //
    'basse', 'fleuri', 'fleurie', 'perdu', 'perdue',
  };

  /// Têtes de nom suivies d'un complément (« croix de pierre », « champ de
  /// mars », « général de gaulle »). Liste fermée : « la gare du côté droit »
  /// ne doit pas entrer dans l'adresse.
  static const Set<String> _tetesAComplement = {
    'croix', 'champ', 'pont', 'fontaine', 'général', 'four', 'clos', 'pré', //
    'puits', 'mont', 'val', 'moulin', 'porte', 'tour', 'source',
  };

  /// Mots qui ne font jamais partie d'un nom de voie derrière une amorce.
  static const Set<String> _horsNomDeVoie = {
    'depuis', 'et', 'ou', 'à', 'a', 'au', 'avec', 'chez', 'pour', 'sans', //
    'dans', 'est', 'sur', 'en', 'demain', 'hier', 'seul', 'seule', 'le', 'la',
    'les', 'un', 'une', 'ce', 'il', 'elle', 'vers', 'puis', 'mais',
  };

  /// Expressions en « de » + nom qui ne sont pas des voies, même quand le nom
  /// est aussi celui d'une commune.
  static const Set<String> _locutionsNues = {
    'fer', 'table', 'vie', 'croix', 'ronde', 'randonnée', 'guérison', //
  };

  /// Provinces et régions, noms de voie courants qui ne sont pas des communes
  /// (« rue d'alsace »).
  static const Set<String> _regionsDeVoie = {
    'alsace', 'anjou', 'artois', 'auvergne', 'bourgogne', 'bretagne', //
    'lorraine', 'normandie', 'provence', 'savoie',
  };

  /// Vrai si le mot qui suit « de » ou « d' » sans article est un nom de voie :
  /// commune, province, ou nom composé sur un prénom (« jean-jaurès »).
  static bool _nomApresDeNu(String mot) =>
      !_locutionsNues.contains(mot) &&
      (_estCommuneConnue(mot) ||
          _regionsDeVoie.contains(mot) ||
          frenchFirstNames.contains(normName(mot).toLowerCase()) ||
          (mot.contains('-') &&
              frenchFirstNames
                  .contains(normName(mot.split('-').first).toLowerCase())));

  /// Fin du nom de voie à partir du premier mot.
  static int _finNomVoieBasse(String text, int fin, String premier) {
    var mot = premier;
    for (var i = 0; i < 2; i++) {
      final m = _suiteBasse.matchAsPrefix(text, fin) as RegExpMatch?;
      if (m == null) break;
      final suivant = m.namedGroup('mot')!;
      if (_horsNomDeVoie.contains(suivant)) break;
      final admis = m.namedGroup('lien') != null
          ? _tetesAComplement.contains(mot)
          : _amorcesDeNom.contains(mot) ||
              frenchFirstNames.contains(normName(mot).toLowerCase()) ||
              _epithetesDeVoie.contains(suivant);
      if (!admis) break;
      fin = m.end;
      mot = suivant;
    }
    return fin;
  }

  /// Ajoute les voies en minuscules (P2-953). Passe **additive** : elle ne
  /// touche à aucune adresse déjà reconnue, et s'arrête devant le premier nom,
  /// établissement ou identifiant que les autres détecteurs voient. Un empan qui
  /// en chevaucherait un le ferait écarter par `resolveOverlaps`, ou empêcherait
  /// un dossier d'apprendre le nom pour la pièce suivante (décision 261).
  void _ajouteVoiesEnMinuscules(String text, List<DetectedEntity> results) {
    final ajouts = <DetectedEntity>[];
    for (final m in _patternVoieBasse.allMatches(text)) {
      final mot = m.namedGroup('mot')!;
      if (_horsNomDeVoie.contains(mot)) continue;
      // « rue de la clinique… » reste à la règle de P2-521, qui exige un nom
      // propre derrière le type d'établissement.
      if (_typesEtablissementDansVoie.contains(mot)) continue;
      final avant = m.start > 24 ? m.start - 24 : 0;
      if (!_avantVoieBasse.hasMatch(text.substring(avant, m.start))) continue;
      // « de » sans article : seulement devant un nom reconnu (« rue de
      // vesoul »), la forme est sinon celle d'une expression courante.
      if (m.namedGroup('nu') != null && !_nomApresDeNu(mot)) continue;
      var fin = _finNomVoieBasse(text, m.end, mot);
      for (final e in _entitesVoisines(text, m.start, fin)) {
        if (e.start < fin && e.end > m.start) fin = e.start;
      }
      // Les noms en minuscules (« rue de marie curie ») ont leur détecteur à
      // part, lu sur la seule fenêtre de la voie.
      final a = _debutDeLigneBorne(text, m.start, _fenetreAvant);
      final b = _finDeLigneBornee(text, fin, _fenetreApres);
      for (final e
          in const NomMinusculesDetector().detect(text.substring(a, b))) {
        if (e.start + a < fin && e.end + a > m.start) fin = e.start + a;
      }
      while (fin > m.start && text[fin - 1].trim().isEmpty) {
        fin--;
      }
      // Coupé avant la particule : il ne reste pas d'adresse à masquer.
      if (fin <= m.start || fin < m.end - mot.length - 1) continue;
      final debut = m.start;
      if (results.any((e) => e.start < fin && e.end > debut)) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.55,
      ));
    }
    results.addAll(ajouts);
  }

  /// Fin du nom exact pour [match] en texte tout en capitales, sinon `null`.
  /// [seul] : le motif est « code postal + commune » (le code postal ouvre le
  /// texte reconnu) ; sinon il est cherché derrière la voie.
  static int? _nomExact(String text, RegExpMatch match, bool capitales,
      {required bool seul}) {
    if (!capitales) return null;
    if (seul) return _finNomExact(text, match.start);
    final dans = match.group(0)!.lastIndexOf(_codePostalDansVoie);
    return dans < 0 ? null : _finNomExact(text, match.start + dans);
  }

  /// « œ » et « Œ » sont hors de la classe de lettres des noms de voie :
  /// « rue du Sacré-Cœur » était coupé après « Sacré-C » (P2-971). Le texte est
  /// RELU avec « é » et « É » à leur place (mêmes positions), comme pour les
  /// établissements (P2-942), et les deux lectures sont **unies** : élargir les
  /// classes changerait le verdict des filtres et pourrait démasquer.
  /// P2-1668 (mesure `agent/specs/P2-1658.md`) : « BP 525, » juste devant une
  /// adresse lue. La vue de détection ayant recollé « BP 42⏎75001 », la ligne
  /// d'avant est lue aussi. Sans adresse derrière, rien n'est lu : « La BP est
  /// à 12 mmHg », « CS de garde ».
  static final RegExp _boitePostaleAvant = RegExp(
    '(?<![\\wÀ-ÿ])(?:BP|B\\.P\\.|CS|TSA|[Bb]o[îi]te$_h+[Pp]ostale)'
    '$_h{0,3}\\d{1,6}$_h*[,–-]?$_h*\$',
  );

  static List<DetectedEntity> _avecBoitePostale(
      String text, List<DetectedEntity> lues) {
    return [
      for (final e in lues) _etendue(text, e, lues),
    ];
  }

  static DetectedEntity _etendue(
      String text, DetectedEntity e, List<DetectedEntity> lues) {
    final depuis = e.start > 40 ? e.start - 40 : 0;
    final m = _boitePostaleAvant.firstMatch(text.substring(depuis, e.start));
    if (m == null) return e;
    final debut = depuis + m.start;
    if (lues
        .any((o) => !identical(o, e) && o.start < e.start && o.end > debut)) {
      return e;
    }
    return DetectedEntity(
      type: e.type,
      start: debut,
      end: e.end,
      value: text.substring(debut, e.end),
      confidence: e.confidence,
      tier: e.tier,
      provenance: e.provenance,
    );
  }

  @override
  List<DetectedEntity> detect(String text) {
    try {
      return _avecBoitePostale(
          text,
          _avecColonnes(
              text,
              _avecNumeroAvant(
                  text,
                  _sansCodes(
                      text,
                      _avecEtrangeres(
                          text, _avecComplements(text, _lues(text)))))));
    } finally {
      // P2-1217 : les clés disent les départements des adresses lues.
      _communesLues.clear();
    }
  }

  /// Numéro de voie coupé de sa voie par une fin de ligne (P2-1319). Ni une
  /// année (19xx, 20xx), ni un morceau de nombre, de date ou de référence.
  static final String _numeroCoupe = '(?<![\\wÀ-ÿ/.:,°-])'
      '(?!(?:19|20)\\d\\d(?!\\d))$_numero';

  /// La fin de ligne entre le numéro et sa voie, une virgule admise.
  static const _finDeLigneApresNumero = ',?$_h*\\r?\\n$_h*';

  /// Numéro en fin de la ligne qui précède une voie **déjà reconnue** comme
  /// adresse. Devant le numéro : le début de la ligne, ou un mot (un nombre
  /// avant lui ferait mordre sur un téléphone ou un identifiant), et jamais
  /// un mot qui numérote autre chose (« page 3 », « chambre 4 »).
  static final RegExp _numeroEnBoutDeLigne = RegExp(
    '(?:(?:^|\\n)$_h*'
    '|(?<![A-Za-zÀ-ÿ])'
    '(?!(?:${[
      'page',
      'pages',
      'p',
      'chambre',
      'ch',
      'lit'
    ].map(_ci).join('|')})'
    '(?![A-Za-zÀ-ÿ]))'
    '[A-Za-zÀ-ÿ]+\\.?$_h*[:,]?$_h+)'
    '($_numeroCoupe)$_finDeLigneApresNumero\$',
  );

  /// Sans code postal, la voie seule n'est pas lue : le numéro doit alors
  /// ouvrir sa ligne ou suivre un mot d'adresse. « Il y a 12⏎cours » reste.
  static final RegExp _patternNumeroLigneAvant = RegExp(
    '(?<![\\wÀ-ÿ])(?=\\d)'
    '(?<=^$_h*|(?<![A-Za-zÀ-ÿ])(?:${[
      'demeurant', 'demeure', 'habite', 'habitant', 'domicilié', //
      'domiciliée', 'domicile', 'résidant', 'réside', 'adresse', 'sis', 'sise',
      'au',
    ].map(_ci).join('|')})$_h*:?$_h*)'
    '$_numeroCoupe$_finDeLigneApresNumero'
    '(?:${_voiesSansCodePostal.map(_ci).join('|')})\\.?$_h+'
    '(?:$_particuleVoie)*$_motVoie'
    '(?:[ \\t-]+(?:$_particuleVoie)*$_motVoie){0,4}'
    // Jamais la moitié d'un code postal : « 70150 » donnait « [ADRESSE_1]0 ».
    '(?![\\wÀ-ÿ])',
    multiLine: true,
  );

  static final RegExp _voieEnTete = RegExp('$_voieMotif(?![\\wÀ-ÿ])');

  /// Fenêtre relue avant une voie pour y trouver son numéro.
  static const _fenetreNumero = 60;

  /// Rattache à sa voie le numéro resté sur la ligne du dessus. Règle qui
  /// n'ajoute que du masquage : les empans qui se chevauchent sont unis.
  static List<DetectedEntity> _avecNumeroAvant(
      String text, List<DetectedEntity> entites) {
    if (!text.contains('\n')) return entites;
    DetectedEntity adresse(int start, int end) => DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.55,
        );
    final ajouts = <DetectedEntity>[
      for (final m in _patternNumeroLigneAvant.allMatches(text))
        adresse(m.start, m.end),
    ];
    for (final e in entites) {
      if (_voieEnTete.matchAsPrefix(text, e.start) == null) continue;
      final depart = e.start > _fenetreNumero ? e.start - _fenetreNumero : 0;
      final avant = text.substring(depart, e.start);
      final m = _numeroEnBoutDeLigne.firstMatch(avant);
      if (m == null) continue;
      final debut = depart + avant.lastIndexOf(m.group(1)!);
      ajouts.add(adresse(debut, e.end));
    }
    if (ajouts.isEmpty) return entites;
    return _unies(text, [...entites, ...ajouts]);
  }

  /// Code postal suivi d'un mot à capitale.
  static final RegExp _codeEtCommune =
      RegExp(r'(?<!\d)\d{5}[ \t\u00A0\u202F]+[A-ZÀ-ÖØ-ÞŒ]\p{L}', unicode: true);

  /// Début d'une voie dans une case : « numéro, type de voie » où qu'il soit,
  /// ou un type de voie en tête de case.
  static final RegExp _debutDeVoie = RegExp(
    '(?:(?<![\\wÀ-ÿ])$_numero$_h*(?:,$_h*)?|^$_h*)(?<![\\wÀ-ÿ])'
    '(?:${[
      for (final a in _adjectifsDeVoie) '${_ci(a)}[ -]+',
    ].join('|')})?'
    '$_voieMotif$_h+(?=[\\wÀ-ÿŒœ])',
  );

  /// Au-delà, la case est une phrase, pas une voie.
  static const _voieDeColonneMax = 100;

  /// Deux colonnes écrites rang par rang (P2-1363) : « 27 rue X⇥3 rue Y » au-
  /// dessus de « 70000 Vesoul⇥39100 Dole ». Le code postal de la première
  /// adresse n'est pas derrière elle mais sous elle : seule la seconde était
  /// lue. La preuve exigée est forte (une tabulation, puis une ligne qui porte
  /// DEUX codes postaux) ; la règle ne fait qu'ajouter du masquage.
  static List<DetectedEntity> _avecColonnes(
      String text, List<DetectedEntity> entites) {
    if (!text.contains('\t')) return entites;
    final lignes = text.split('\n');
    final ajouts = <DetectedEntity>[];
    var debutLigne = 0;
    for (var i = 0; i + 1 < lignes.length; i++) {
      final ligne = lignes[i];
      if (ligne.contains('\t') &&
          _codeEtCommune.allMatches(lignes[i + 1]).take(2).length == 2) {
        var debutCase = debutLigne;
        final cases = ligne.split('\t');
        // La dernière case finit sa ligne : les motifs ordinaires la lisent.
        for (var c = 0; c + 1 < cases.length; c++) {
          final contenu = cases[c].trimRight();
          final m = _debutDeVoie.firstMatch(contenu);
          if (m != null && contenu.length - m.start <= _voieDeColonneMax) {
            var start = debutCase + m.start;
            while (_estSeparateur(text.codeUnitAt(start))) {
              start++;
            }
            final end = debutCase + contenu.length;
            ajouts.add(DetectedEntity(
              type: EntityType.adresse,
              start: start,
              end: end,
              value: text.substring(start, end),
              confidence: 0.55,
            ));
          }
          debutCase += cases[c].length + 1;
        }
      }
      debutLigne += ligne.length + 1;
    }
    if (ajouts.isEmpty) return entites;
    return _unies(text, [...entites, ...ajouts]);
  }

  /// Cinq chiffres suivis de mots : la forme d'un code postal et sa commune.
  static final RegExp _codeEtMots =
      RegExp(r'^\d{5}((?:[ \u00A0\u202F]+\p{L}+)+)$', unicode: true);

  /// Ce qui est collé devant : lettres et tiret.
  static final RegExp _colle = RegExp(r'(\p{L}*)-?$', unicode: true);
  static final RegExp _lettreOuTiret = RegExp(r'[\p{L}-]', unicode: true);

  /// Préfixes de pays et de courrier qui précèdent un vrai code postal.
  static const _prefixesDeCodePostal = {
    'F', 'FR', 'MC', 'D', 'DE', 'E', 'ES', 'I', 'IT', //
    'CS', 'BP', 'CP', 'TSA', 'ZA', 'ZI', 'ZAC',
  };

  /// Réduit à ses chiffres le « code postal » lu au milieu d'un code (« N° X12345 Examen »,
  /// P2-1059) quand **tous** les mots qui le suivent sont des noms communs de
  /// [nomsCommunsSujet], dont aucun n'est un patronyme INSEE. Un mot inconnu
  /// reste masqué : cette lecture est parfois la seule à masquer le patronyme
  /// écrit derrière un numéro de dossier.
  static List<DetectedEntity> _sansCodes(
          String text, List<DetectedEntity> entites) =>
      [
        for (final e in entites)
          if (!_estUnCode(text, e))
            e
          else
            // Les chiffres restent masqués : ce sont ceux d'un dossier ou d'une
            // pièce (décision 288). Seuls les mots courants redeviennent
            // lisibles.
            DetectedEntity(
              type: EntityType.identifiant,
              start: e.start,
              end: e.start + 5,
              value: e.value.substring(0, 5),
              confidence: e.confidence,
            ),
      ];

  static bool _estUnCode(String text, DetectedEntity e) {
    if (e.start == 0 || !_lettreOuTiret.hasMatch(text[e.start - 1])) {
      return false;
    }
    final m = _codeEtMots.firstMatch(e.value);
    if (m == null) return false;
    final devant = text.substring(e.start > 8 ? e.start - 8 : 0, e.start);
    final prefixe = _colle.firstMatch(devant)!.group(1)!;
    if (_prefixesDeCodePostal.contains(prefixe.toUpperCase())) return false;
    return m.group(1)!.trim().split(RegExp(r'[ \u00A0\u202F]+')).every((mot) =>
        nomsCommunsSujet.contains(mot
            .toLowerCase()
            .replaceAll(RegExp('[éèêë]'), 'e')
            .replaceAll(RegExp('[àâ]'), 'a')
            .replaceAll(RegExp('[îï]'), 'i')
            .replaceAll(RegExp('[ôö]'), 'o')
            .replaceAll(RegExp('[ùûü]'), 'u')
            .replaceAll('ç', 'c')));
  }

  /// Fin de mot, lettres accentuées comprises.
  static const _finDeMot = r'(?![\p{L}\p{M}\p{N}])';

  /// Libellé ou verbe qui annonce une adresse (P2-1016) : c'est lui qui fait la
  /// preuve, aucun type de voie n'est alors exigé.
  static final RegExp _libelleAdresse = RegExp(
    r'(?<![\p{L}\p{N}])(?:'
    // « Adresse : », « Adresse du domicile : », « "street_address": » ; le
    // deux-points (ou la cellule suivante) est exigé.
    r'(?:street[ _-]?address|adresse|address)'
    r'(?:[ \t_-]+[\p{L}’\x27]{1,15}){0,3}'
    r'[ \t\u00A0\u202F]*["\x27]?[ \t\u00A0\u202F]*(?:[:=>]|\t|\|)'
    r'[ \t\u00A0\u202F]*(?:\r?\n[ \t]*)?["\x27]?[ \t\u00A0\u202F]*'
    r'|(?:demeurant|domicili[ée]{1,2}|domicile situé|situ[ée]{1,2})'
    r'(?:[ \t]*:)?[ \t\u00A0\u202F]+(?:(?:au|à)[ \t\u00A0\u202F]+)?'
    r')',
    caseSensitive: false,
    unicode: true,
  );

  /// Mots à majuscule initiale qui ne nomment jamais une voie : renvois,
  /// rubriques, pièces d'un bâtiment, mois.
  static final String _motsHorsVoie = '(?:${[
    'voir', 'annexe', 'bâtiment', 'batiment', 'page', 'pages', 'chez', //
    'bureau', 'salle', 'chambre', 'service', 'idem', 'formulaire', 'pièce',
    'piece', 'dossier', 'tableau', 'article', 'paragraphe', 'courrier',
    'ligne', 'poste', 'tél', 'tel', 'téléphone', 'étage', 'etage', 'depuis',
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
    'septembre', 'octobre', 'novembre', 'décembre', 'lundi', 'mardi',
    'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', 'ans', 'mois',
    'jours', 'heures', 'euros', 'personnes', 'patients', 'résidents',
    'section', 'chapitre', 'point', 'code', 'numéro', 'inconnue', 'même',
    // « Cedex » appartient aux adresses françaises, lues plus haut.
    'cedex',
  ].map(_ci).join('|')})$_finDeMot';

  /// Civilités : elles annoncent une personne, jamais un mot de voie.
  static final String _civiliteEtrangere =
      '(?:(?:M|MM|Mr|Mrs|Ms|Mme|Mlle|Dr|Pr|Me|Madame|Monsieur|Mademoiselle|'
      'MADAME|MONSIEUR)$_finDeMot)';

  /// Mot d'un nom de voie ou de ville : majuscule initiale.
  static final String _motEtranger =
      '(?!$_civiliteEtrangere|$_motsHorsVoie)\\p{Lu}[\\p{L}\\p{M}’\x27-]{0,30}';

  static const _particuleEtrangere =
      '(?:(?:de|del|della|delle|dei|di|da|do|das|dos|la|las|los|le|von|van|der|'
      'den|het|of|the|upon|am|an)[ ]+)';

  /// Types de voie étrangers écrits en mot à part derrière le nom.
  static final String _typeAnglais = '(?:${[
    'street', 'road', 'avenue', 'lane', 'boulevard', 'crescent', 'terrace', //
    'drive', 'court', 'close', 'way', 'square', 'place',
  ].map((t) => '${t[0].toUpperCase()}${_ci(t.substring(1))}').join('|')})'
      '$_finDeMot';

  /// Sans libellé, seulement les types qui n'ont pas d'autre usage courant :
  /// « Drive », « Court », « Way », « Square » nomment aussi des outils.
  static final String _typeAnglaisSur = '(?:${[
    'street', 'road', 'avenue', 'lane', 'boulevard', 'crescent', 'terrace', //
  ].map((t) => '${t[0].toUpperCase()}${_ci(t.substring(1))}').join('|')})'
      '$_finDeMot';

  /// Jamais la tête d'une date ou d'une heure : l'option « dates et heures »
  /// écarte en entier celle qu'une adresse entame, et le reste (« mars 2026 »)
  /// repartait en clair.
  static final String _pasUneDate =
      r'(?![-/.:]\d|[ \u00A0\u202F]?[hH](?![\p{L}])'
      r'|[ \t\u00A0\u202F]+(?:(?:au|et)[ ]+\d|(?:'
      '${[
    'janvier', 'février', 'fevrier', 'mars', 'avril', 'mai', 'juin', //
    'juillet', 'août', 'aout', 'septembre', 'octobre', 'novembre', 'décembre',
    'decembre', 'janv', 'févr', 'fevr', 'avr', 'juil', 'sept', 'oct', 'nov',
    'déc', 'dec',
  ].map(_ci).join('|')})(?![\\p{L}])))';

  static final String _numeroEtranger =
      r'\d{1,5}(?:[ ]?[a-gi-zA-GI-Z](?![\p{L}]))?(?:[-/]\d{1,4})?'
      '$_pasUneDate';

  /// Derrière un libellé : un numéro puis des mots (« 75 Grangatan », « 271
  /// Contrada Verdi »), ou des mots puis un numéro (« Maudlaan 194 »).
  static final RegExp _voieLibellee = RegExp(
    '(?:$_numeroEtranger,?[ ]+(?:$_particuleEtrangere){0,2}'
    '(?:$_motEtranger)(?:[ ]+(?:$_particuleEtrangere){0,2}'
    '(?!$_typeAnglais)$_motEtranger){0,3}?(?:[ ]+$_typeAnglais|'
    '(?:[ ]+(?:$_particuleEtrangere){0,2}$_motEtranger){0,3})'
    '|(?:$_motEtranger)(?:[ ]+(?:$_particuleEtrangere){0,2}$_motEtranger)'
    '{0,3},?[ ]+$_numeroEtranger)$_finDeMot',
    unicode: true,
  );

  /// Sans libellé : il faut un mot de voie étranger **et** un numéro.
  static final RegExp _voieEtrangere = () {
    const suffixe = '(?:straat|laan|dreef|gracht|strasse|straße|gasse|platz|'
        'weg|gatan|vägen|stigen|gade|vej)';
    final colle = '\\p{Lu}[\\p{L}\\p{M}’\x27-]{2,30}?$suffixe$_finDeMot';
    final enTete = '(?:Via|VIA|Viale|Calle|CALLE|Corso|Piazza|Contrada|Vicolo|'
        'Rua|Avenida)$_finDeMot(?:[ ]+(?:$_particuleEtrangere){0,2}'
        '$_motEtranger){1,3}';
    return RegExp(
      r'(?<![\p{L}\p{N}])(?:'
      '$_numeroEtranger,?[ ]+(?:(?:$_motEtranger[ ]+){1,3}?$_typeAnglaisSur'
      '|$colle|$enTete)'
      '|(?:$colle|$enTete),?[ ]+$_numeroEtranger$_finDeMot)',
      unicode: true,
    );
  }();

  /// Code postal (chiffres, néerlandais, britannique) et sa ville.
  static final String _codePostalEtVille =
      '(?:,[ ]*|[ ]+)(?:\\d{4}[ ]?[A-Z]{2}|[A-Z]{1,2}\\d[A-Z\\d]?[ ]?\\d[A-Z]{2}'
      // Quatre chiffres seuls sont souvent une année : la ville est exigée.
      '|(?:[A-Z]{1,2}-)?\\d{5,6}|\\d{3}[ ]\\d{2}|\\d{4}(?=[ ]+\\p{Lu}))$_finDeMot'
      '(?:[ ]+$_motEtranger){0,3}';

  /// Mots qui ouvrent un complément derrière une adresse déjà masquée
  /// (P2-1051). La capitale est exigée pour ceux qui sont aussi des mots
  /// français (« suite 2 du signalement » reste lisible).
  static const _motsDeFin = '(?:Apt|APT|apt|Appt|APPT|appt|Apartment|'
      'APARTMENT|apartment|Suite|SUITE|Studio|STUDIO|Piso|PISO|Puerta|PUERTA|'
      'Porte|PORTE|porte|Flat|FLAT|Unit|UNIT)';

  static final String _numeroDeFin = '(?:[Nn]°[ ]*)?'
      '\\d{1,5}(?:[A-Za-z]|[º°ª])?(?![\\p{L}\\p{N}])$_pasUneDate';

  /// « , Studio 84C » : le mot et son numéro (groupe 1).
  static final RegExp _complementDeFin = RegExp(
    '(?:,[ ]*|[ ]+)($_motsDeFin$_finDeMot\\.?[ ]*$_numeroDeFin)',
    unicode: true,
  );

  /// La lecture précédente a pris le mot (« Calle Mayor, Piso », « …, Apt ») :
  /// son numéro (groupe 1) est resté derrière.
  static final RegExp _numeroApresMot = RegExp(
    '\\.?[ ]*($_numeroDeFin)',
    unicode: true,
  );

  static final RegExp _finitParMotDeFin =
      RegExp('(?<![\\p{L}\\p{M}])$_motsDeFin\$', unicode: true);

  /// Mots d'usage qu'un mot isolé derrière un complément ne fait pas passer
  /// pour une ville (P2-1060) : « 12 rue des Lilas, Porte 3, Urgent. ».
  ///
  /// Liste fermée, écrite d'après la langue. Principe 0 : aucun de ces mots
  /// n'est un patronyme du fichier INSEE des noms du dépôt, quel que soit son
  /// nombre de naissances, ni un prénom d'au moins 20 naissances, ni une
  /// commune. « Gardien » ou « Cave » sont des
  /// patronymes : ils restent masqués. Le test de la règle le vérifie contre
  /// les actifs. Les jours et les mois sont déjà écartés par [_motsHorsVoie].
  static final Set<
      String> _motsDUsage = ('absence absent absente accessible actuel actuelle actuellement ainsi '
          'alors ancienne annuler annulé annulée appeler appelez apporter arrivée '
          'ascenseur attendez attendre attention aussi autorisé autorisée badge '
          'bientôt bloquée bâtiment cassée certificat chercher code colis '
          'collectif complet compléter composer concierge condamné condamnée '
          'confidentiel confidentielle confirmer confirmez consigne contacter '
          'contactez contrat cordialement correct dangereuse demander dernière '
          'descendez difficile digicode directement disponible document donc '
          'dorénavant droite définitif définitive déposer déposez effectué '
          'effectuée enfin ensuite entrer entrez entrée envoyer envoyé envoyée '
          'erroné erronée examen exceptionnellement facture facultatif fermer '
          'fermeture fermée fuite garage gardienne garer gratuit hier horaire '
          'humide important importante impossible impérativement inaccessible '
          'incomplet inconnue incorrect indisponible individuel information '
          'informer insister interdit interdite interphone intervention invalide '
          'joindre laissez livraison livrer local modifier nettoyage neuf neuve '
          'noter notez nuit obligatoire observation occupé occupée ordonnance '
          'organiser ouvert ouverte ouverture ouvrir parking passer passez '
          'patienter patientez permanent permanente planifier planning pleine '
          'possible pousser première prendre privée prochain prochaine propre '
          'provisoire précédent présence présente prévenez prévenir prévoir prévu '
          'prévue public publique rapidement rappeler rappelez refusé refusée '
          'relance relevé remarque remettre remplir rendez repas repasser '
          'reporter reporté reportée respecter rester retirer revenez revenir '
          'reçu reçue récent récente récupérer réparation répondre réponse '
          'réservé réservée réunion seule seulement signalement signaler signalez '
          'signalé signalée sinon sombre sonner sonnez sortie sortir stationner '
          'suivi suivre temporaire terminée tirer toujours tournée traitement '
          'transmettre téléphoner uniquement urgence urgent urgente vacante '
          'validée venir visite vérifier vérifiez écrire également étage étroite '
          'éviter')
      .split(' ')
      .toSet();

  static final RegExp _finDeSegment =
      RegExp(r'[ \t\u00A0\u202F]*(?:[.,;:!?)\r\n]|$)');

  /// Vrai si [morceau], lu derrière un complément comme une ville seule et
  /// finissant à [fin], n'est fait que de mots d'usage. La ponctuation est
  /// exigée derrière, et rien qui poursuive l'adresse : la suite (code postal,
  /// ville) perdrait son appui. Un pays derrière lui se lit depuis la ville :
  /// on la garde alors.
  static bool _motsSeuls(String text, String morceau, int fin) {
    final mots = morceau.replaceFirst(RegExp('^,[ ]*'), '').split(RegExp(' +'));
    return mots.every((m) => _motsDUsage.contains(m.toLowerCase())) &&
        _finDeSegment.matchAsPrefix(text, fin) != null &&
        _paysDerriere.matchAsPrefix(text, fin) == null &&
        // Un morceau d'adresse derrière se lit depuis le mot : on le garde.
        _suiteEtrangere.matchAsPrefix(text, fin) == null;
  }

  /// Derrière un complément : code postal et ville, ou ville seule derrière
  /// une virgule et que rien en minuscules ne poursuit.
  static final RegExp _villeDeFin = RegExp(
    '(?:$_codePostalEtVille$_finDeMot'
    '|,[ ]*$_motEtranger(?:[ ]+$_motEtranger){0,2}$_finDeMot(?![ ]+\\p{Ll}))',
    unicode: true,
  );

  /// Numéro collé qui finit la voie (« 14, Ronda Verdi 7 ») : derrière lui,
  /// seulement de la ponctuation ou la fin de la ligne.
  static final RegExp _numeroDeVoieApres = RegExp(
    '[ ]($_numeroDeFin)(?=[ \\t]*(?:[,;)\\r\\n]|\\.(?!\\d)|\$))',
    unicode: true,
  );

  static final RegExp _lettreFinale = RegExp(r'\p{L}$', unicode: true);
  static final RegExp _cinqChiffres = RegExp(r'\d{5}');

  /// Ce qui finit une adresse déjà lue (P2-1051) : numéro de voie, compléments,
  /// code postal, ville. Rend les empans à ajouter, chacun avant [limite] (le
  /// début de l'entité suivante) et sans toucher une entité voisine.
  static List<(int, int)> _finsApres(
      String text, DetectedEntity e, int limite) {
    final empans = <(int, int)>[];
    var f = e.end;
    bool ajoute(int debut, int fin) {
      if (debut < f || fin > limite || _entiteVoisine(text, debut, fin)) {
        return false;
      }
      empans.add((debut, fin));
      f = fin;
      return true;
    }

    var complement = false;
    if (_finitParMotDeFin
        .hasMatch(text.substring(e.end > 12 ? e.end - 12 : 0, e.end))) {
      final m = _numeroApresMot.matchAsPrefix(text, f);
      if (m != null) {
        complement = ajoute(m.end - m.group(1)!.length, m.end);
      }
    } else if (_lettreFinale.hasMatch(e.value) &&
        !_cinqChiffres.hasMatch(e.value)) {
      final m = _numeroDeVoieApres.matchAsPrefix(text, f);
      if (m != null) ajoute(m.end - m.group(1)!.length, m.end);
    }
    for (var i = 0; i < 3; i++) {
      final m = _complementDeFin.matchAsPrefix(text, f);
      if (m == null || !ajoute(m.end - m.group(1)!.length, m.end)) break;
      complement = true;
    }
    if (complement) {
      final m = _villeDeFin.matchAsPrefix(text, f);
      if (m != null && !_motsSeuls(text, m.group(0)!, m.end)) {
        ajoute(f + m.group(0)!.indexOf(RegExp(r'[^, ]')), m.end);
      }
    }
    return empans;
  }

  static final String _complementSuite =
      '(?:,[ ]*|[ ]+)(?:(?:Apt|APT|Appt|Apartment|Suite|Unit|Floor|Flat|'
      'Appartement|App)$_finDeMot\\.?[ ]*(?:n°[ ]*)?\\d{1,5}[A-Za-z]?$_pasUneDate)';

  static final RegExp _complementEtranger =
      RegExp(_complementSuite, unicode: true);

  /// Ce qui prolonge une voie étrangère, sur la même ligne : complément, code
  /// postal (et sa ville), ville derrière une virgule.
  static final RegExp _suiteEtrangere = RegExp(
    '(?:'
    // Complément.
    '$_complementSuite'
    // Code postal et ville.
    '|$_codePostalEtVille'
    // Ville.
    '|,[ ]*$_motEtranger(?:[ ]+$_motEtranger){0,2}'
    ')$_finDeMot',
    unicode: true,
  );

  /// Pays écrit derrière une adresse masquée (« 75001 Paris, France »), jamais
  /// le début d'un nom d'organisme (« France Travail »).
  static final RegExp _paysDerriere = () {
    const pays = [
      'France', 'Belgique', 'Suisse', 'Luxembourg', 'Allemagne', 'Italie', //
      'Espagne', 'Portugal', 'Pays-Bas', 'Royaume-Uni', 'Monaco', 'Canada',
      'Maroc', 'Algérie', 'Tunisie', 'Sénégal', 'Suède', 'Norvège',
      'Danemark', 'Pologne', 'Autriche', 'Irlande', 'États-Unis', 'Germany',
      'Italy', 'Spain', 'Netherlands', 'Belgium', 'Switzerland', 'Sweden',
      'Norway', 'Denmark', 'Poland', 'Austria', 'Ireland', 'United Kingdom',
      'United States', 'USA', 'UK', 'Sverige', 'Deutschland', 'Italia',
      'España', 'Nederland', 'Österreich', 'Schweiz',
    ];
    final formes = {...pays, ...pays.map((p) => p.toUpperCase())}.join('|');
    return RegExp(
      '(?:,[ ]*|[ ]+[-–][ ]+)($formes)$_finDeMot(?![ ]+\\p{Lu})',
      unicode: true,
    );
  }();

  /// Prolonge [fin] par [_suiteEtrangere], quatre fois au plus. Un morceau qui
  /// touche une personne ou un établissement reconnu est laissé à son
  /// détecteur.
  static int _finEtrangere(String text, int fin) {
    var f = fin;
    var complement = false;
    for (var i = 0; i < 4; i++) {
      final m = _suiteEtrangere.matchAsPrefix(text, f);
      if (m == null) break;
      final morceau = m.group(0)!;
      if (complement && _motsSeuls(text, morceau, m.end)) break;
      complement = _complementEtranger.matchAsPrefix(morceau) != null;
      if (!morceau.contains(RegExp(r'\d')) &&
          _entiteVoisine(text, f + morceau.indexOf(RegExp(r'[^, ]')), m.end)) {
        break;
      }
      f = m.end;
    }
    return f;
  }

  /// Ajoute les adresses étrangères et le pays derrière une adresse. N'ajoute
  /// que des caractères masqués : une lecture de [entites] n'est jamais écartée
  /// ni raccourcie (les chevauchements sont réunis).
  static List<DetectedEntity> _avecEtrangeres(
      String text, List<DetectedEntity> entites) {
    final ajouts = <DetectedEntity>[];
    void ajoute(int debut, int fin) => ajouts.add(DetectedEntity(
          type: EntityType.adresse,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.55,
        ));
    for (final l in _libelleAdresse.allMatches(text)) {
      final m = _voieLibellee.matchAsPrefix(text, l.end);
      if (m != null) ajoute(m.start, _finEtrangere(text, m.end));
    }
    var deja = 0;
    for (final m in _voieEtrangere.allMatches(text)) {
      if (m.start < deja) continue;
      deja = _finEtrangere(text, m.end);
      ajoute(m.start, deja);
    }
    var tous = ajouts.isEmpty ? entites : _unies(text, [...entites, ...ajouts]);
    final fins = <DetectedEntity>[];
    for (var i = 0; i < tous.length; i++) {
      final limite = i + 1 < tous.length ? tous[i + 1].start : text.length;
      for (final (debut, fin) in _finsApres(text, tous[i], limite)) {
        fins.add(DetectedEntity(
          type: EntityType.adresse,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.55,
        ));
      }
    }
    if (fins.isNotEmpty) {
      tous = [...tous, ...fins]..sort((a, b) => a.start - b.start);
    }
    final pays = <DetectedEntity>[];
    for (final e in tous) {
      final m = _paysDerriere.matchAsPrefix(text, e.end);
      if (m == null) continue;
      final debut = m.end - m.group(1)!.length;
      pays.add(DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: m.end,
        value: m.group(1)!,
        confidence: 0.55,
      ));
    }
    if (pays.isEmpty) return tous;
    return [...tous, ...pays]..sort((a, b) => a.start - b.start);
  }

  List<DetectedEntity> _lues(String text) {
    final lues = _detecte(text, null);
    if (!text.contains('œ') && !text.contains('Œ')) return lues;
    final relues =
        _detecte(text.replaceAll('œ', 'é').replaceAll('Œ', 'É'), null);
    bool nouvelle(DetectedEntity e) =>
        !lues.any((l) => l.start <= e.start && e.end <= l.end);
    return _unies(text, [
      ...lues,
      ...relues.where((e) => nouvelle(e) && _ajoutSur(text, e)),
    ]);
  }

  /// Mot qui ouvre un complément d'adresse (P2-1004) ; accents facultatifs,
  /// précomposés ou décomposés.
  static final String _motComplement = '(?:(?:${[
    'appartement',
    'appt',
    'apt',
    'escalier',
    'porte'
  ].map(_ci).join('|')})'
      '|[EeÉé]\\u0301?${_ci('tage')}'
      '|${_ci('b')}[aAâÂ]\\u0302?[Tt](?:${_ci('iment')})?)\\.?';

  /// Numéro (« 14 », « 3B ») ou lettre seule, jamais le début d'un mot.
  static const _valeurComplement =
      '(?:(?:[Nn]°|[Nn]uméro)$_h*)?(?:\\d{1,4}[A-Za-z]?|[A-Za-z]\\d{0,3})'
      '(?![\\p{L}\\p{M}\\p{N}])';

  /// « 3e étage », « au 1er étage ».
  static final String _etageOrdinal = '(?:[Aa]u$_h+)?'
      '\\d{1,2}$_h?(?:er|ère|e|ème|è|nd|nde)$_h+'
      '[EeÉé]\\u0301?${_ci('tage')}(?![\\p{L}\\p{M}])';

  static final String _complement =
      '(?:$_etageOrdinal|$_motComplement$_h*$_valeurComplement)';

  /// Séparateur entre deux compléments : ponctuation de liste et blancs, **sur
  /// la même ligne**. Voir [_lignesDeComplements] pour la ligne à part.
  static const _entreComplements = '[ \\t\\u00A0\\u202F,;/–—-]*';

  /// L'intervalle entre deux adresses n'est fait **que** de compléments ; le
  /// groupe 1 les porte, sans les séparateurs de bord.
  static final RegExp _intervalleDeComplements = RegExp(
    '$_entreComplements($_complement(?:$_entreComplements$_complement)*)'
    '$_entreComplements',
    unicode: true,
  );

  /// Le même quand le mot du complément a déjà été pris par la voie
  /// (« … Escalier » puis « b ») : la valeur seule, puis d'autres compléments.
  static final RegExp _intervalleApresMot = RegExp(
    '$_h*($_valeurComplement(?:$_entreComplements$_complement)*)'
    '$_entreComplements',
    unicode: true,
  );

  /// Le complément seul sur sa ligne (P2-1031) : une à trois lignes faites
  /// **uniquement** de compléments, sans ligne vide, entre la fin d'un morceau
  /// d'adresse et le début du suivant. « Bâtiment C : chauffage en panne » dit
  /// autre chose : rien. Le groupe 1 va du premier au dernier complément.
  static final String _ligneDeComplements =
      '$_complement(?:$_entreComplements$_complement)*';

  static const _sautDeLigne =
      '[ \\t\\u00A0\\u202F,;]*\\r?\\n[ \\t\\u00A0\\u202F]*';

  static final RegExp _lignesDeComplements = RegExp(
    '$_sautDeLigne($_ligneDeComplements'
    '(?:$_sautDeLigne$_ligneDeComplements){0,2})'
    // La façade lit « Appartement 48⏎70160 » sur une vue où ces deux lignes
    // de chiffres sont soudées par une espace.
    '(?:$_sautDeLigne|(?<=\\d)[ \\t\\u00A0\\u202F]+)',
    unicode: true,
  );

  static final RegExp _finitParMotComplement =
      RegExp('(?<![\\p{L}\\p{M}])$_motComplement\$', unicode: true);

  /// Au-delà, ce n'est plus un complément d'adresse ; borne aussi le coût.
  static const _intervalleMax = 80;

  /// Ajoute une adresse sur les compléments écrits entre deux morceaux déjà
  /// reconnus (« …, appartement 14, 70000 Vesoul », P2-1004), ou sur leur
  /// propre ligne (P2-1031). Règle qui
  /// n'ajoute que des entités : les deux voisines sont inchangées. Sans
  /// adresse des deux côtés, rien : « Appartement 14 : fuite d'eau » reste
  /// lisible. [entites] est triée par début.
  static List<DetectedEntity> _avecComplements(
      String text, List<DetectedEntity> entites) {
    if (entites.length < 2) return entites;
    final sortie = <DetectedEntity>[entites.first];
    var fin = entites.first.end;
    for (var i = 1; i < entites.length; i++) {
      final suivante = entites[i];
      if (suivante.start > fin && suivante.start - fin <= _intervalleMax) {
        final intervalle = text.substring(fin, suivante.start);
        var m = _intervalleDeComplements.matchAsPrefix(intervalle);
        if ((m == null || m.end != intervalle.length) &&
            _finitParMotComplement
                .hasMatch(text.substring(fin > 16 ? fin - 16 : 0, fin))) {
          m = _intervalleApresMot.matchAsPrefix(intervalle);
        }
        if (m == null || m.end != intervalle.length) {
          m = _lignesDeComplements.matchAsPrefix(intervalle);
        }
        if (m != null && m.end == intervalle.length) {
          final complement = m.group(1)!;
          final debut = fin + intervalle.indexOf(complement);
          sortie.add(DetectedEntity(
            type: EntityType.adresse,
            start: debut,
            end: debut + complement.length,
            value: complement,
            confidence: 0.55,
          ));
        }
      }
      sortie.add(suivante);
      if (suivante.end > fin) fin = suivante.end;
    }
    return sortie;
  }

  static final RegExp _motAvecCapitale =
      RegExp("[A-ZÀ-ÖØ-ÞŒ][A-Za-zÀ-ÖØ-öø-ÿœŒ'’-]*");

  /// Vrai si [e] ajoute une fin de voie sans rien disputer à un nom. Une adresse
  /// allongée qui en chevauche un le ferait écarter par `resolveOverlaps`, ou
  /// empêcherait un dossier d'apprendre le nom pour la pièce suivante
  /// (décision 261). La seconde lecture est donc abandonnée si une entité
  /// voisine touche l'empan, ou si le mot à « œ » est suivi d'un mot à capitale
  /// qui n'est ni à « œ » ni une commune (« avenue Lœiz Malvaux » reste lue
  /// comme avant : la fin de ce nom s'apprenait comme patronyme).
  static bool _ajoutSur(String text, DetectedEntity e) {
    final mots = [
      for (final m
          in _motAvecCapitale.allMatches(text.substring(e.start, e.end)))
        m.group(0)!
    ];
    bool lie(String mot) => mot.contains('œ') || mot.contains('Œ');
    final premier = mots.indexWhere((m) => lie(m) && m.length > 1 && m != 'Œ');
    if (premier >= 0 &&
        mots.skip(premier + 1).any((m) =>
            !lie(m) && m.toUpperCase() != 'CEDEX' && !_estCommuneConnue(m))) {
      return false;
    }
    return !_entiteVoisine(text, e.start, e.end);
  }

  /// Réunit les adresses qui se chevauchent d'une lecture à l'autre ; les
  /// valeurs sont prises dans [text].
  static List<DetectedEntity> _unies(
      String text, List<DetectedEntity> entites) {
    entites.sort((a, b) => a.start - b.start);
    final unies = <DetectedEntity>[];
    for (final e in entites) {
      final seule = unies.isEmpty || e.start >= unies.last.end;
      if (!seule && e.end <= unies.last.end) continue;
      final debut = seule ? e.start : unies.last.start;
      final confiance = !seule && unies.last.confidence > e.confidence
          ? unies.last.confidence
          : e.confidence;
      if (!seule) unies.removeLast();
      unies.add(DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: e.end,
        value: text.substring(debut, e.end),
        confidence: confiance,
      ));
    }
    return unies;
  }

  /// Empans des « code postal + commune » que la garde « commune faite de
  /// confusions d'OCR » (P2-276) a écartés (bornes dans [text], jamais la
  /// valeur). `Ecluse.redact` en tire un avertissement « à vérifier » : une
  /// garde ne rend jamais une donnée silencieuse (principe du 26 novembre,
  /// point 0 ; P2-304).
  List<({int start, int end})> ecartes(String text) {
    final ecartes = <({int start, int end})>[];
    _detecte(text, ecartes);
    return ecartes;
  }

  List<DetectedEntity> _detecte(
      String text, List<({int start, int end})>? ecartes) {
    // Texte sans aucune minuscule : la règle « la commune commence par une
    // majuscule » ne filtre plus rien (« 70000 EUROS HORS TAXES » devenait
    // une adresse : 194 faux positifs sur le témoin, mesure P2-121). On y
    // écarte une commune qui commence par un mot neutre (P2-122).
    final capitales = _sansMinuscule(text);
    final results = <DetectedEntity>[];
    final claimed = _Retenues();

    // « Code postal + commune » que le dernier passage retiendrait, calculés
    // seulement si un type de voie se révèle être un mot de commune (P2-213).
    List<_Range>? valides;
    List<_Range> codesPostauxRetenus() => valides ??= [
          for (final m in _codePostalCommuneOnly.allMatches(text))
            if (_codePostalCommuneRetenu(text, m, capitales))
              _Range(m.start, m.end)
        ];

    // Début de l'adresse reconnue par un motif de voie. Cas ordinaire : le
    // début du motif. Si le « type de voie » est un mot du nom d'une commune
    // qui suit son code postal sur la même ligne (P2-213), deux issues, et
    // dans les deux rien de ce que le motif couvrait ne repasse en clair :
    // - les « code postal + commune » couvrent déjà tout, du vrai code postal
    //   à la fin du motif : ils sont retenus à sa place, un par adresse
    //   (`null` : le motif de voie est écarté) ;
    // - sinon l'adresse est étendue jusqu'au vrai code postal.
    int? debutReel(RegExpMatch match, {required bool numerote}) {
      final debut = _debutDepuisCodePostal(text, match.start, numerote);
      if (debut == null) return match.start;
      final morceaux =
          _couvertPar(text, codesPostauxRetenus(), debut, match.end);
      if (morceaux == null ||
          morceaux.any((m) => claimed.chevauche(m.start, m.end))) {
        return debut;
      }
      for (final m in morceaux) {
        results.add(
          DetectedEntity(
            type: EntityType.adresse,
            start: m.start,
            end: m.end,
            value: text.substring(m.start, m.end),
            confidence: 0.55,
          ),
        );
        claimed.add(m);
      }
      return null;
    }

    late final voiesSansNumero =
        _patternSansNumero.allMatches(text).toList(growable: false);
    for (final match in _pattern.allMatches(text)) {
      if (_looksLikeUnit(match)) continue;
      if (!_communeStartsWithUppercase(match)) continue;
      final exact = _nomExact(text, match, capitales, seul: false);
      final neutre = capitales && _communeNeutre(match);
      if (neutre && exact == null) continue;
      var end = _finRetenue(text, match, exact, neutre);
      final reel = debutReel(match, numerote: true);
      if (reel == null) continue;
      var start = reel;
      // Lettre minuscule : une « voie sans numéro » commencée plus tôt (« R.
      // Croix 12a chemin… », « r. » lu « rue ») couvrait aussi ce qui précède
      // le numéro ; l’adresse le garde, au lieu de le rendre en clair.
      if (_numeroLettreMinuscule.hasMatch(match.group(0)!)) {
        for (final plusTot in voiesSansNumero) {
          if (plusTot.start < start && plusTot.end > start) {
            start = plusTot.start;
            break;
          }
        }
      }
      if (start != match.start) {
        end =
            _finAvantDernierCodePostal(text, start, end, codesPostauxRetenus());
      }
      results.add(
        DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.7,
        ),
      );
      claimed.add(_Range(start, end));
    }

    // Voie sans numéro : après la forme numérotée (qui la contient), pour
    // ne pas produire deux entités sur la même adresse.
    claimed.fige();
    for (final match in _patternSansNumero.allMatches(text)) {
      if (_looksLikeUnit(match)) continue;
      if (!_communeStartsWithUppercase(match)) continue;
      final exact = _nomExact(text, match, capitales, seul: false);
      final neutre = capitales && _communeNeutre(match);
      if (neutre && exact == null) continue;
      var end = _finRetenue(text, match, exact, neutre);
      final start = debutReel(match, numerote: false);
      if (start == null) continue;
      if (start != match.start) {
        end =
            _finAvantDernierCodePostal(text, start, end, codesPostauxRetenus());
      }
      if (claimed.chevauche(start, end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.6,
        ),
      );
      claimed.add(_Range(start, end));
    }

    // Adresse sans code postal (P2-56), en dernier : une adresse complète déjà
    // reconnue la contient.
    claimed.fige();
    final sansCodePostal = [
      for (final m in _patternSansCodePostal.allMatches(text))
        if (_finVoieLettreMinuscule(m.group(0)!) case final fin?)
          (start: m.start, end: m.start + fin, voisines: false),
      for (final m in _patternVoieEtablissement.allMatches(text))
        if (_finVoieLettreMinuscule(m.group(0)!) case final garde?)
          (
            start: m.start,
            // Le groupe 1 termine le motif : il commence à `m.end - longueur`.
            // Lettre minuscule : jamais au-delà de ce que garde la voie.
            end: min(
                m.start + garde,
                m.end -
                    m.group(1)!.length +
                    _finNomVoieEtablissement(m.group(1)!)),
            voisines: true,
          ),
    ];
    for (final (start: debut, end: fin, :voisines) in sansCodePostal) {
      var start = debut, end = fin;
      if (voisines) {
        // Voie de P2-521 : une entité voisine (nom, établissement, identifiant)
        // qui touche l'empan est englobée en entier, jamais coupée. Sans cela,
        // `resolveOverlaps` gardait l'adresse et écartait l'entité entière :
        // « impasse de la clinique Pasteur Marc Belier » laissait « Marc Belier »
        // en clair, que `main` masquait (contrôle de P2-521).
        for (final e in _entitesVoisines(text, start, end)) {
          if (e.start < end && e.end > start) {
            if (e.start < start) start = e.start;
            if (e.end > end) end = e.end;
          }
        }
      }
      if (claimed.chevauche(start, end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.55,
        ),
      );
      claimed.add(_Range(start, end));
    }

    claimed.fige();
    for (final match in _codePostalCommuneOnly.allMatches(text)) {
      if (_looksLikeUnit(match)) continue;
      if (!_communeStartsWithUppercase(match)) continue;
      // Nom exact du référentiel (P2-214) : il lève la règle du mot neutre
      // (« 12345 LES PLACES ») et porte la fin de l'adresse à la fin du nom.
      final exact = _nomExact(text, match, capitales, seul: true);
      final neutre = capitales && _communeNeutre(match);
      if (neutre && exact == null) continue;
      final start = match.start;
      final end = _finRetenue(text, match, exact, neutre);
      if (_estIntroduitParQuantite(text, start)) continue;
      // P2-363 : « 75001 M. JEAN DUPONT », « 75001 Madame Durand » : ce qui suit
      // le code postal est un nom, pas une commune. Le code postal est masqué
      // seul ; le nom l'est par son détecteur.
      if (_nomDerriereCodePostal(text, start)) {
        if (!claimed.chevauche(start, start + 5)) {
          results.add(_codePostalSeul(text, start));
          claimed.add(_Range(start, start + 5));
        }
        continue;
      }
      // Mot de commune fait seulement de chiffres et de confusions d'OCR,
      // avec au moins un chiffre (« 05214 oo1l », « 43751 o8669 ») : un code
      // de pièce, pas une commune (P2-276). Sans chiffre, le mot peut être un
      // vrai nom (« OO », « O DE SELLE » au balayage CEDEX) : la garde ne
      // s'applique pas.
      if (_communeFaiteDeConfusables(text.substring(start, end))) {
        ecartes?.add((start: start, end: end));
        continue;
      }
      // Déjà couvert par une adresse complète (numéro + voie) ci-dessus :
      // ne pas ajouter un doublon pour le seul suffixe "code postal +
      // commune" de cette même adresse.
      if (claimed.chevauche(start, end)) continue;
      results.add(
        DetectedEntity(
          type: EntityType.adresse,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.55,
        ),
      );
      claimed.add(_Range(start, end));
    }

    // P2-363 : code postal seul sur sa ligne (« 75001⏎Paris »).
    claimed.fige();
    for (final m in _codePostalSurSaLigne.allMatches(text)) {
      final cp = m.start + m.group(0)!.indexOf(m.group(1)!);
      final debutSuite = m.end;
      if (claimed.chevauche(cp, cp + 5)) continue;
      // Seconde forme du motif : le code postal ferme une ligne que la vue de
      // détection a recollée à celle d'avant (fin de ligne après un chiffre :
      // « BP 62⏎25290 » devient « BP 62 25290 »). Il n'est alors pas seul sur
      // sa ligne : seuls une grande commune et une commune du département le
      // suivent, jamais la forme (pas de contexte), ni un nom de personne.
      // P2-453 : le `^` multiligne vaut après toute fin de ligne au sens des
      // expressions régulières (`\n`, `\r`, U+2028, U+2029), pas seulement
      // `\n` ; sinon `"\r75001\nParis"` passait ici et `cp - 2` sortait du
      // texte (RangeError).
      final apresChiffre = m.start > 0 &&
          !const [0x0A, 0x0D, 0x2028, 0x2029]
              .contains(text.codeUnitAt(m.start - 1));
      // P2-409 : derrière un mot (et non un chiffre), seule une ligne
      // « commune connue + Cedex » compte.
      final apresMot = apresChiffre && !_estChiffre(text.codeUnitAt(cp - 2));
      final finCommune = _finCommuneLigneSuivante(text, debutSuite,
          contexteAdresse: !apresChiffre && _contexteAdresse(text, m.start),
          formeSeule: !apresChiffre,
          seulementCedex: apresMot,
          departement: _departementDuCodePostal(text.substring(cp, cp + 5)));
      if (finCommune != null) {
        if (claimed.chevauche(cp, finCommune)) continue;
        results.add(DetectedEntity(
          type: EntityType.adresse,
          start: cp,
          end: finCommune,
          value: text.substring(cp, finCommune),
          confidence: 0.55,
        ));
        claimed.add(_Range(cp, finCommune));
      } else if (!apresChiffre && _personneLigneSuivante(text, debutSuite)) {
        results.add(_codePostalSeul(text, cp));
        claimed.add(_Range(cp, cp + 5));
      }
    }

    // P2-674 : code postal seul sur sa ligne, sous une ligne qui finit par un
    // nom ou un établissement, sans commune derrière (« Mme Durand⏎25290 »).
    for (final m in _codePostalSeulEnLigne.allMatches(text)) {
      final cp = m.start + m.group(0)!.indexOf(m.group(1)!);
      if (claimed.chevauche(cp, cp + 5)) continue;
      if (_departementDuCodePostal(text.substring(cp, cp + 5)) == null) {
        continue;
      }
      if (_ligneSuivanteDeCommune(text, m.end)) continue;
      if (!_nomOuEtablissementAvant(text, cp) &&
          !(!_ligneSuivanteDeCommune(text, m.end, casseIgnoree: true) &&
              _nomOuEtablissementAvant(text, cp, annonces: true))) {
        continue;
      }
      results.add(_codePostalSeul(text, cp));
      claimed.add(_Range(cp, cp + 5));
    }

    // P2-823 : même cas, mais la ligne d'avant finit par un chiffre (« BP 42⏎
    // 25290 », « Né le 12/03/1950⏎25290 ») : la vue de détection recolle les
    // deux lignes en une (« BP 42 25290 »). La ligne d'avant est alors le début
    // de la ligne de la vue, jusqu'au code postal.
    for (final m in _codePostalSeulApresChiffre.allMatches(text)) {
      final cp = m.start + m.group(0)!.indexOf(m.group(1)!);
      if (claimed.chevauche(cp, cp + 5)) continue;
      if (_departementDuCodePostal(text.substring(cp, cp + 5)) == null) {
        continue;
      }
      if (_ligneSuivanteDeCommune(text, m.end, casseIgnoree: true)) continue;
      final a = _debutDeLigneBorne(text, cp, 80);
      if (a != 0 && text.codeUnitAt(a - 1) != 0x0A) continue;
      if (!_ligneAnnonceAdresse(text.substring(a, cp).trim())) continue;
      results.add(_codePostalSeul(text, cp));
      claimed.add(_Range(cp, cp + 5));
    }

    _ajouteVoiesAAdjectif(text, results, capitales);

    // P2-1232 : une ligne vide entre le code postal et la commune
    // (« 75579⏎⏎Paris Cedex 03 »). Seule une ligne « commune connue + Cedex »
    // est lue, comme derrière un mot (P2-409) : deux paragraphes dont le second
    // commence par un nom de ville restent séparés.
    claimed.fige();
    for (final m in _codePostalLigneVide.allMatches(text)) {
      final cp = m.start + m.group(0)!.indexOf(m.group(1)!);
      if (claimed.chevauche(cp, cp + 5)) continue;
      final fin = _finCommuneLigneSuivante(text, m.end,
          contexteAdresse: false,
          formeSeule: false,
          seulementCedex: true,
          departement: _departementDuCodePostal(m.group(1)!));
      if (fin == null || claimed.chevauche(cp, fin)) continue;
      // Entité nouvelle : jamais sur des caractères qu'un autre détecteur
      // couvre, sans quoi elle lui prendrait le chevauchement.
      if (_couvert(_couverture(text, cp, fin), cp, fin)) continue;
      results.add(_adresseDe(text, cp, fin));
      claimed.add(_Range(cp, fin));
    }

    // P2-1232 : « 75148 paris cedex 01 » en minuscules dans un texte qui ne
    // l'est pas tout entier. Même exigence : « Cedex » en fin de ligne,
    // derrière une grande commune ou une commune du département.
    claimed.fige();
    for (final m in _codePostalMinusculeCedex.allMatches(text)) {
      final ligne = m.group(2)!.trimRight();
      final cedex = _cedexFinDeLigne.firstMatch(ligne);
      if (cedex == null) continue;
      final debutLigne = m.start + m.group(0)!.indexOf(m.group(2)!);
      final fin = _finSiCommuneCedex(cedex, debutLigne + ligne.length,
          _departementDuCodePostal(m.group(1)!));
      if (fin == null || claimed.chevauche(m.start, fin)) continue;
      if (_couvert(_couverture(text, m.start, fin), m.start, fin)) continue;
      results.add(_adresseDe(text, m.start, fin));
      claimed.add(_Range(m.start, fin));
    }

    // Arrondissement de Paris, Lyon ou Marseille (P2-277) : « 69003 Lyon 3e ».
    for (var i = 0; i < results.length; i++) {
      final e = results[i];
      if (e.type != EntityType.adresse) continue;
      final fin = _finAvecArrondissement(text, e.end);
      if (fin == e.end) continue;
      results[i] = DetectedEntity(
        type: e.type,
        start: e.start,
        end: fin,
        value: text.substring(e.start, fin),
        confidence: e.confidence,
      );
    }

    // P2-324 : cinq chiffres qui terminent un SIRET de clé juste, suivis d'un
    // mot (« 732 829 320 33565 puis »), ne sont pas un code postal : le SIRET
    // reste entier, sans quoi l'« adresse », plus longue, lui faisait perdre le
    // chevauchement et laissait son SIREN en clair. Seule une adresse qui
    // **commence** dans le SIRET est écartée ; une adresse qui le précède ou le
    // suit, et toute autre règle de chevauchement, restent ce qu'elles étaient.
    if (results.isNotEmpty) {
      final sirets = FinessDetector.siretsDeCleJuste(text);
      if (sirets.isNotEmpty) {
        results.removeWhere(
            (e) => sirets.any((s) => e.start >= s.start && e.start < s.end));
      }
    }

    _ajouteCommunesSuiviesDeLeurCodePostal(text, results);
    _ajouteCommunesApresLaVoie(text, results);
    _ajouteVoiesEnMinuscules(text, results);
    _ajouteLieuxDitsAncres(text, results);

    _ajouteCedexEtSonNumero(text, results);

    results.sort((a, b) => a.start - b.start);
    return results;
  }

  /// « Cedex » et son numéro, en **dernière passe** (P2-1232) : « [ADRESSE] 01 »
  /// derrière « Cédex » ou « Cedex 123 », « Cedex » derrière un arrondissement
  /// écrit. Elle ne fait qu'étendre une adresse, et seulement sur des
  /// caractères qu'aucun autre détecteur ni aucune autre adresse ne couvre : ce
  /// qui était masqué ne peut pas repasser en clair.
  static void _ajouteCedexEtSonNumero(
      String text, List<DetectedEntity> results) {
    for (var i = 0; i < results.length; i++) {
      final e = results[i];
      if (e.type != EntityType.adresse) continue;
      final fin = _finProlongeeParCedex(text, e);
      if (fin == e.end) continue;
      if (results.any((r) => r != e && r.start < fin && r.end > e.end)) {
        continue;
      }
      results[i] = _adresseDe(text, e.start, fin, confidence: e.confidence);
    }
  }

  static DetectedEntity _adresseDe(String text, int debut, int fin,
          {double confidence = 0.55}) =>
      DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: confidence,
      );

  /// Fin de l'adresse [e] prolongée par « Cedex » et son numéro, ou [e].end.
  /// Deux cas : l'adresse finit déjà par « Cedex » (le numéro est pris) ; sinon
  /// « Cedex » la suit, avec son numéro facultatif. Jamais un mot derrière.
  static int _finProlongeeParCedex(String text, DetectedEntity e) {
    final fin = e.end;
    if (fin >= text.length) return fin;
    // La plupart des adresses s'arrêtent ici, sans appel aux autres détecteurs.
    final suite = text.codeUnitAt(fin);
    if (!_estBlancHorizontal(suite) && suite != 0x2C && suite != 0x2D) {
      return fin;
    }
    if (_finitParMotCedex.hasMatch(e.value)) {
      final n = _numeroCedex.matchAsPrefix(text, fin);
      if (n == null) return fin;
      return _couvert(_couverture(text, e.start, n.end), fin, n.end)
          ? fin
          : n.end;
    }
    final c = _cedexDerriere.matchAsPrefix(text, fin);
    if (c == null) return fin;
    final finCedex = fin + c.group(1)!.length;
    final couverture = _couverture(text, e.start, c.end);
    if (_couvert(couverture, fin, finCedex)) return fin;
    return _couvert(couverture, finCedex, c.end) ? finCedex : c.end;
  }

  static final RegExp _finitParMotCedex =
      RegExp('(?<![A-Za-zÀ-ÿ0-9])$_cedexAccentue\$');

  /// Numéro de Cedex : un à trois chiffres **isolés**. Ni lettre collée
  /// (« 9e étage »), ni autre groupe de chiffres derrière (téléphone, date,
  /// identifiant par groupes, laissés à leur détecteur) ; à trois chiffres,
  /// aucun mot en minuscules derrière (« Cedex 250 agents »).
  static const _numeroDeCedex = '(?:\\d{1,2}$_finDuNumero'
      '|\\d{3}$_finDuNumero(?!$_h+[a-zà-ÿ]))';

  static const _finDuNumero = '(?![\\dA-Za-zÀ-ÿ])(?![/.\\-]\\d)(?!$_h+\\d)';

  static final RegExp _numeroCedex = RegExp('$_h+$_numeroDeCedex');

  /// « Cedex » (groupe 1, séparateur compris) puis son numéro facultatif.
  static final RegExp _cedexDerriere = RegExp(
    '((?:,?$_h+|$_h*-$_h*)$_cedexAccentue)'
    '(?:$_h+$_numeroDeCedex)?',
  );

  /// Détecteurs dont les entités interdisent d'étendre une adresse (P2-1232).
  static const List<EntityDetector> _detecteursCouverture = [
    NameDetector(),
    NomMinusculesDetector(),
    InitialeLibelleDetector(),
    EtablissementDetector(),
    DateNaissanceDetector(),
    EmailDetector(),
    TelephoneDetector(),
    IdentifiantDetector(),
    NirDetector(),
    RppsDetector(),
    IbanDetector(cleInvalideFr: true, cartes: true),
    InsDetector(),
  ];

  /// Étendues couvertes par un autre type autour de `[debut, fin)`, fenêtre
  /// bornée comme [_entitesVoisines]. Appelée seulement quand une extension est
  /// possible : le texte ordinaire ne paie rien.
  static List<({int start, int end})> _couverture(
      String text, int debut, int fin) {
    final a = _debutDeLigneBorne(text, debut, _fenetreAvant);
    final b = _finDeLigneBornee(text, fin, _fenetreApres);
    final fenetre = text.substring(a, b);
    return [
      for (final d in _detecteursCouverture)
        for (final e in d.detect(fenetre)) (start: e.start + a, end: e.end + a),
    ];
  }

  static bool _couvert(
          List<({int start, int end})> couverture, int debut, int fin) =>
      couverture.any((c) => c.start < fin && c.end > debut);

  /// Lieu-dit, hameau ou bâtiment, avec son nom sur la même ligne (P2-943).
  /// Groupe `nom` : le premier mot à majuscule d'un lieu (absent pour un
  /// bâtiment, désigné par une lettre ou un numéro).
  static final RegExp _lieuDitOuBatiment = RegExp(
    '(?<![\\wÀ-ÿ-])(?:'
    '(?:[Ll]ieu[- ]?[Dd]it|LIEU[- ]?DIT|[Hh]ameau|HAMEAU)'
    '$_h*(?::$_h*)?'
    "(?:(?:[Dd]e|[Dd]u|[Dd]es|[Ll]a|[Ll]e|[Ll]es|[Aa]ux|[Aa]u)$_h+|[DdLl]['’])*"
    "(?<nom>[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿœŒ'’-]*)"
    '(?:$_h+(?:(?:de|du|des|la|le|les|aux)$_h+)?'
    "[A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿœŒ'’-]*){0,3}"
    '|(?:[Bb][âa]t(?:iment|\\.)?|B[ÂA]T(?:IMENT|\\.)?)$_h*[A-Z0-9]{1,2}'
    ')(?![\\wÀ-ÿ])',
  );

  /// Mots qui remplissent une rubrique sans nommer un lieu.
  static const Set<String> _rubriqueVide = {
    'néant', 'aucun', 'aucune', 'non', 'ras', 'inconnu', 'inconnue', 'nc', //
  };

  /// Rubrique restée sans lieu (P2-1020), lue à la place du nom. Des
  /// expressions entières : « Sans Souci » ou « Le Pas » nomment des lieux.
  static final RegExp _rubriqueSansLieu = RegExp(
    r'(?:sans[ \t]+(?:objet|adresse)|idem|voir|[àa][ \t]+(?:pr[ée]ciser|'
    r'compl[ée]ter|renseigner|v[ée]rifier)|ne[ \t]+sai[st][ \t]+pas|'
    r'(?:pas|non)[ \t]+renseign[ée]e?|n[ée]e?)(?![\wÀ-ÿ-])',
    caseSensitive: false,
  );

  /// Étiquette de formulaire, jour ou mois (P2-1020) : un lieu seulement si un
  /// autre mot à majuscule le complète (« Mars Fontaine »). « Code » couvre
  /// « Code postal ».
  /// Sensible à la casse : la garde « pas de majuscule derrière » doit l'être.
  static final RegExp _etiquetteOuDate = RegExp(
    '(?:${[
      'commune', 'code', 'tel', 'tél', 'telephone', 'téléphone', 'nom', //
      'prenom', 'prénom', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi',
      'samedi', 'dimanche', 'janvier', 'fevrier', 'février', 'mars', 'avril',
      'mai', 'juin', 'juillet', 'aout', 'août', 'septembre', 'octobre',
      'novembre', 'decembre', 'décembre',
    ].map(_ci).join('|')})'
    '(?![\\wÀ-ÿ-])(?!$_h+(?:(?:la|le|les|sur|en|de|du|des)$_h+)*[A-ZÀ-ÖØ-ÞŒ])',
  );

  /// Article entre le mot-clé et le nom : « Le Mai » est un nom de lieu.
  static final RegExp _articleDevantNom = RegExp(
    r"(?:(?<![\wÀ-ÿ])(?:de|du|des|la|le|les|aux|au)[ \t\u00A0\u202F]+|[dl]['’])$",
    caseSensitive: false,
  );

  /// Vrai si le mot lu comme nom de lieu (à [debut]) est une rubrique vide, une
  /// étiquette, un jour ou un mois.
  static bool _sansNomDeLieu(String text, int debut) =>
      !_articleDevantNom
          .hasMatch(text.substring(debut > 8 ? debut - 8 : 0, debut)) &&
      (_rubriqueSansLieu.matchAsPrefix(text, debut) != null ||
          _etiquetteOuDate.matchAsPrefix(text, debut) != null);

  /// Ancre devant, sur la même ligne : une étiquette ou un verbe d'adresse.
  static final RegExp _ancreDevant = RegExp(
    r'(?<![\wÀ-ÿ])(?:adresse|domicile|domicili[ée]e?|habite|habitant|'
    r'demeure|demeurant|r[ée]side)(?![\wÀ-ÿ])',
    caseSensitive: false,
  );

  /// Ancre derrière : un code postal suivi d'un nom, ou une voie numérotée.
  /// Un type de [_voiesAAutreSens] n'ancre que devant un nom à majuscule
  /// (P2-1020 : « 1 place restante », « 2 cours de gym »).
  static final RegExp _ancreDerriere = RegExp(
    '(?<![0-9])(?:\\d{5}$_h+[A-ZÀ-ÖØ-ÞŒ]|'
    '\\d{1,4}$_h*(?:,$_h*)?(?:'
    '(?:${_voiesSansCodePostal.where((v) => !_voiesAAutreSens.contains(v)).map(_ci).join('|')})'
    '\\.?$_h|'
    '(?:${_voiesAAutreSens.map(_ci).join('|')})$_h+'
    "(?:(?:(?:(?:de|du|des|la|le|les)$_h+|[dDlL]['’]))*[A-ZÀ-ÖØ-ÞŒ]|"
    // Nom en minuscules derrière un article défini (« 4 place de l’église »,
    // « 8 cours de la gare ») ; « 2 cours de gym » n'en a pas.
    "(?:de$_h+(?:la$_h|l['’])|du$_h|des$_h|aux?$_h|à$_h))))",
  );

  static final RegExp _residence =
      RegExp(r'(?<![\wÀ-ÿ])r[ée]sidence(?![\wÀ-ÿ])', caseSensitive: false);

  /// Rien devant sur la ligne, ou une puce.
  static final RegExp _debutDeLigneVide = RegExp('^$_h*(?:[-–•*]$_h*)?\$');

  /// Commune annoncée juste derrière le nom (« , Vesoul », « à Lure »).
  static final RegExp _communeDerriere = RegExp(
    '$_h*(?:,|à(?![\\wÀ-ÿ]))$_h*'
    '([A-ZÀ-ÖØ-ÞŒ][\\wÀ-ÿœŒ\'’-]*)'
    // La commune termine la ligne ou la phrase : « , Jardin du jour » n'est
    // pas une adresse, bien que Jardin soit une commune.
    '(?=$_h*(?:[.;,)\\r\\n]|\$))',
  );

  /// Règle additive de P2-943 : « Lieu-dit Les Vauges », « hameau de la Roche
  /// Brune », « bât. C » restaient lisibles. Le mot-clé seul ne suffit pas
  /// (« HAMEAU FERMÉ POUR TRAVAUX », « réunion bâtiment C ») : une **ancre**
  /// d'adresse est exigée sur la même ligne ou au début de la suivante. Rien
  /// n'est retiré ; un empan qui touche une adresse déjà lue est laissé.
  /// Fenêtres bornées : coût linéaire.
  void _ajouteLieuxDitsAncres(String text, List<DetectedEntity> results) {
    final adresses = [...results]..sort((a, b) => a.start - b.start);
    final finMax = <int>[];
    for (final e in adresses) {
      finMax.add(finMax.isEmpty || e.end > finMax.last ? e.end : finMax.last);
    }
    bool pris(int debut, int fin) {
      var bas = 0, haut = adresses.length;
      while (bas < haut) {
        final milieu = (bas + haut) >> 1;
        if (adresses[milieu].start < fin) {
          bas = milieu + 1;
        } else {
          haut = milieu;
        }
      }
      return bas > 0 && finMax[bas - 1] > debut;
    }

    for (final m in _lieuDitOuBatiment.allMatches(text)) {
      final nom = m.namedGroup('nom');
      if (nom != null) {
        // Seul le groupe `nom` peut suivre le mot-clé à cet endroit.
        final debutNom = m.start + m.group(0)!.indexOf(nom);
        if (_rubriqueVide.contains(nom.toLowerCase()) ||
            _sansNomDeLieu(text, debutNom)) {
          continue;
        }
      }
      if (pris(m.start, m.end) ||
          !_ancre(text, m.start, m.end, lieu: nom != null)) {
        continue;
      }
      results.add(
        DetectedEntity(
          type: EntityType.adresse,
          start: m.start,
          end: m.end,
          value: text.substring(m.start, m.end),
          confidence: 0.55,
        ),
      );
    }
  }

  /// Vrai si `[debut, fin)` porte une des ancres de [_ajouteLieuxDitsAncres].
  /// La commune seule n'ancre qu'un [lieu] qui ouvre sa ligne (« Hameau X,
  /// Vesoul ») : au milieu d'une phrase, ou derrière un bâtiment, « , Jardin. »
  /// ou « , Marché. » sont des mots ordinaires autant que des communes.
  static bool _ancre(String text, int debut, int fin, {required bool lieu}) {
    const portee = 80;
    final avant = text.substring(debut > portee ? debut - portee : 0, debut);
    final ligne = avant.substring(avant.lastIndexOf('\n') + 1);
    // Un bâtiment n'est pris que dans une résidence : seul sur sa ligne entre
    // la voie et le code postal, il reste hors périmètre (`LIMITES.md`).
    if (!lieu && !_residence.hasMatch(ligne)) return false;
    if (_ancreDevant.hasMatch(ligne)) return true;
    final commune = lieu && _debutDeLigneVide.hasMatch(ligne)
        ? _communeDerriere.matchAsPrefix(text, fin)
        : null;
    if (commune != null && _estCommuneConnue(commune.group(1)!)) {
      return true;
    }
    final apres = text.substring(
        fin, fin + portee < text.length ? fin + portee : text.length);
    final lignes = apres.split('\n');
    if (_ancreDerriere.hasMatch(lignes.first)) return true;
    return lignes.length > 1 &&
        _ancreDerriere.matchAsPrefix(lignes[1].trimLeft()) != null;
  }

  /// Code postal à cinq chiffres, nu ou entre parenthèses (« 39100 »,
  /// « (39100) », « ( 39100 ) ») ; groupe 1 : la parenthèse ouvrante et ses
  /// blancs, groupe 2 : les chiffres, groupe 3 : la parenthèse fermante.
  static final RegExp _codePostalApresCommune =
      RegExp('(\\($_h*)?(?<!\\d)(\\d{5})(?!\\d)($_h*\\))?');

  /// Après un code postal nu : ni lettre collée, ni nombre qui suit (« Dole
  /// 39100 39200 » est un tableau de chiffres, pas une adresse).
  static final RegExp _suiteInterditeApresCodePostal =
      RegExp('(?:[\\p{L}\\p{N}]|$_h+\\d)', unicode: true);

  /// Mots de liaison en minuscules devant lesquels la règle ne s'applique pas :
  /// ils lient la commune à ce qui précède (« Ime de Dole », « Foyer les
  /// Tilleuls »), et ce qui précède peut être lu par un autre détecteur. « à »
  /// n'en est pas : « né à Dole (39100) » est le cas visé.
  static const Set<String> _liaisonsAvantCommune = {
    'de', 'd', 'du', 'des', 'la', 'le', 'les', 'l', 'sur', 'sous', 'en', //
    'lès', 'lez', 'et', 'au', 'aux',
  };

  /// Étiquettes de formulaire et de tableau qui sont aussi des communes d'un
  /// département (« La Chambre » en Savoie, « Colonne » dans le Jura, « Ville »
  /// dans le Bas-Rhin, « La Salle » dans les Vosges) : suivies d'un nombre à
  /// cinq chiffres, elles sont une étiquette et sa donnée, que la règle P2-458
  /// ne masque pas ensemble (décision 88), sauf après « à » (voir
  /// [_motsDUsageHomonymes]). Liste fermée, en clés de
  /// [_cleCommune] (capitales sans accent, article initial retiré) : celle de
  /// P2-467, plus « Ligne » et « Colonne » (mesure de P2-458), plus « Salle »,
  /// « Ville », « Côte » (sonde sur #823) et les étiquettes de lieu, de
  /// tableau et de pagination courantes. Une clé qui n'est la commune d'aucun
  /// département est sans effet.
  static const Set<String> _etiquettesDeFormulaire = {
    'ADRESSE', 'TEL', 'TELEPHONE', 'COURRIEL', 'MAIL', 'DATE', 'NE', 'NEE', //
    'NIR', 'RPPS', 'FINESS', 'ADELI', 'IPP', 'SERVICE', 'LIT', 'CHAMBRE',
    'LIGNE', 'COLONNE', 'SALLE', 'SALLES', 'VILLE', 'COTE', 'BUREAU', 'PORTE',
    'POSTE', 'CASE', 'ZONE', 'SITE', 'LOCAL', 'NIVEAU', 'QUAI', 'BOX', //
    'ETAGE', 'PAVILLON', 'UNITE', 'SECTEUR', 'CODE', 'TOTAL', 'LOT', 'PAGE',
    'COMMUNE', 'DOMICILE', 'LIEU', 'PLACE', 'RANG', 'TABLE', 'TITRE', 'PLAN',
    'BORNE', 'PASSAGE', 'RUE',
  };

  /// Mots d'usage capitalisés en début de phrase qui sont aussi une commune
  /// d'un département (« Fontaine », « Charge », « Mont », « Blanc »,
  /// « Échelle », sonde sur #823) : « Charge 37530 kg. » est une mesure, pas
  /// un lieu. Liste fermée, en clés de [_cleCommune] : l'intersection d'une
  /// liste de mots courants (noms, adjectifs, mois) avec les clés à un mot du
  /// référentiel, dont on a retiré les villes que le mot désigne d'abord
  /// (Mâcon, Sens, Orange, Villeneuve, Neuville).
  ///
  /// Pour les deux listes, le mot reste masqué après « à » (« né à Mont
  /// (64300) », « né à La Salle (88470) ») : la préposition de lieu en fait
  /// une commune, et la tête de P2-458 masquait déjà ces cas (aucun gain
  /// retiré).
  static const Set<String> _motsDUsageHomonymes = {
    'ANSE', 'AVION', 'AVRIL', 'BARON', 'BLANC', 'BOIS', 'BONNE', 'BOURG', //
    'BRAS', 'BUISSON', 'BUS', 'CAUSE', 'CENDRE', 'CHAMPS', 'CHAPELLE',
    'CHARGE', 'CHARRON', 'CHATEAU', 'CHEMIN', 'CHENE', 'CHEVILLE', 'COMTE',
    'CROIX', 'ECHELLE', 'EPINE', 'ESCALE', 'ETOILE', 'FILLE', 'FONTAINE',
    'FONTAINES', 'FORGE', 'FOSSE', 'FOUR', 'GARDE', 'GIVRE', 'GRAND', //
    'GRANGE', 'GRAS', 'HOPITAL', 'JARDIN', 'LONG', 'MARCHE', 'MARIN', 'MARS',
    'MER', 'MERE', 'MONT', 'MONTAGNE', 'MONTS', 'MOUSSE', 'MURS', 'PARC', //
    'PERE', 'PIERRE', 'PIERRES', 'PIN', 'PLAINE', 'PONT', 'PONTS', 'PORT', //
    'PRINCE', 'PUITS', 'RIVIERE', 'ROCHE', 'ROCHER', 'ROUGE', 'SALON', 'SON',
    'TACHE', 'TOUR', 'VAL', 'VALLEE', 'VALS', 'VERT', 'VIEUX', 'VIGNES', //
    'VILLES', 'VUE',
  };

  /// Nombre de mots au plus d'une commune lue devant son code postal (au-delà,
  /// le référentiel n'en compte presque pas, et le coût reste borné).
  static const int _motsCommuneMax = 6;

  static final RegExp _lettreMajuscule = RegExp(r'^\p{Lu}', unicode: true);
  static final RegExp _caractereDeMot = RegExp(r"[\p{L}'’]", unicode: true);
  static final RegExp _chiffre = RegExp(r'\p{N}', unicode: true);

  /// Règle P2-458 (décision 85, une seule règle) : une commune
  /// **immédiatement suivie de son code postal**, sans voie (« né le … à Dole
  /// (39100) », « Domicile : Vesoul 70000 »), est masquée comme lieu.
  ///
  /// Pourquoi : les règles d'adresse lisent « code postal + commune » (l'ordre
  /// postal), pas l'ordre inverse des actes et des comptes rendus ; « Dole
  /// (39100) » restait en clair sur `main` (constat de l'agent A sur #795).
  ///
  /// Sélectivité : la commune doit être, au mot près, une commune du
  /// **département du code postal** (table de P2-386, même normalisation que
  /// [_estCommuneDuDepartement]) ; la plus longue suite de mots qui l'est est
  /// retenue. « Dole (70000) », « Montant (39100) » ou un tableau « 39100
  /// 39200 » restent lisibles. La commune commence par une majuscule.
  ///
  /// **Additive par construction** (leçon de #793, décision 88). Le lieu n'est
  /// ajouté que s'il ne chevauche aucune entité que ce détecteur retenait déjà
  /// (la lecture de `main` reste alors entière), et seulement en tête de
  /// ligne, après une ponctuation ou après un mot en minuscules qui n'est pas
  /// un mot de liaison : devant un mot à majuscule (« CH Dole », « Claire
  /// Martin Dole ») ou une liaison (« Ime de Dole »), un autre détecteur peut
  /// lire une entité plus courte qui inclut la commune, et l'ajout, plus long,
  /// la ferait perdre au résolveur. Aucun empan n'est fusionné avec un
  /// voisin. Limite : un texte entièrement en capitales n'est pris qu'après une
  /// ponctuation (« NE A DOLE (39100) » reste lisible, comme sur `main`).
  ///
  /// Coût : un passage sur les codes postaux, chacun relu sur au plus
  /// [_motsCommuneMax] mots à sa gauche, sur sa ligne.
  void _ajouteCommunesSuiviesDeLeurCodePostal(
      String text, List<DetectedEntity> results) {
    final deja = _Retenues();
    for (final e in results) {
      deja.add(_Range(e.start, e.end));
    }
    deja.fige();
    final ajouts = <DetectedEntity>[];
    for (final m in _codePostalApresCommune.allMatches(text)) {
      final ouvrante = m.group(1) != null;
      final fermante = m.group(3) != null;
      if (ouvrante != fermante) continue;
      final cp = m.group(2)!;
      final departement = _departementDuCodePostal(cp);
      if (departement == null) continue;
      final fin = m.end;
      if (!ouvrante &&
          _suiteInterditeApresCodePostal.matchAsPrefix(text, fin) != null) {
        continue;
      }
      // Blancs entre la commune et le code (au moins un sans parenthèse).
      var finCommune = m.start;
      while (finCommune > 0 &&
          _estBlancHorizontal(text.codeUnitAt(finCommune - 1))) {
        finCommune--;
      }
      if (!ouvrante && finCommune == m.start) continue;
      // Débuts des mots de la commune, de droite à gauche, sur la ligne.
      final debuts = <int>[];
      var i = finCommune;
      while (debuts.length < _motsCommuneMax) {
        var j = i;
        while (j > 0 && _caractereDeMot.hasMatch(text[j - 1])) {
          j--;
        }
        if (j == i) break;
        debuts.add(j);
        if (j == 0) break;
        final sep = text.codeUnitAt(j - 1);
        // Séparateurs internes d'un nom de commune : espace, trait d'union.
        if (sep != 0x20 && sep != 0x2D && sep != 0xA0) break;
        if (j - 1 == 0) break;
        if (!_caractereDeMot.hasMatch(text[j - 2])) break;
        i = j - 1;
      }
      int? debut;
      for (final d in debuts.reversed) {
        if (!_lettreMajuscule.hasMatch(text[d])) continue;
        if (_estCommuneDuDepartement(
            text.substring(d, finCommune), departement)) {
          debut = d;
          break;
        }
      }
      if (debut == null) continue;
      // Critère de forme (sonde sur #823, 2e passage) : des milliers de
      // communes portent un nom commun (« Bastide », « Tonnerre », « Pas »),
      // aucune liste ne les couvre. La règle ne s'applique donc que dans une
      // forme qui désigne un lieu : indice de lieu devant la commune, position
      // d'adresse (après une voie), ou code entre parenthèses hors des deux
      // listes fermées d'homonymes (« Chambre (73000) » reste lisible).
      final originaire = _apresOriginaireDe(text, debut);
      final indice = originaire ||
          _apresPrepositionA(text, debut) ||
          _apresVerbeDeResidence(text, debut) ||
          _apresEtiquetteDeLieu(text, debut);
      if (!indice && !_apresUneVoie(text, debut, results)) {
        if (!ouvrante) continue;
        final cle = _cleCommune(text.substring(debut, finCommune));
        if (_etiquettesDeFormulaire.contains(cle) ||
            _motsDUsageHomonymes.contains(cle)) {
          continue;
        }
      }
      // « de » est un mot de liaison ; après « originaire », il ne lie la
      // commune à aucune entité voisine.
      if (!originaire && !_precedeAutorise(text, debut)) continue;
      if (deja.chevauche(debut, fin)) continue;
      ajouts.add(DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.55,
      ));
    }
    results.addAll(ajouts);
  }

  /// Le mot qui précède [debut] (blancs horizontaux sautés) est la
  /// préposition « à » : « né à Mont (64300) » désigne la commune.
  static bool _apresPrepositionA(String text, int debut) {
    var k = debut;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k == debut || k == 0) return false;
    final c = text[k - 1];
    if (c != 'à' && c != 'À') return false;
    return k == 1 || !_caractereDeMot.hasMatch(text[k - 2]);
  }

  /// Mot qui précède [debut] sur la ligne (blancs horizontaux sautés), avec sa
  /// position de début ; `null` si ce n'est pas un mot.
  static (String, int)? _motPrecedent(String text, int debut) {
    var k = debut;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k == debut || k == 0) return null;
    var j = k;
    while (j > 0 && _caractereDeMot.hasMatch(text[j - 1])) {
      j--;
    }
    if (j == k) return null;
    return (text.substring(j, k).toLowerCase(), j);
  }

  /// « originaire de Palais (56100) » : « de » précédé de « originaire(s) ».
  static bool _apresOriginaireDe(String text, int debut) {
    final de = _motPrecedent(text, debut);
    if (de == null || de.$1 != 'de') return false;
    final avant = _motPrecedent(text, de.$2);
    return avant != null &&
        (avant.$1 == 'originaire' || avant.$1 == 'originaires');
  }

  /// Verbes de résidence suivis directement de la commune (« il habite
  /// Tonnerre 89100 ») ; avec « à », c'est [_apresPrepositionA].
  static const Set<String> _verbesDeResidence = {
    'habite', 'habitent', 'réside', 'résident', 'demeure', 'demeurent', //
  };

  static bool _apresVerbeDeResidence(String text, int debut) {
    final mot = _motPrecedent(text, debut);
    return mot != null && _verbesDeResidence.contains(mot.$1);
  }

  /// Étiquettes de lieu suivies de « : » (« Domicile : Vesoul 70000 »,
  /// « Lieu de naissance : Dole 39100 »), en clés de [_cleCommune] ; une
  /// étiquette quelconque (« Relevé : Bastide 66100 ») n'en est pas.
  static const Set<String> _etiquettesDeLieu = {
    'DOMICILE', 'ADRESSE', 'VILLE', 'COMMUNE', 'RESIDENCE', 'LIEU', //
    'NAISSANCE', 'LIEU DE NAISSANCE', 'LIEU DE RESIDENCE', 'DOMICILIATION',
    'VILLE DE NAISSANCE', 'COMMUNE DE NAISSANCE', 'COMMUNE DE RESIDENCE',
  };

  static bool _apresEtiquetteDeLieu(String text, int debut) {
    var k = debut;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k == 0 || text[k - 1] != ':') return false;
    k--;
    // L'étiquette : de la dernière ponctuation ou du début de ligne jusqu'au
    // « : », au plus 40 caractères (coût borné).
    var j = k;
    while (j > 0 && k - j < 40) {
      final c = text[j - 1];
      if (c == '\n' || c == '\r' || c == '.' || c == ';' || c == ',') break;
      if (c == '|' || c == ':' || c == '(' || c == ')') break;
      j--;
    }
    if (k - j >= 40) return false;
    return _etiquettesDeLieu.contains(_cleCommune(text.substring(j, k)));
  }

  /// Position d'adresse : la commune suit une entité d'adresse déjà retenue
  /// (une voie), séparée d'elle par des blancs, au plus une virgule et au
  /// plus un saut de ligne (« 12 rue des Lilas, Puy 25100 », « 12 rue des
  /// Lilas⏎Puy 25100 »).
  static bool _apresUneVoie(
      String text, int debut, List<DetectedEntity> retenues) {
    var k = debut;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k > 0 && text[k - 1] == ',') k--;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k > 0 && text[k - 1] == '\n') k--;
    if (k > 0 && text[k - 1] == '\r') k--;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k == debut || k == 0) return false;
    for (final e in retenues) {
      if (e.type == EntityType.adresse && e.end <= debut && e.end >= k) {
        return true;
      }
    }
    return false;
  }

  /// Ce qui précède la commune en [debut] autorise la règle P2-458 : début de
  /// texte ou de ligne, ponctuation, ou mot en minuscules hors
  /// [_liaisonsAvantCommune] (voir la règle).
  static bool _precedeAutorise(String text, int debut) {
    var k = debut;
    while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
      k--;
    }
    if (k == 0) return true;
    final c = text[k - 1];
    if (c == '\n' || c == '\r') return true;
    if (!_caractereDeMot.hasMatch(c)) {
      // Ponctuation ou chiffre : un chiffre peut terminer une entité voisine
      // (« 12 rue … 3 Dole 39100 ») ; seule la ponctuation autorise.
      return !_chiffre.hasMatch(c);
    }
    if (k == debut) return false; // mot collé (impossible, garde)
    var j = k;
    while (j > 0 && _caractereDeMot.hasMatch(text[j - 1])) {
      j--;
    }
    final mot = text.substring(j, k).replaceAll('’', "'");
    final motSansApostrophe =
        mot.endsWith("'") ? mot.substring(0, mot.length - 1) : mot;
    if (_lettreMajuscule.hasMatch(mot)) return false;
    return !_liaisonsAvantCommune.contains(motSansApostrophe);
  }

  /// Titre professionnel qui reste en clair (décision du 30 novembre) : il peut
  /// séparer le code postal du nom.
  static final RegExp _titrePro = RegExp(
      '(?:Dr|Pr|Me|Prof\\.?|Docteur|Professeur|Maître)(?=[ \\u00A0\\u202F.])'
      '\\.?$_h+',
      caseSensitive: false);

  static final RegExp _commenceParTitre =
      RegExp('^(?:$_titres)$_finDeTitre', caseSensitive: false);

  /// Code postal seul sur sa ligne (blancs autour), suivi d'une fin de ligne et
  /// de la ligne suivante : [m.end] est le début du texte de cette ligne. Ou
  /// (P2-386) code postal qui ferme une ligne après un chiffre et une espace :
  /// c'est ce que devient « BP 62⏎25290 » dans la vue de détection.
  ///
  /// P2-409 : le code postal peut aussi fermer une ligne après un mot
  /// (« Albane Marchetti 75830⏎Paris Cedex 09 ») ; [_finCommuneLigneSuivante]
  /// n'y lit alors qu'une ligne « commune connue + Cedex » (`apresMot`).
  /// Code postal, une ligne vide, puis la ligne suivante (P2-1232).
  static final RegExp _codePostalLigneVide = RegExp(
    '(?:^$_h*|(?<=[^\\s][ \\u00A0\\u202F]))(?<!\\d)(\\d{5})(?!\\d)'
    '$_h*\\r?\\n$_h*\\r?\\n$_h*',
    multiLine: true,
  );

  /// Code postal suivi, sur la même ligne, d'un texte en minuscules (P2-1232) ;
  /// la ligne, 120 caractères au plus, va jusqu'à sa fin.
  static final RegExp _codePostalMinusculeCedex = RegExp(
    '(?<![\\dA-Za-zÀ-ÿ])(\\d{5})$_h+(\\p{Ll}[^\\n\\r]{0,120})(?=\\r?\$)',
    multiLine: true,
    unicode: true,
  );

  static final RegExp _codePostalSurSaLigne = RegExp(
    '(?:^$_h*|(?<=[^\\s][ \\u00A0\\u202F]))(?<!\\d)(\\d{5})(?!\\d)'
    '$_h*\\r?\\n$_h*',
    multiLine: true,
  );

  /// P2-674 : code postal seul sur sa ligne (blancs autour), que la ligne soit
  /// suivie d'une autre ou que le texte s'arrête là.
  static final RegExp _codePostalSeulEnLigne = RegExp(
    '(?:^$_h*)(?<!\\d)(\\d{5})(?!\\d)$_h*(?:\\r?\\n|\$)',
    multiLine: true,
  );

  /// P2-823 : code postal qui ferme une ligne après un chiffre et une espace
  /// (la vue de détection a recollé « BP 42⏎25290 » en « BP 42 25290 »).
  static final RegExp _codePostalSeulApresChiffre = RegExp(
    '(?<=\\d[ \\u00A0\\u202F])(?<!\\d)(\\d{5})(?!\\d)$_h*(?:\\r?\\n|\$)',
    multiLine: true,
  );

  /// P2-674 : la ligne qui commence en [debut] (la première non vide) est-elle
  /// courte, à majuscule initiale, sans « : » ni ponctuation finale de phrase ?
  /// (« Montfaucon », « Lure France », « Bon »). C'est la forme d'une commune :
  /// la règle de « code postal + commune sur deux lignes » (P2-363) en décide
  /// seule, y compris pour la laisser intacte (commune d'un autre département,
  /// test « hors département »). La règle de P2-674 ne vaut que sans ligne
  /// derrière ou derrière une ligne d'une autre forme (phrase, téléphone,
  /// courriel).
  ///
  /// P2-823 : avec [casseIgnoree], la majuscule initiale n'est pas exigée. Une
  /// passe de détection lit le texte en minuscules (« bp 10⏎84351⏎fin ») ; la
  /// règle des lignes d'avant ajoutées par P2-823 ne doit pas y masquer ce
  /// que la lecture d'origine laisse (« Fin » : un mot courant, pas une adresse).
  static bool _ligneSuivanteDeCommune(String text, int debut,
      {bool casseIgnoree = false}) {
    var p = debut;
    while (p < text.length) {
      final fin = _finDeLigneBornee(text, p, 120);
      final ligne = text.substring(p, fin).trim();
      if (ligne.isNotEmpty) {
        if (!casseIgnoree && !RegExp(r'^[A-ZÀ-ÝŒ]').hasMatch(ligne)) {
          return false;
        }
        if (ligne.contains(':') || RegExp(r'[.!?]$').hasMatch(ligne)) {
          return false;
        }
        return ligne.split(RegExp(r'\s+')).length <= 4;
      }
      p = fin + 1;
    }
    return false;
  }

  /// P2-674 : la dernière ligne non vide avant [cp] finit-elle par un nom ou un
  /// établissement retenu (fenêtre bornée, comme [_entitesVoisines]) ? Une
  /// seule ligne vide peut les séparer. Ni une étiquette (« Score : »), ni un
  /// mot ordinaire, ni un chiffre : seul un nom ou un établissement nommé rend
  /// le nombre qui suit probablement postal, d'où un coût mesuré sur le témoin
  /// de nombres à cinq chiffres du corpus `cp_sous_ligne`.
  ///
  /// P2-823 : avec [annonces], seule la liste fermée de [_ligneAnnonceAdresse]
  /// est consultée (BP, complément, date, libellé, établissement en tête) ; sans
  /// lui, seuls le nom et l'établissement détectés comptent, comme avant.
  static bool _nomOuEtablissementAvant(String text, int cp,
      {bool annonces = false}) {
    var fin = cp;
    // Retour au début de la ligne du code postal, puis saut des blancs et d'au
    // plus une ligne vide.
    while (fin > 0 && text.codeUnitAt(fin - 1) != 0x0A) {
      fin--;
    }
    if (fin == 0) return false;
    fin--; // le saut de ligne
    for (var vides = 0; vides < 2; vides++) {
      if (fin > 0 && text.codeUnitAt(fin - 1) == 0x0D) fin--;
      var k = fin;
      while (k > 0 && _estBlancHorizontal(text.codeUnitAt(k - 1))) {
        k--;
      }
      if (k == 0 || text.codeUnitAt(k - 1) != 0x0A) {
        fin = k;
        break;
      }
      // Ligne vide : une seule est permise.
      if (vides == 1) return false;
      fin = k - 1;
    }
    if (fin <= 0) return false;
    final a = _debutDeLigneBorne(text, fin, 80);
    final ligne = text.substring(a, fin);
    if (ligne.trim().isEmpty) return false;
    bool seFinitLa(Iterable<DetectedEntity> es) =>
        es.any((e) => ligne.substring(e.end).trim().isEmpty);
    if (annonces) {
      // Seule une ligne lue en entier est jugée ici ; coupée par la fenêtre de
      // 80 caractères, elle n'est pas reconnue.
      return (a == 0 || text.codeUnitAt(a - 1) == 0x0A) &&
          _ligneAnnonceAdresse(ligne.trim());
    }
    return seFinitLa(const NameDetector().detect(ligne)) ||
        seFinitLa(const EtablissementDetector().detect(ligne));
  }

  /// P2-823 : la ligne [ligne] (blancs retirés) annonce-t-elle l'adresse qui
  /// suit sur la ligne d'après ? Liste **fermée** de cinq formes, toutes
  /// courtes et sans phrase : boîte postale (« BP 42 »), complément d'adresse
  /// (« Bâtiment B », « Le Bourg », « ZA des Prés »), date de naissance seule
  /// (« Né le 12/03/1950 »), libellé d'adresse seul (« Adresse : ») et ligne
  /// qui ouvre sur un type d'établissement que [EtablissementDetector] ne
  /// retient pas en entier (« Centre hospitalier de Vesoul », capitales).
  ///
  /// Pourquoi une liste fermée : le code postal seul n'identifie personne
  /// (voir la doc de la classe) ; il n'est masqué que lorsque la ligne d'avant
  /// rend probable une adresse. « Numéro de suivi : » ou « Score final : »
  /// n'en font pas partie, d'où le libellé pris **en entier** et non comme
  /// suffixe. Un nombre masqué à tort ne coûte que de la lisibilité.
  static bool _ligneAnnonceAdresse(String ligne) {
    if (ligne.isEmpty || ligne.length > 60) return false;
    if (_ligneBoitePostale.hasMatch(ligne) ||
        _ligneDateNaissance.hasMatch(ligne) ||
        _ligneLibelleAdresse.hasMatch(ligne)) {
      return true;
    }
    if (ligne.contains(':') || RegExp(r'[.!?]$').hasMatch(ligne)) return false;
    return _ligneComplement.hasMatch(ligne) ||
        _ligneOuvreParEtablissement.hasMatch(ligne);
  }

  static final RegExp _ligneBoitePostale = RegExp(
      r'^(?:B\.?P\.?|Bo[iî]te[ \t]+postale)[ \t]*\d{1,5}$',
      caseSensitive: false);

  static final RegExp _ligneDateNaissance = RegExp(
      r'^N[ée]e?[ \t]+le[ \t]+\d{1,2}/\d{1,2}/\d{2,4}$',
      caseSensitive: false);

  static final RegExp _ligneLibelleAdresse = RegExp(
      r'^(?:adresse(?:[ \t]+postale)?|domicile|courrier|coordonn[ée]es|suivi)'
      r'[ \t]*:$',
      caseSensitive: false);

  static final RegExp _ligneComplement = RegExp(
      r'^(?:b[âa]t(?:iment|\.)?|appartement|appt\.?|lieu[- ]?dit|za[ci]?|zi|'
      r'le[ \t]+bourg|hameau)(?![\wÀ-ÿ])',
      caseSensitive: false);

  /// Types d'établissement qui ouvrent une ligne : les mots-clés de
  /// [etablissementKeywords], [etablissementKeywordsMinuscules] et
  /// [etablissementTypesDuSoin]. Un sigle (tout en capitales) n'est reconnu
  /// qu'en capitales (« MAS » oui, « mas » non) ; un mot ordinaire l'est dans
  /// toutes les casses (« RÉSIDENCE LES CHARMILLES »).
  static final RegExp _ligneOuvreParEtablissement = RegExp('^(?:${[
    ...etablissementKeywords,
    ...etablissementKeywordsMinuscules,
    ...etablissementTypesDuSoin,
  ].map((k) => k == k.toUpperCase() ? RegExp.escape(k) : _ci(RegExp.escape(k))).join('|')})'
      '(?![\\wÀ-ÿ])');

  /// Entité de nom de `[debut, fin)` (fenêtre bornée sur la ligne, comme
  /// [_entitesVoisines]) qui commence à [position] ; sa fin, ou `null`.
  static int? _finNomEn(String text, int position) {
    final a = _debutDeLigneBorne(text, position, _fenetreAvant);
    final b = _finDeLigneBornee(text, position, _fenetreApres);
    for (final e in const NameDetector().detect(text.substring(a, b))) {
      if (e.start + a == position) return e.end + a;
    }
    return null;
  }

  /// Fin du nom qui commence en [position], ou après un titre professionnel
  /// placé là (« Dr Léa Petit » : le nom commence à « Léa »).
  static int? _finNomApresTitre(String text, int position) {
    final direct = _finNomEn(text, position);
    if (direct != null) return direct;
    final titre = _titrePro.matchAsPrefix(text, position);
    return titre == null ? null : _finNomEn(text, titre.end);
  }

  /// Le texte derrière un code postal [cp] (adresse candidate `[cp, fin)`) est un
  /// **nom** et non une commune (P2-363) : il commence par une civilité ou un
  /// titre (« M. », « Madame », « Dr ») que le détecteur de noms retient.
  /// Le code postal seul est alors masqué à part ; sans nom retenu, rien ne
  /// change (« 75001 Dr » seul reste une adresse comme avant). Un nom sans
  /// civilité (« 75001 Jean Dupont ») n'est pas jugé ici : un nom retenu y
  /// couvrait aussi des communes (« SARROUX-SAINT JULIEN »), le jeton serait
  /// faux (`LIMITES.md`).
  static bool _nomDerriereCodePostal(String text, int cp) {
    var p = cp + 5;
    while (p < text.length && _estBlancHorizontal(text.codeUnitAt(p))) {
      p++;
    }
    if (p == cp + 5 || p >= text.length) return false;
    final bout = p + 12 > text.length ? text.length : p + 12;
    if (!_commenceParTitre.hasMatch(text.substring(p, bout)) &&
        _titrePro.matchAsPrefix(text, p) == null) {
      return false;
    }
    return _finNomApresTitre(text, p) != null;
  }

  static bool _estBlancHorizontal(int c) =>
      c == 0x20 || c == 0x09 || c == 0xA0 || c == 0x202F;

  static DetectedEntity _codePostalSeul(String text, int debut) =>
      DetectedEntity(
        type: EntityType.adresse,
        start: debut,
        end: debut + 5,
        value: text.substring(debut, debut + 5),
        confidence: 0.5,
      );

  /// Ce qui précède la ligne du code postal seul (début en [ligne]) : le début
  /// du texte, une ligne vide, une ligne qui finit par « : » (« Adresse : ») ou
  /// qui contient un chiffre (« 12 rue des Lilas »). Sans l'un de ces contextes,
  /// une commune qui n'est reconnue que par sa forme n'est pas prise (« Total⏎
  /// 54321⏎Remarques ») ; un nom du référentiel l'est toujours.
  static bool _contexteAdresse(String text, int ligne) {
    if (ligne == 0) return true;
    var fin = ligne - 1;
    if (fin > 0 && text.codeUnitAt(fin - 1) == 0x0D) fin--;
    // Le résultat est vrai si la ligne d'avant, une fois ses blancs retirés, est
    // vide, finit par « : » ou contient un chiffre. Un chiffre, où qu'il soit
    // sur la ligne, suffit : la remontée s'arrête au premier trouvé (P2-373).
    // La ligne entière reste lue sinon (sa longueur compte dans le verdict),
    // mais chaque ligne n'est lue que pour l'appel de la ligne qui la suit :
    // le coût total reste linéaire.
    var debut = fin;
    while (debut > 0) {
      final c = text.codeUnitAt(debut - 1);
      if (c == 0x0A) break;
      if (_estChiffre(c)) return true;
      debut--;
    }
    final avant = text.substring(debut, fin).trim();
    return avant.isEmpty || avant.endsWith(':');
  }

  /// Ligne faite seulement d'une commune : un à trois mots de commune
  /// (majuscule initiale, liaisons en minuscules), rien d'autre.
  static final RegExp _ligneDeCommune = RegExp(
    '^$_motCommune(?:[ \\u00A0\\u202F-]+(?:$_connecteurs)*$_motCommune){0,2}\$',
  );

  /// Ligne qui finit par « Cedex » et son numéro facultatif (P2-396), toutes
  /// casses ; le groupe 1 est ce qui précède (la commune, sans virgule ni blanc
  /// final).
  ///
  /// P2-409 : « Cédex » (accent), « Paris-Cedex » (trait d'union au lieu de
  /// l'espace) et un numéro de un à trois chiffres (« Cedex 123 ») sont lus
  /// comme « Cedex » (mesure P2-405).
  static final RegExp _cedexFinDeLigne = RegExp(
    '^(.+?)(?:,?$_h+|$_h*-$_h*)$_cedexAccentue(?:$_h+\\d{1,3})?\$',
    caseSensitive: false,
  );

  static const _cedexAccentue = '[Cc][EeÉé][Dd][EeÉé][Xx](?![A-Za-zÀ-ÿ])';

  /// Arrondissement écrit derrière une grande commune (« Paris 6e », « Lyon
  /// 3ème », « Marseille 1er ») : retiré avant de chercher la commune.
  static final RegExp _arrondissementEcrit = RegExp(
    '$_h+\\d{1,2}(?:er|e|ème|eme|è)\$',
    caseSensitive: false,
  );

  /// Suffixe d'une ligne de commune (P2-407), en fin de ligne : un pays
  /// (« , France », « - France », « FRANCE ») ou un numéro de département
  /// (« (25) », « 25 », « (2A) » ; groupe 1, à comparer au département du code
  /// postal).
  static final RegExp _suffixeDeCommune = RegExp(
    '(?:$_h*[,-]$_h*|$_h+)france\\s*\$'
    '|$_h*\\(\\s*(\\d{2,3}|2[ab])\\s*\\)\\s*\$'
    '|$_h+(\\d{2,3}|2[ab])\\s*\$',
    caseSensitive: false,
  );

  /// Fin de la commune qui occupe, seule, la ligne qui commence en [debut]
  /// (P2-363, « 75001⏎Paris ») ; `null` sinon. Trois signaux, dans cet ordre :
  /// un nom du référentiel (grandes communes, noms longs), sinon la forme
  /// d'une commune (un à trois mots à majuscule initiale, rien d'autre sur la
  /// ligne) **qui n'est ni un mot neutre, ni un titre, ni un nom de personne
  /// retenu**. Aucun référentiel complet des communes n'est chargé dans le
  /// détecteur : la forme remplace la liste, au prix d'un mot ordinaire isolé
  /// sous un nombre à cinq chiffres seul (`LIMITES.md`).
  static int? _finCommuneLigneSuivante(String text, int debut,
      {required bool contexteAdresse,
      bool formeSeule = true,
      bool seulementCedex = false,
      String? departement}) {
    if (debut >= text.length) return null;
    // P2-409 : une ligne en minuscules n'est lue que si elle finit par
    // « Cedex » (« paris cedex 09 ») ; sans lui, la majuscule reste exigée.
    final minuscule = !_uppercaseFirstLetter.hasMatch(text[debut]);
    var limite = debut;
    final borne = text.length - debut > _fenetreNomExact
        ? debut + _fenetreNomExact
        : text.length;
    while (limite < borne && text.codeUnitAt(limite) != 0x0A) {
      limite++;
    }
    if (limite >= borne && limite < text.length) return null;
    var fin = limite;
    while (fin > debut &&
        (_estBlancHorizontal(text.codeUnitAt(fin - 1)) ||
            text.codeUnitAt(fin - 1) == 0x0D)) {
      fin--;
    }
    final ligne = text.substring(debut, fin);
    if (ligne.isEmpty) return null;
    final cedex = _cedexFinDeLigne.firstMatch(ligne);
    if (minuscule && cedex == null) return null;
    if (seulementCedex) {
      return cedex == null ? null : _finSiCommuneCedex(cedex, fin, departement);
    }
    if (communesGrandes.contains(normName(ligne).replaceAll('-', ' '))) {
      return fin;
    }
    // P2-396 : « Paris Cedex », « Lyon CEDEX 03 » : la ligne n'est plus le nom
    // d'une commune, mais ce qui précède « Cedex » l'est. La ligne entière est prise, « Cedex » et son numéro
    // compris. Seules les communes connues (grandes communes, table du
    // département) comptent, pas la forme : « Quantité⏎73519⏎Total Cedex 3 »
    // reste en clair (témoin). Sens « masquer davantage » : on n'arrive ici que
    // si la ligne entière n'a pas été reconnue plus haut.
    if (cedex != null) {
      final f = _finSiCommuneCedex(cedex, fin, departement);
      if (f != null) return f;
    }
    // P2-386 : la ligne est exactement une commune du département du code
    // postal, quelle que soit la ligne d'avant. Le département est ce qui rend
    // la table assez sélective : « 12345⏎Bon » n'est pas une commune du 12.
    if (departement != null && _estCommuneDuDepartement(ligne, departement)) {
      return fin;
    }
    // P2-407 : la même commune suivie d'un suffixe d'adresse (« Montfaucon
    // (25) », « Montfaucon, France », « Montfaucon 25 »). Ce qui précède le
    // suffixe doit rester exactement une commune du département du code
    // postal, et un numéro de département n'est admis que s'il est celui du
    // code : le suffixe ne rend aucune ligne plus lisible comme commune, il
    // évite seulement qu'une commune connue échappe à la table parce qu'elle
    // n'est plus « exactement » la ligne. Sens « masquer davantage » seulement.
    if (departement != null) {
      final suffixe = _suffixeDeCommune.firstMatch(ligne);
      if (suffixe != null) {
        final numero = suffixe.group(1) ?? suffixe.group(2);
        if ((numero == null || numero.toUpperCase() == departement) &&
            _estCommuneDuDepartement(
                ligne.substring(0, suffixe.start), departement)) {
          return fin;
        }
      }
    }
    if (!formeSeule || !_ligneDeCommune.hasMatch(ligne)) return null;
    if (!contexteAdresse) return null;
    if (_commenceParTitre.hasMatch(ligne)) return null;
    final premier = RegExp(r"^[^ \t\u00A0\u202F'’-]+").stringMatch(ligne)!;
    if (estMotNeutre(premier.toLowerCase())) return null;
    final nom = _finNomEn(text, debut);
    if (nom != null && nom >= fin) return null;
    return fin;
  }

  /// Fin de ligne [fin] si ce qui précède « Cedex » (groupe 1 de
  /// [_cedexFinDeLigne]) est une grande commune ou une commune du
  /// [departement], éventuellement suivie d'un arrondissement écrit ; `null`
  /// sinon.
  static int? _finSiCommuneCedex(
      RegExpMatch cedex, int fin, String? departement) {
    final base = cedex.group(1)!;
    final sansArrondissement = base.replaceFirst(_arrondissementEcrit, '');
    for (final b in {base, sansArrondissement}) {
      if (communesGrandes.contains(normName(b).replaceAll('-', ' ')) ||
          (departement != null && _estCommuneDuDepartement(b, departement))) {
        return fin;
      }
    }
    return null;
  }

  /// Département d'un code postal à cinq chiffres, dans la forme des clés de
  /// [communesParDepartement] ; `null` si le code ne désigne aucun
  /// département de la table (00, 96, 99, 977 et suivants). Corse : 200 et 201
  /// pour la Corse-du-Sud, 202 et au-delà pour la Haute-Corse. Un code postal
  /// ne suit pas toujours la limite communale (quelques communes frontalières) :
  /// la commune d'un autre département reste alors lisible, ce qui est le
  /// comportement d'avant, pas un nouveau défaut.
  static String? _departementDuCodePostal(String cp) {
    final d2 = cp.substring(0, 2);
    if (d2 == '20') return int.parse(cp.substring(0, 3)) <= 201 ? '2A' : '2B';
    if (d2 == '97') {
      final d3 = cp.substring(0, 3);
      return communesParDepartement.containsKey(d3) ? d3 : null;
    }
    return communesParDepartement.containsKey(d2) ? d2 : null;
  }

  /// Clés de chaque département, lues dans [communesParDepartement] à la
  /// première demande : la chaîne d'un département est découpée une fois par
  /// lecture (vidé à la fin de [detect], P2-1217).
  static final Map<String, Set<String>> _communesLues = {};

  /// P2-1217 : vrai si le cache garde encore un département lu. Rend un
  /// booléen, jamais les valeurs.
  static bool get retientDuTextePourTest => _communesLues.isNotEmpty;

  static final RegExp _horsClef = RegExp(r'[^A-Z0-9]+');

  /// Clé d'une ligne lue : la même normalisation que
  /// `tools/build_communes_par_departement.py` (`cle`) : capitales sans
  /// accent, ponctuation en espace, « ST » / « STE » lus « SAINT » /
  /// « SAINTE », article initial retiré quand le nom a un autre mot.
  static String _cleCommune(String ligne) {
    final mots = normName(ligne)
        .replaceAll(_horsClef, ' ')
        .split(' ')
        .where((m) => m.isNotEmpty)
        .map((m) => switch (m) { 'ST' => 'SAINT', 'STE' => 'SAINTE', _ => m })
        .toList();
    if (mots.length > 1 && const {'LE', 'LA', 'LES', 'L'}.contains(mots[0])) {
      mots.removeAt(0);
    }
    return mots.join(' ');
  }

  /// La ligne est exactement une commune du [departement] (comparaison après
  /// [_cleCommune]).
  static bool _estCommuneDuDepartement(String ligne, String departement) {
    final lues = _communesLues[departement] ??= {
      for (final k in (communesParDepartement[departement] ?? '').split('\n'))
        if (k.isNotEmpty) k,
    };
    return lues.contains(_cleCommune(ligne));
  }

  /// La ligne qui commence en [debut] ouvre par une civilité ou un titre que le
  /// détecteur de noms retient (P2-363) : signature d'un bloc d'adresse, qui
  /// autorise à masquer le code postal seul de la ligne d'avant. Un nom nu
  /// (« 54321⏎Jean Dupont ») ne suffit pas : un nombre seul au-dessus d'un
  /// nom est trop souvent un numéro.
  static bool _personneLigneSuivante(String text, int debut) {
    if (debut >= text.length) return false;
    final fin = debut + 12 > text.length ? text.length : debut + 12;
    final titre = _commenceParTitre.hasMatch(text.substring(debut, fin));
    final pro = _titrePro.matchAsPrefix(text, debut) != null;
    if (!titre && !pro) return false;
    return _finNomApresTitre(text, debut) != null;
  }

  /// Nombre d'arrondissements des trois communes qui en ont, par nom en
  /// minuscules.
  static const Map<String, int> _arrondissements = {
    'paris': 20,
    'lyon': 9,
    'marseille': 16,
  };

  /// Commune finale d'une adresse, puis numéro d'arrondissement : « 3e »,
  /// « 1er », « 8ème » (suffixe), ou un nombre seul qui termine la phrase.
  static final RegExp _communeFinale = RegExp(
    r'(?:^|[\s\u00A0\u202F-])(paris|lyon|marseille)$',
    caseSensitive: false,
  );
  static final RegExp _numeroArrondissement = RegExp(
    r'[ \u00A0\u202F]?(\d{1,2})(?:(?:er|ère|e|ème|eme)(?![A-Za-zÀ-ÿ0-9])|'
    r'(?=$|[.,;:!?)\n\r]))',
  );

  /// Fin de l'adresse prolongée du numéro d'arrondissement qui la suit, ou
  /// [fin] si la commune n'en a pas, si le numéro dépasse le nombre
  /// d'arrondissements de la ville, ou si c'est un nombre ordinaire (« Lyon 3
  /// fois par an » : un nombre seul n'est pris que s'il clôt la phrase).
  static int _finAvecArrondissement(String text, int fin) {
    final avant = text.substring(fin > 40 ? fin - 40 : 0, fin);
    final commune = _communeFinale.firstMatch(avant);
    if (commune == null) return fin;
    final m = _numeroArrondissement.matchAsPrefix(text, fin);
    if (m == null) return fin;
    final n = int.parse(m.group(1)!);
    final max = _arrondissements[commune.group(1)!.toLowerCase()]!;
    if (n < 1 || n > max) return fin;
    return fin + m.group(0)!.length;
  }
}

final class _Range {
  const _Range(this.start, this.end);
  final int start;
  final int end;

  bool overlaps(int otherStart, int otherEnd) =>
      otherStart < end && start < otherEnd;
}

/// Intervalles déjà retenus par [AdresseDetector.detect], interrogés sans
/// balayage.
///
/// Pourquoi : « un intervalle retenu chevauche-t-il celui-ci ? » se posait par
/// un parcours de toute la liste, à chaque candidat. Sur une liste d'adresses
/// (20 000 lignes « 70000 VESOUL CEDEX 9 »), chaque ligne est retenue puis
/// comparée aux suivantes : coût quadratique. Avec la fin de ligne cherchée
/// sans borne dans `_finNomExact`, `Ecluse.redact` prenait 6,2 s pour 20 000
/// lignes et 24,4 s pour 40 000 ; le test de coût de `adresse_cedex_test.dart`
/// dépassait sa borne sur le serveur d'intégration continue, `main` compris.
/// Les deux corrigés : 2,0 s et 3,8 s (la borne seule : 3,4 s et 10,0 s).
///
/// La réponse est exacte, quels que soient les intervalles (disjoints ou non) :
/// - les intervalles **figés** ([fige], appelé avant chaque passage) sont triés
///   par début, avec la plus grande fin vue jusque-là : un chevauchement existe
///   si, parmi ceux qui commencent avant la fin demandée (dichotomie), la plus
///   grande fin dépasse le début demandé ;
/// - les intervalles ajoutés **depuis** ne sont parcourus que si leur plus
///   grande fin dépasse le début demandé. Un passage lit le texte de gauche à
///   droite : c'est faux pour presque tous les candidats, et quand c'est vrai
///   le chevauchement est en fin de liste, parcourue à rebours.
final class _Retenues {
  final List<_Range> _tous = [];
  List<int> _debuts = const [];
  List<int> _finMax = const [];
  int _figes = 0;
  int _finMaxRecents = -1;

  void add(_Range r) {
    _tous.add(r);
    if (r.end > _finMaxRecents) _finMaxRecents = r.end;
  }

  /// Range tous les intervalles ajoutés jusqu'ici dans la partie triée.
  void fige() {
    final tries = [..._tous]..sort((a, b) => a.start - b.start);
    final debuts = <int>[];
    final finMax = <int>[];
    var plusGrande = -1;
    for (final r in tries) {
      if (r.end > plusGrande) plusGrande = r.end;
      debuts.add(r.start);
      finMax.add(plusGrande);
    }
    _debuts = debuts;
    _finMax = finMax;
    _figes = _tous.length;
    _finMaxRecents = -1;
  }

  bool chevauche(int start, int end) {
    var lo = 0;
    var hi = _debuts.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_debuts[mid] < end) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0 && _finMax[lo - 1] > start) return true;
    if (_finMaxRecents <= start) return false;
    for (var i = _tous.length - 1; i >= _figes; i--) {
      if (_tous[i].overlaps(start, end)) return true;
    }
    return false;
  }
}

final RegExp _motConfusables = RegExp(r'^(?=[oOlI]*[0-9])[0-9oOlI]+$');

/// Vrai si le premier mot après le code postal n'est fait que de chiffres et
/// de lettres de confusion d'OCR, avec au moins un chiffre (P2-276).
bool _communeFaiteDeConfusables(String valeur) {
  final reste = valeur.length > 5 ? valeur.substring(5).trim() : '';
  if (reste.isEmpty) return false;
  return _motConfusables.hasMatch(reste.split(RegExp(r'\s+')).first);
}
