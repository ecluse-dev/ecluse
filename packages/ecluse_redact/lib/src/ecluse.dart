import 'dart:async';
import 'dart:convert' show jsonDecode;
import 'dart:math' show Random, max, min;

import 'package:ecluse_audit/ecluse_audit.dart'
    show AuditChain, FormesAudit, JournalAudit;
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_reference/ecluse_reference.dart'
    show EcluseReference, FirstNameFrequencies, RareDiseaseCatalog, normName;
import 'package:ecluse_reid/ecluse_reid.dart' show BirthDate, ReferenceDate;

import 'drapeaux.dart';
import 'union_de_lectures.dart';
import 'lettre_de_numero.dart';
import 'heuristics/adresse_detector.dart';
import 'heuristics/commune_detector.dart';
import 'heuristics/communes_grandes.dart';
import 'heuristics/communes_par_departement.dart';
import 'heuristics/date_etendue_detector.dart';
import 'heuristics/date_naissance_detector.dart';
import 'heuristics/email_detector.dart';
import 'heuristics/etablissement_detector.dart';
import 'heuristics/french_first_names.dart';
import 'heuristics/heure_detector.dart';
import 'heuristics/identifiant_cle_invalide_detector.dart';
import 'heuristics/identifiant_detector.dart';
import 'heuristics/homonymes_patronymes.dart';
import 'heuristics/identifiant_ocr_detector.dart';
import 'heuristics/initiale_libelle_detector.dart';
import 'heuristics/initiales_de_personne.dart';
import 'heuristics/introducteur_nom_detector.dart';
import 'heuristics/libelle_champ_detector.dart';
import 'heuristics/liste_sous_intitule_detector.dart';
import 'heuristics/maladie_rare_detector.dart';
import 'heuristics/metier_patronyme_detector.dart';
import 'heuristics/mot_courant.dart';
import 'heuristics/nom_apres_unite_detector.dart';
import 'heuristics/nom_derriere_que_detector.dart';
import 'heuristics/prenom_insee_detector.dart';
import 'heuristics/name_detector.dart';
import 'heuristics/noms_communs_sujet.dart';
import 'heuristics/casse.dart';
import 'heuristics/minuscules_recapitalise_detector.dart';
import 'heuristics/mots_neutres.dart';
import 'heuristics/nom_minuscules_detector.dart';
import 'heuristics/organisation_detector.dart';
import 'heuristics/pays_detector.dart';
import 'heuristics/positions_fixes_detector.dart';
import 'heuristics/tableau_csv.dart'
    show
        TableauAmbiguException,
        TemoinPersonnes,
        avecTemoinPersonnes,
        avecTemoinReprise,
        avecTemoinSecondEntete,
        avecTemoinSoudees,
        patronymesDeTableau,
        cellulesDeNoms,
        cellulesDIdentifiants,
        sansColonnesDePersonnes,
        sansColonnesSoudees,
        sansRefusDeRang,
        sansReprise,
        sansSecondEntete;
import 'heuristics/telephone_date_ocr_detector.dart';
import 'heuristics/telephone_detector.dart';
import 'heuristics/verbes_conjugues.dart';
import 'heuristics/vocabulaire_courant.dart';
import 'heuristics/zero_de_tete_detector.dart';
import 'coupures_de_nom.dart';
import 'extension_nom.dart';
import 'prolongation_particule.dart';
import 'redact_result.dart';
import 'reprise_dates.dart';
import 'risque.dart';
import 'table_de_correspondance.dart';
import 'tete_de_nom.dart';
import 'tokenizer.dart';

part 'apercu.dart';
part 'civilite_abregee.dart';
part 'dossier.dart';
part 'email_dicte.dart';
part 'identites_de_noms.dart';
part 'litteraux_de_jeton.dart';
part 'patronymes_connus.dart';
part 'nombres_dictes.dart';
part 'normalisation_du_texte.dart';
part 'restauration.dart';
part 'session.dart';

/// Familles du masquage étendu (P2-1023, `agent/specs/P2-1019.md`). Toutes
/// **éteintes par défaut** : ce sont des quasi-identifiants, dont le masquage
/// rend le texte moins lisible pour le modèle. L'appelant les demande une à une.
enum FamilleEtendue {
  /// Dates écrites dans le texte ([DateEtendueDetector]).
  dates,

  /// Heures du jour ([HeureDetector]).
  heures,

  /// Communes après une préposition ou un code postal ([CommuneDetector]).
  communes,

  /// Noms de pays d'une liste fermée ([PaysDetector]).
  pays,

  /// Noms collés à une forme juridique ou annoncés ([OrganisationDetector]).
  organisations,
}

/// Façade de pseudonymisation réversible d'Écluse.
///
/// ```dart
/// final result = await Ecluse.redact(texte);
/// // result.maskedText -> texte à envoyer à l'IA
/// // result.mapping    -> table jeton ↔ valeur réelle (reste en mémoire)
/// // result.entities   -> entités détectées (type, confiance)
///
/// final finalText = Ecluse.restore(reponseDuLLM, result.mapping);
/// ```
///
/// `Ecluse.redact` compose, via `EcluseEngine`, les détecteurs à validation
/// structurelle d'`ecluse_core` (NIR, RPPS, IBAN, FINESS, INS) et les
/// détecteurs heuristiques v0 de ce package (voir `lib/src/heuristics/`, remplacés en
/// phase 2 par un NER local — voir ROADMAP.md). `redact` est async parce
/// que `Detector.detect` l'est (contrat uniforme avec le futur NER, qui
/// pourra tourner dans un isolate) — les détecteurs eux-mêmes restent
/// synchrones en interne.
///
/// **Aucun seuil de confiance ne filtre les entités masquées dans cette
/// version** : toute entité détectée, quelle que soit sa confiance, est
/// remplacée par un jeton. Principe : en cas de doute, on protège — un
/// faux positif masqué dégrade un peu le prompt envoyé au LLM, mais un
/// faux négatif non masqué est une fuite. Le routage par seuil de
/// confiance est une décision produit qui viendra plus tard (voir
/// ROADMAP.md, « routage on-device/cloud selon la sensibilité »), pas une
/// décision à prendre silencieusement dans le moteur de redaction.
abstract final class Ecluse {
  /// Détecteurs utilisés par défaut par [redact].
  static const List<Detector> defaultDetectors = [
    LegacyDetectorAdapter(NirDetector(), DetectorTier.structural, name: 'nir'),
    LegacyDetectorAdapter(RppsDetector(), DetectorTier.structural,
        name: 'rpps'),
    // `cleInvalideFr` (P2-252) : un IBAN de forme française à clé invalide est
    // masqué en entier à confiance 0,3, pour qu'une fenêtre FINESS ou
    // téléphone à l'intérieur ne masque jamais qu'une partie du numéro.
    LegacyDetectorAdapter(IbanDetector(cleInvalideFr: true, cartes: true),
        DetectorTier.structural,
        name: 'iban'),
    LegacyDetectorAdapter(InsDetector(), DetectorTier.structural, name: 'ins'),
    FinessDetector(),
    AdeliDetector(),
    LegacyDetectorAdapter(NameDetector(), DetectorTier.reference, name: 'nom'),
    LegacyDetectorAdapter(
        _SansReprise(NomMinusculesDetector()), DetectorTier.reference,
        name: 'nom_minuscules'),
    LegacyDetectorAdapter(InitialeLibelleDetector(), DetectorTier.reference,
        name: 'nom_initiale'),
    LegacyDetectorAdapter(DateNaissanceDetector(), DetectorTier.pattern,
        name: 'date_naissance'),
    LegacyDetectorAdapter(AdresseDetector(), DetectorTier.pattern,
        name: 'adresse'),
    LegacyDetectorAdapter(TelephoneDetector(), DetectorTier.pattern,
        name: 'telephone'),
    LegacyDetectorAdapter(EmailDetector(), DetectorTier.pattern, name: 'email'),
    LegacyDetectorAdapter(EtablissementDetector(), DetectorTier.pattern,
        name: 'etablissement'),
    LegacyDetectorAdapter(
        MinusculesRecapitaliseDetector(AdresseDetector(), communesSeules: true),
        DetectorTier.pattern,
        name: 'adresse_minuscules'),
    LegacyDetectorAdapter(
        MinusculesRecapitaliseDetector(EtablissementDetector(),
            bornerFin: true),
        DetectorTier.pattern,
        name: 'etablissement_minuscules'),
    LegacyDetectorAdapter(IdentifiantDetector(), DetectorTier.pattern,
        name: 'identifiant'),
    SecretDetector(),
  ];

  /// Classement des détecteurs par le filtre des nombres dictés (P2-790), pour
  /// son test seulement : noms des détecteurs que le filtre ne lance jamais,
  /// noms de ceux qu'il ne lance que derrière un mot-clé, et types associés.
  static ({
    Set<String> nonValidants,
    Set<String> faibles,
    Set<EntityType> typesValidants,
    Set<EntityType> typesFaibles,
  }) get filtreNombresDictesPourTest => (
        nonValidants: _detecteursNonValidants,
        faibles: _detecteursFaibles,
        typesValidants: _typesValidants,
        typesFaibles: _typesFaibles,
      );

  /// Budget des nombres dictés (P2-794), pour son test seulement.
  static int get budgetNombresDictesPourTest => _kBudgetUnites;

  /// Unités du budget des nombres dictés que [detect] consomme sur [text], pour
  /// les tests et les mesures seulement : un nombre, sans chronomètre.
  static Future<int> unitesNombresDictesPourTest(
    String text, {
    List<Detector>? detectors,
    PrenomsInsee? prenomsInsee,
  }) async {
    final budget = _BudgetDictes();
    await _detecter(
        text,
        _Etat(),
        detectors,
        _supplementaires(null, prenomsInsee, detectors == null),
        const {},
        null,
        budget);
    return budget.unites;
  }

  // `IdentifiantCleInvalideDetector` (P2-188) n'est volontairement **pas**
  // dans cette liste : contrairement aux autres détecteurs, il doit lire le
  // texte d'origine, jamais la vue de détection (`_vueDeDetection`). Cette
  // vue neutralise notamment la clé d'un NIR nommée à part (P2-42,
  // « 2550814168025 clé 38 ») pour que le NIR se reconnaisse malgré le mot
  // « clé » entre le numéro et sa clé — mais à la condition stricte que
  // cette clé soit juste (« une clé fausse n'est jamais acceptée »,
  // P2-42). Sur la vue, un NIR à clé séparée **fausse** se présenterait à
  // `IdentifiantCleInvalideDetector` comme un NIR normal à clé fausse, et
  // serait masqué à tort : exactement le compromis que P2-42 a refusé. Voir
  // [_detecter], qui l'appelle à part, sur [text].

  /// Détecte les entités personnelles de [text] et produit un texte masqué
  /// par jetons typés, ainsi que la table de correspondance nécessaire à
  /// [restore].
  ///
  /// Une même valeur détectée reçoit toujours le même jeton dans tout le
  /// texte, pour que le LLM garde le fil des références.
  ///
  /// **Secrets** (clés d'API, jetons, clés privées) : masqués comme le reste,
  /// avec un avertissement dans [RedactResult.warnings]. Ils ne sont **pas**
  /// ajoutés à la table de restauration, sauf si [restoreSecrets] est vrai :
  /// un secret restauré dans la réponse affichée pourrait finir copié dans
  /// un autre outil. Avec [refuseSecrets], la présence d'un secret lève
  /// [SecretsRefusedException] au lieu de masquer (mode strict).
  ///
  /// **Rapport de risque** (P2-04) : avec [riskReference] (référence chargée
  /// par l'appelant), [RedactResult.risque] évalue la ré-identification par
  /// profession de santé, lieu et âge restés dans le texte masqué. Sans elle,
  /// la sortie est exactement celle d'avant : fonction inactive, `risque` nul.
  /// Le rapport ne change jamais le texte envoyé.
  ///
  /// **Dossier** (P2-06) : avec [dossier], les jetons et les identités sont
  /// conservés d'un appel à l'autre, en mémoire seulement. Une même valeur
  /// (e-mail, téléphone…) ou une même identité de nom **complète** (au moins
  /// deux segments, identiques) y garde son jeton ; une mention partielle
  /// d'un autre document reçoit un nouveau jeton, jamais une fusion par
  /// patronyme. Les appels d'un même dossier sont sérialisés. Sans [dossier],
  /// la sortie est exactement celle d'avant.
  ///
  /// **Journal d'audit** (P2-96) : avec [journal], chaque appel laisse une
  /// entrée chaînée (comptes par type, jamais de valeur), écrite **avant** que
  /// le résultat soit rendu et avant tout changement du [dossier] : un texte
  /// rendu a toujours sa trace. Un refus de secrets laisse une entrée
  /// `secrets_refused`. Si l'écriture échoue, l'exception du journal remonte et
  /// rien n'est masqué. Sans [journal], la sortie est exactement celle d'avant.
  ///
  /// **Maladies rares** (P2-143) : avec [maladiesRares] (catalogue Orphanet
  /// **chargé** par l'appelant, sinon [StateError]), une maladie rare
  /// rattachée à une personne et non niée est masquée (`[MALADIE_RARE_1]`)
  /// et restaurable ; les pathologies fréquentes restent en clair. Voir
  /// `MaladieRareDetector`. Sans [maladiesRares], la sortie est exactement
  /// celle d'avant.
  ///
  /// **Prénoms de l'INSEE** (P2-149, actif par défaut depuis P2-615,
  /// décision 132) : un prénom du fichier de l'INSEE absent de la liste écrite
  /// à la main, d'effectif au moins égal au seuil (20), suivi d'un patronyme
  /// (« Souleymane Aubry »), est masqué comme un nom. Voir
  /// `PrenomInseeDetector`.
  /// - **Sans [prenomsInsee]** et sans [detectors] : table compilée dans le
  ///   code (`PrenomsInsee.integre()`), aucun asset, aucun accès disque.
  /// - **Désactivation explicite** : `prenomsInsee: PrenomsInsee.desactive` ;
  ///   la sortie est alors celle d'avant P2-615.
  /// - **Avec [detectors]** fournis par l'appelant, rien n'est ajouté tant que
  ///   [prenomsInsee] n'est pas donné : une liste de détecteurs fournie n'est
  ///   jamais complétée à l'insu de l'appelant.
  /// - Avec `PrenomsInsee(effectifs, seuil: …)` : effectifs **chargés** par
  ///   l'appelant, sinon [StateError].
  ///
  /// **Formes verbales** (P2-251) : avec [formesVerbales] (ensemble de mots en
  /// minuscules, accents conservés, **chargé par l'appelant**, par exemple depuis
  /// le paquet optionnel `ecluse_lexique` sous LGPL-LR), un prénom suivi d'une de
  /// ces formes (« Sophie félicite ») est masqué **seul** : le verbe reste
  /// lisible. Ce paquet n'importe jamais le lexique. Sans [formesVerbales] (ou
  /// vide), la sortie est exactement celle d'avant.
  ///
  /// **Date de référence** (P2-475) : avec [dateDeReference] (année, mois,
  /// jour), une date complète accolée à une personne nommée et à un âge
  /// cohérent à ce jour (« Mme X, 14/03/1958, 68 ans ») est masquée comme date
  /// de naissance (voir [DateNaissanceDetector.reference]). C'est à
  /// l'application de la fournir, d'ordinaire la date du jour : Écluse ne lit
  /// jamais l'horloge, sans quoi le même texte ne serait pas toujours masqué de
  /// la même façon. Elle l'emporte sur celle du [dossier]. Sans l'une ni
  /// l'autre, la sortie est exactement celle d'avant ; elle est sans effet sur
  /// des [detectors] fournis, jamais modifiés. Une date inexistante lève
  /// [ArgumentError].
  ///
  /// **Nombres dictés** (P2-794) : un texte qui demande trop de travail pour
  /// lire ses nombres écrits en toutes lettres est refusé en entier par
  /// [TexteTropLourdException], avant tout masquage ; [dossier] et [journal]
  /// restent intacts. [detect] et `Apercu.propose` la lèvent aussi.
  static Future<RedactResult> redact(
    String text, {
    List<Detector>? detectors,
    bool restoreSecrets = false,
    bool refuseSecrets = false,
    EcluseReference? riskReference,
    Dossier? dossier,
    JournalAudit? journal,
    RareDiseaseCatalog? maladiesRares,
    PrenomsInsee? prenomsInsee,
    Set<String>? formesVerbales,
    ReferenceDate? dateDeReference,
    Set<FamilleEtendue> etendu = const {},
  }) {
    _verifieDateDeReference(dateDeReference);
    // Copie : l'appelant ne change pas l'option pendant que le dossier attend.
    final familles = Set<FamilleEtendue>.of(etendu);
    final options = _Options(
        detectors,
        restoreSecrets,
        refuseSecrets,
        riskReference,
        journal,
        _supplementaires(maladiesRares, prenomsInsee, detectors == null),
        formesVerbales ?? const {});
    if (dossier == null) {
      return _redact(text, _Etat(), options, dateDeReference, familles);
    }
    return dossier._serialise(() {
      final etat = dossier._etat;
      if (etat == null) throw const DossierFermeException();
      return _redact(text, etat, options, dateDeReference, familles);
    });
  }

  /// Version du moteur écrite dans le journal d'audit. Tenue égale à la
  /// version de `pubspec.yaml` par un test.
  static const String versionMoteur = 'ecluse_redact 0.2.0';

  /// Description du moteur pour le journal (décision P2-96a n° 4) : version et
  /// noms des détecteurs actifs, construite ici plutôt que fournie par
  /// l'application, pour qu'elle soit toujours exacte. Dès qu'un nom n'est pas
  /// dans [FormesAudit.detecteursConnus], seul le nombre de détecteurs est
  /// donné (P2-651, décision 145) : le nom d'un détecteur d'application est un
  /// texte libre, que le journal refuse désormais à l'écriture ; il en va de
  /// même au-delà de 200 caractères.
  static String descriptionMoteur([List<Detector>? detectors]) {
    final liste = detectors ?? defaultDetectors;
    final noms = [for (final d in liste) d.name];
    if (noms.every(FormesAudit.detecteursConnus.contains)) {
      final complete = '$versionMoteur [${noms.join(',')}]';
      if (complete.length <= 200) return complete;
    }
    return '$versionMoteur [${noms.length} detecteurs]';
  }

  /// Détecte les entités de [text] **sans rien masquer** (P2-16, préalable de
  /// l'aperçu de `agent/specs/P2-08.md`). Renvoie exactement les entités que
  /// [redact] masquerait : triées par position, sans chevauchement.
  ///
  /// **Aucun effet de bord** : pas de jeton attribué, pas de numéro consommé,
  /// pas de patronyme établi, [dossier] inchangé. Avec un [dossier], la
  /// détection est sérialisée après ses appels précédents et profite des
  /// patronymes qu'ils ont établis (P2-14) ; un dossier fermé lève
  /// [DossierFermeException]. [detectors] remplace les détecteurs par défaut,
  /// sans être modifié. [dateDeReference] : comme pour [redact].
  static Future<List<DetectedEntity>> detect(
    String text, {
    List<Detector>? detectors,
    Dossier? dossier,
    RareDiseaseCatalog? maladiesRares,
    PrenomsInsee? prenomsInsee,
    Set<String>? formesVerbales,
    ReferenceDate? dateDeReference,
    Set<FamilleEtendue> etendu = const {},
  }) {
    _verifieDateDeReference(dateDeReference);
    final familles = Set<FamilleEtendue>.of(etendu);
    Future<List<DetectedEntity>> lit(
            _Etat etat, List<Detector> extra, Set<String> formes) async =>
        _parCellule(_etendues(
            text,
            await _detecter(
                text, etat, detectors, extra, formes, dateDeReference),
            familles));
    final extra =
        _supplementaires(maladiesRares, prenomsInsee, detectors == null);
    final formes = formesVerbales ?? const <String>{};
    if (dossier == null) return lit(_Etat(), extra, formes);
    return dossier._serialise(() {
      final etat = dossier._etat;
      if (etat == null) throw const DossierFermeException();
      return lit(etat, extra, formes);
    });
  }

  /// Masquage étendu (P2-1023) : ajoute à [resolved] les familles demandées,
  /// **seulement sur les passages qu'aucune entité ne couvre**. Rien de ce que
  /// la détection masque n'est démasqué : une date de naissance reste
  /// `dateNaissance`, un nom ou une adresse l'emporte. Seule exception au type,
  /// un téléphone étranger qui mord sur une date ou une heure lui cède ces
  /// caractères ([_rogneTelephonesEtrangers]). Sans famille demandée,
  /// [resolved] est rendu tel quel.
  static List<DetectedEntity> _etendues(String text,
      List<DetectedEntity> resolved, Set<FamilleEtendue> familles) {
    if (familles.isEmpty) return resolved;
    final moments = [
      if (familles.contains(FamilleEtendue.dates))
        ...const DateEtendueDetector().detect(text),
      if (familles.contains(FamilleEtendue.heures))
        ...const HeureDetector().detect(text),
    ];
    final base = _rogneTelephonesEtrangers(text, resolved, moments);
    final temps = _complete(text, base, [
      ...moments,
      if (familles.contains(FamilleEtendue.communes))
        ...const CommuneDetector().detect(text),
      if (familles.contains(FamilleEtendue.pays))
        ...const PaysDetector().detect(text),
    ]);
    if (!familles.contains(FamilleEtendue.organisations)) return temps;
    // Après les dates et les heures : « SAS Valmorin Mars 2026 » garde sa date
    // entière, le nom est rogné, l'année ne reste pas en clair (sonde #1595).
    return _complete(text, temps, const OrganisationDetector().detect(text),
        rogne: true);
  }

  /// Indicatif autre que celui de la France et de l'outre-mer.
  static final RegExp _teteEtrangere = RegExp(
    r'^\(?(?:\+(?!\(?(?:33|262|590|594|596))'
    r'|00(?![ .\-\u00A0\u202F]?(?:33|262|590|594|596)))',
  );

  /// Comme [_bords], en gardant le « + » ou « (+ » de tête d'un numéro.
  static final RegExp _bordsDeNumero =
      RegExp(r'(?:\(?\+|[0-9])(?:.*[0-9])?', dotAll: true);

  /// P2-1005 : un numéro étranger n'a pas de longueur fixe, sa lecture peut
  /// prendre le début de la date ou de l'heure qui le suit (« … 29, 12 mars »),
  /// et le reste repartait en clair. Les [moments] passent alors d'abord, et le
  /// numéro est rogné à leur bord. Il ne cède que les caractères qu'une date ou
  /// une heure reprend : rien n'est démasqué.
  static List<DetectedEntity> _rogneTelephonesEtrangers(String text,
      List<DetectedEntity> resolved, List<DetectedEntity> moments) {
    if (moments.isEmpty) return resolved;
    final touches = <DetectedEntity>[];
    final autres = <DetectedEntity>[];
    for (final e in resolved) {
      final touche = e.type == EntityType.telephone &&
          _teteEtrangere.hasMatch(e.value) &&
          moments.any((m) => m.start < e.end && e.start < m.end);
      (touche ? touches : autres).add(e);
    }
    if (touches.isEmpty) return resolved;
    return _complete(text, _complete(text, autres, [...moments]), touches,
        rogne: true, bords: _bordsDeNumero);
  }

  /// Ajoute à [pris] (triées, sans chevauchement) les [candidats] qui tombent
  /// sur des passages libres. Avec [rogne], un candidat en partie couvert
  /// garde ses morceaux libres au lieu d'être abandonné en bloc.
  static List<DetectedEntity> _complete(
      String text, List<DetectedEntity> pris, List<DetectedEntity> candidats,
      {bool rogne = false, RegExp? bords}) {
    candidats
        .sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);
    final sortie = [...pris];
    var i = 0;
    var fin = 0;
    for (final c in candidats) {
      while (i < pris.length && pris[i].end <= c.start) {
        i++;
      }
      final occupe = i < pris.length && pris[i].start < c.end;
      if (!occupe && c.start >= fin) {
        sortie.add(c);
        fin = c.end;
        continue;
      }
      if (!rogne) continue;
      var debut = c.start > fin ? c.start : fin;
      for (var j = i; debut < c.end; j++) {
        final libre =
            j < pris.length && pris[j].start < c.end ? pris[j].start : c.end;
        if (libre > debut) {
          final morceau =
              (bords ?? _bords).firstMatch(text.substring(debut, libre));
          if (morceau != null) {
            final a = debut + morceau.start, b = debut + morceau.end;
            sortie.add(DetectedEntity(
              type: c.type,
              start: a,
              end: b,
              value: text.substring(a, b),
              confidence: c.confidence,
            ));
            fin = b;
          }
        }
        if (libre == c.end) break;
        if (pris[j].end > debut) debut = pris[j].end;
      }
    }
    return sortie..sort((a, b) => a.start - b.start);
  }

  /// Du premier au dernier caractère qui porte du sens.
  static final RegExp _bords =
      RegExp(r'[\p{L}\p{N}](?:.*[\p{L}\p{N}])?', unicode: true, dotAll: true);

  /// Détecteurs ajoutés par les options (P2-143, P2-149). Construits à
  /// l'appel, pour qu'un catalogue ou des effectifs non chargés soient
  /// refusés avant toute détection.
  ///
  /// [parDefaut] : vrai quand l'appelant n'a pas fourni ses propres
  /// détecteurs ; alors, sans [prenomsInsee], la table intégrée est utilisée
  /// (P2-615).
  static List<Detector> _supplementaires(
      RareDiseaseCatalog? maladiesRares, PrenomsInsee? prenomsInsee,
      [bool parDefaut = false]) {
    final prenoms = prenomsInsee ?? (parDefaut ? PrenomsInsee.integre() : null);
    return [
      if (maladiesRares != null)
        LegacyDetectorAdapter(
            MaladieRareDetector(maladiesRares), DetectorTier.reference,
            name: 'maladie_rare'),
      if (prenoms != null && prenoms.actif)
        LegacyDetectorAdapter(
            PrenomInseeDetector(prenoms), DetectorTier.reference,
            name: 'prenom_insee'),
    ];
  }

  /// P2-1884 : [_detecterUneLecture] avec les règles « qui remplacent »
  /// allumées ; si l'une a joué, relu sans elles, au plus deux lectures quel que
  /// soit leur nombre. Masqué : la lecture sans les règles, intacte, plus ce
  /// que l'autre ajoute sur les passages encore en clair. Appris : les noms des
  /// deux.
  static Future<List<DetectedEntity>> _detecter(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final temoin = TemoinRemplacement();
    final avec = await runZoned(
        () => _detecterUneLecture(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, budget),
        zoneValues: {cleRemplacements: true, cleTemoinRemplacements: temoin});
    if (!temoin.applique) return avec;
    final sans = await _detecterUneLecture(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference);
    // Un nom que la lecture avec les règles lit sous une entité de l'autre est
    // porté par celle-ci : il n'est appris que si elle est bien masquée.
    for (final nom in avec) {
      if (nom.type != EntityType.nom || (_ajoutsCentraux[nom] ?? false)) {
        continue;
      }
      for (final porteur in sans) {
        if (porteur.start >= nom.end || nom.start >= porteur.end) continue;
        if (porteur.type != EntityType.nom ||
            porteur.start != nom.start ||
            porteur.end != nom.end) {
          (_nomsAussiAppris[porteur] ??= []).add(nom);
        }
        break;
      }
    }
    return _avecEtablissementsAjoutes(text, sans, avec, (e) => e);
  }

  /// Noms de la lecture avec les règles « qui remplacent », portés jusqu'à
  /// [_appliquer] par l'entité qui les recouvre.
  static final Expando<List<DetectedEntity>> _nomsAussiAppris = Expando();

  /// Lecture de [_detecterSansVariantes] ; puis, pour chaque ligne qui porte un
  /// nom de la liste tapé avec une faute (P2-1840), lecture de cette ligne avec
  /// ce mot ajouté à la liste, pour ce seul appel. Seuls les noms qui couvrent
  /// une variante sont réunis à la première lecture : elle reste entière (la
  /// variante s'apparie avec ses voisins et pourrait en laisser un hors du
  /// jeton, « Zelggof Balzuc Tessandier »), et le temps ne croît qu'avec le
  /// nombre de lignes concernées.
  static Future<List<DetectedEntity>> _detecterUneLecture(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final variantes = detectors != null
        ? const <String, Set<String>>{}
        : _variantesAUneFaute(_vueDeDetection(text).$1, etat.fournis._noms);
    final sans = await _detecterSansVariantes(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference, budget);
    if (variantes.isEmpty) return sans;
    final copie = etat.copie()
      ..fournis._noms.addAll(variantes.keys)
      // La règle des noms « déjà masqués » (P2-1279) suit le nom déformé.
      ..nomsDejaMasques.addAll([
        for (final v in variantes.entries)
          if (v.value.every(etat.nomsDejaMasques.contains)) v.key,
      ]);
    final date = dateDeReference ?? _dateDuDossier(etat);
    final ajouts = <DetectedEntity>[];
    for (final ligne in _ligne.allMatches(text)) {
      final (vue, positions) = _vueDeDetection(ligne[0]!);
      final occurrences = [
        for (final m in _motDuTexte.allMatches(vue))
          if (variantes.containsKey(m[0]!.toLowerCase()))
            ligne.start + (positions == null ? m.start : positions[m.start]),
      ];
      if (occurrences.isEmpty) continue;
      // Une mémoire neuve : les lectures dépendent de la liste.
      final lues = await avecMemoire(() => _detecterSansVariantes(
          ligne[0]!, copie, detectors, supplementaires, formesVerbales, date));
      for (final e in lues) {
        final debut = ligne.start + e.start;
        final fin = ligne.start + e.end;
        if (e.type != EntityType.nom ||
            !occurrences.any((i) => debut <= i && i < fin)) {
          continue;
        }
        ajouts.add(DetectedEntity(
          type: e.type,
          start: debut,
          end: fin,
          value: e.value,
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        ));
      }
    }
    return unionAdditive(sans, ajouts, texteNoms: text);
  }

  static final RegExp _ligne = RegExp(r'[^\r\n]+');

  /// Lecture de [_detecterAvecReprises], puis les initiales des personnes
  /// nommées dans le texte ou le dossier (P2-1360), en tout dernier et
  /// additives : elles ne sont pas apprises comme des patronymes.
  static Future<List<DetectedEntity>> _detecterSansVariantes(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final lues = await _detecterAvecReprises(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference, budget);
    if (detectors != null) return lues;
    // P2-1778 : en dernier, et sur ce qui est encore en clair seulement.
    final entites = avecLettreDeNumero(text, lues);
    final initiales =
        initialesDePersonne(text, _ecrituresDeNoms(etat, text, entites));
    final complet =
        _avecEtablissementsAjoutes(text, entites, initiales, (e) => e);
    if (!identical(complet, entites)) {
      final avant = {...entites};
      for (final ajout in complet) {
        if (!avant.contains(ajout)) _ajoutsCentraux[ajout] = true;
      }
    }
    // Les mots de liste (P2-1832) après la lecture complète : ils n’en évincent
    // rien ; les autres moitiés ensuite, pour un nom composé d’un mot de plus.
    final avecListes =
        _avecMotsDeListe(text, _avecAjoutsNonAppris(text, complet));
    return _avecValeursWifi(
        text,
        _avecNaissancesReprises(
            text, etat, _avecAutresMoities(text, etat, avecListes)));
  }

  /// P2-1832 : le patronyme des listes « Mmes Prénom Nom, … », sur les seuls
  /// passages encore en clair, et ses autres mentions quand le prénom est connu.
  /// Sans prénom connu, le mot n'est pas appris.
  static List<DetectedEntity> _avecMotsDeListe(
      String text, List<DetectedEntity> lues) {
    final ajouts = <DetectedEntity>[];
    final centraux = <DetectedEntity>[];
    DetectedEntity nom(int start, int end) => DetectedEntity(
          type: EntityType.nom,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.9,
        );
    for (final mot in NameDetector.motsDeListe(text)) {
      final entite = nom(mot.start, mot.end);
      if (!mot.apprendre) {
        centraux.add(entite);
        continue;
      }
      ajouts.add(entite);
      final autres = RegExp(
        '(?<![\\p{L}\\p{N}])(?:${RegExp.escape(entite.value)}|'
        '${RegExp.escape(entite.value.toUpperCase())})(?![\\p{L}\\p{N}])',
        unicode: true,
      );
      for (final m in autres.allMatches(text)) {
        ajouts.add(nom(m.start, m.end));
      }
    }
    var complet = lues;
    for (final liste in [ajouts, centraux]) {
      if (liste.isEmpty) continue;
      final avant = {...complet};
      complet = _complete(text, complet, liste);
      if (identical(liste, centraux)) {
        for (final ajout in complet) {
          if (!avant.contains(ajout)) _ajoutsCentraux[ajout] = true;
        }
      }
    }
    return complet;
  }

  /// P2-1888 : les autres écritures d'une date de naissance masquée, ici ou
  /// dans le dossier, sur les passages encore en clair. Voir
  /// [reprisesDeNaissance].
  static List<DetectedEntity> _avecNaissancesReprises(
      String text, _Etat etat, List<DetectedEntity> lues) {
    final prefixe = '[${entityTypeLabel(EntityType.dateNaissance)}_';
    final naissances = [
      for (final e in etat.mapping.entries)
        if (e.key.startsWith(prefixe)) e.value,
      for (final e in lues)
        if (e.type == EntityType.dateNaissance) e.value,
    ];
    if (naissances.isEmpty) return lues;
    final (vue, positions) = _vueDeDetection(text);
    final reprises = [
      ...reprisesDeNaissance(text, naissances),
      if (!identical(vue, text))
        for (final e in reprisesDeNaissance(vue, naissances))
          _auTexte(e, text, positions),
    ];
    return reprises.isEmpty ? lues : _complete(text, lues, reprises);
  }

  /// P2-1885 : le mot de passe derrière « wifi : » et le numéro d'allocataire
  /// de la CAF, en tout dernier, sur les seuls passages encore en clair : rien de ce qui est lu ne change de type,
  /// et le dossier apprend les mêmes noms.
  static List<DetectedEntity> _avecValeursWifi(
          String text, List<DetectedEntity> lues) =>
      _avecEtablissementsAjoutes(
          text,
          lues,
          [
            for (final v in SecretDetector.valeursWifi(text))
              DetectedEntity(
                type: EntityType.secret,
                start: v.start,
                end: v.end,
                value: text.substring(v.start, v.end),
                confidence: 0.75,
                tier: DetectorTier.pattern,
              ),
            ...IdentifiantDetector.numerosCaf(text),
          ],
          (e) => e);

  /// P2-1865 : « M. Dorvik-Kermel dort. » puis « Vu Dorvik-Lemel » : la moitié
  /// apprise passait devant la lecture du nom entier et laissait « -Lemel » en
  /// clair. La mention s'étend, des deux côtés, au mot à capitale relié par un
  /// trait d'union. L'entité étendue n'apprend rien. Restent tels quels : un
  /// saint, une commune, un jour, un mois, un mot de service.
  static List<DetectedEntity> _avecAutresMoities(
      String text, _Etat etat, List<DetectedEntity> entites) {
    if (!text.contains(_traitDeNomDouble)) return entites;
    final moities = <String>{
      for (final p in _appris(etat.patronymes))
        p.substring(p.startsWith(_marqueMetier) || p.startsWith(_marqueLiaison)
            ? 1
            : 0),
      for (final e in entites)
        if (e.type == EntityType.nom)
          ...NameDetector.partiesDeNomDouble(e.value, e.confidence),
    }.map((p) => p.toLowerCase()).toSet();
    if (moities.isEmpty) return entites;

    bool seJoint(String mot, String compose) =>
        !const {'saint', 'sainte', 'st', 'ste'}.contains(mot.toLowerCase()) &&
        !_choseDUneDonnee(mot) &&
        !AdresseDetector.estNomDeCommune(compose);

    final tries = [...entites]..sort((a, b) => a.start - b.start);
    var change = false;
    for (var i = 0; i < tries.length; i++) {
      final e = tries[i];
      if (e.type != EntityType.nom) continue;
      // Les bornes des voisines : l'extension ne les mord jamais.
      final plancher = i == 0 ? 0 : tries[i - 1].end;
      final plafond = i + 1 == tries.length ? text.length : tries[i + 1].start;
      var debut = e.start;
      var fin = e.end;
      if (moities
          .contains(_dernierMot.firstMatch(e.value)?.group(0)?.toLowerCase())) {
        while (true) {
          final m = _motAccoleApres.matchAsPrefix(text, fin);
          if (m == null ||
              m.end > plafond ||
              !seJoint(m[1]!, text.substring(debut, m.end))) {
            break;
          }
          fin = m.end;
        }
      }
      if (moities
          .contains(_premierMot.firstMatch(e.value)?.group(0)?.toLowerCase())) {
        while (true) {
          final depart = max(plancher, debut - 40);
          final m = _motAccoleAvant.firstMatch(text.substring(depart, debut));
          if (m == null ||
              !seJoint(m[1]!, text.substring(depart + m.start, fin))) {
            break;
          }
          debut = depart + m.start;
        }
      }
      if (debut == e.start && fin == e.end) continue;
      final etendue = DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: e.confidence,
        provenance: e.provenance,
      );
      _ajoutsCentraux[etendue] = true;
      tries[i] = etendue;
      change = true;
    }
    // P2-1893 : dans le texte même qui établit « Dorvik-Kermel », le nom
    // double « Dorvik-Lemel », qu'aucune lecture ne couvre, part en entier.
    // Chacune de ses parties doit pouvoir être reprise seule.
    final ajouts = <DetectedEntity>[];
    var voisine = 0;
    for (final m in _composeACapitales.allMatches(text)) {
      while (voisine < tries.length && tries[voisine].end <= m.start) {
        voisine++;
      }
      if (voisine < tries.length && tries[voisine].start < m.end) continue;
      final parties = m[0]!.split(_traitDeNomDouble);
      final reprenables = NameDetector.partiesDeNomDouble(parties.join('-'), 1);
      if (reprenables.length != parties.length ||
          !reprenables.any((p) => moities.contains(p.toLowerCase())) ||
          !parties.every((p) => seJoint(p, m[0]!))) {
        continue;
      }
      // Confiance d'un ajout prudent : elle n'établit aucune autre moitié.
      final ajout = DetectedEntity(
          type: EntityType.nom,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.5);
      _ajoutsCentraux[ajout] = true;
      ajouts.add(ajout);
    }
    if (ajouts.isNotEmpty) {
      return [...tries, ...ajouts]..sort((a, b) => a.start - b.start);
    }
    return change ? tries : entites;
  }

  static final RegExp _composeACapitales = RegExp(
      r'(?<![\p{L}\p{M}\p{N}_@.\-\u2010-\u2013])\p{Lu}[\p{L}\p{M}]+'
      r'(?:[-\u2010-\u2013]\p{Lu}[\p{L}\p{M}]+)+'
      r'(?![\p{L}\p{M}\p{N}_@]|[-\u2010-\u2013][\p{L}\p{M}\p{N}])',
      unicode: true);

  static final RegExp _traitDeNomDouble = RegExp(r'[-\u2010-\u2013]');
  static final RegExp _premierMot =
      RegExp(r'^\p{Lu}[\p{L}\p{M}]*', unicode: true);
  static final RegExp _dernierMot =
      RegExp(r'(?<![\p{L}\p{M}])\p{Lu}[\p{L}\p{M}]*$', unicode: true);
  static final RegExp _motAccoleApres = RegExp(
      r'[-\u2010-\u2013](\p{Lu}[\p{L}\p{M}]+)(?![\p{L}\p{M}\p{N}_@])',
      unicode: true);
  static final RegExp _motAccoleAvant = RegExp(
      r'(?<![\p{L}\p{M}\p{N}_@.])(\p{Lu}[\p{L}\p{M}]+)[-\u2010-\u2013]$',
      unicode: true);

  /// En tout dernier, sur les seuls passages encore en clair : les noms d'une
  /// liste sous intitulé (P2-1820), puis le mot derrière un mot d'unité
  /// (P2-1850). Marqués : ni le texte ni le dossier ne les apprennent.
  static List<DetectedEntity> _avecAjoutsNonAppris(
      String text, List<DetectedEntity> lues) {
    final (vue, positions) = _vueDeDetection(text);
    var complet = lues;
    for (final detecteur in const <EntityDetector>[
      ListeSousIntituleDetector(),
      NomApresUniteDetector(),
    ]) {
      // Le texte ET la vue : la vue raccorde des fins de ligne (« ch. 12 »
      // suivi d'une rangée), qui couperaient la liste ; elle seule lit les
      // accents décomposés et les caractères invisibles.
      final trouves = [
        ...detecteur.detect(text),
        if (!identical(vue, text))
          for (final e in detecteur.detect(vue)) _auTexte(e, text, positions),
      ];
      if (trouves.isNotEmpty) complet = _complete(text, complet, trouves);
    }
    if (identical(complet, lues)) return lues;
    final avant = {...lues};
    for (final ajout in complet) {
      if (!avant.contains(ajout)) _ajoutsCentraux[ajout] = true;
    }
    return complet;
  }

  /// Noms entiers déjà lus : ceux du dossier, et ceux du texte, deux noms
  /// que seul un blanc sépare n'en faisant qu'un.
  static Iterable<String> _ecrituresDeNoms(
      _Etat etat, String text, List<DetectedEntity> entites) sync* {
    for (final identite in etat.nomIdentities) {
      yield* identite.surfaces.keys;
    }
    DetectedEntity? precedent;
    for (final e in entites) {
      if (e.type != EntityType.nom) continue;
      yield e.value;
      // « Mme Rousseau Mme Hamel » : une civilité ouvre une autre personne.
      if (precedent != null &&
          !commenceParCivilite(e.value) &&
          _blancDeLigne.hasMatch(text.substring(precedent.end, e.start))) {
        yield '${precedent.value} ${e.value}';
      }
      precedent = e;
    }
  }

  static final RegExp _blancDeLigne = RegExp(r'^[ \t\u00A0\u202F]+$');

  /// P2-1827 : la lecture avec les écritures sans accent de la liste est
  /// additive sur le RÉSULTAT. « Zelou Quervaz » reconnu d'après « Zélou
  /// Quervaz » coupait la lecture de « Quervaz de La Fontaine » : si une
  /// écriture a été ajoutée, seconde lecture sans elle, puis union. Tout
  /// caractère masqué sans la règle reste masqué.
  static Future<List<DetectedEntity>> _detecterAvecReprises(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    Future<List<DetectedEntity>> lecture() => _lectureAvecReprises(text, etat,
        detectors, supplementaires, formesVerbales, dateDeReference, budget);
    final temoin = _TemoinAccents();
    final tete =
        await runZoned(lecture, zoneValues: {_cleTemoinAccents: temoin});
    if (!temoin.appliquee) return tete;
    final sans = await runZoned(lecture, zoneValues: {_cleSansAccents: true});
    return unionAdditive(sans, tete, texteNoms: text);
  }

  /// Lecture de [_detecterSansMinuscules], puis les noms déjà masqués repris
  /// écrits tout en minuscules (P2-1279), additifs.
  static Future<List<DetectedEntity>> _lectureAvecReprises(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final entites = await _detecterSansMinuscules(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference, budget);
    if (detectors != null) return entites;
    final (vue, positions) = _vueDeDetection(text);
    final reprises = [
      ..._reprisesEnMinuscules(vue, {
        ..._nomsAReprendre(etat, entites),
        ..._ecrituresSansAccent(vue, etat.nomsDejaMasques),
      }),
      // P2-1639 : « de la Tour » après « Mme Jeanne de la Tour ».
      ..._reprisesAParticule(vue, [
        for (final e in etat.mapping.entries)
          if (e.key.startsWith('[NOM_')) e.value,
        for (final e in entites)
          if (e.type == EntityType.nom) e.value,
        ...etat.nomsACheval,
      ]),
    ];
    if (reprises.isEmpty) return entites;
    return _avecEtablissementsAjoutes(
        text, entites, reprises, (e) => _auTexte(e, text, positions));
  }

  /// P2-1105 (décision 298) : un mot grammatical appris comme nom (« Sans »,
  /// « Deux », « Pas » : patronymes attestés) n'est repris qu'avec sa capitale.
  /// Les entités de la lecture ordinaire restent INTACTES, sauf celles que
  /// [ReprisesRefusees] écarte ; une seconde lecture, sans reprise de ces mots,
  /// rend alors ce qui n'en dépendait pas (une première mention, un voisin).
  /// Sans entité écartée, une seule lecture.
  static Future<List<DetectedEntity>> _detecterSansMinuscules(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final tete = await _detecterToutesMentions(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference, budget);
    if (detectors != null) return tete;
    final reprises = ReprisesRefusees(text);
    final ecartees = {
      for (final e in tete)
        if (e.type == EntityType.nom && reprises.refuse(e.start, e.end)) e,
    };
    if (ecartees.isEmpty) return tete;
    final sans = await sansRepriseGrammaticale(() => _detecterToutesMentions(
        text,
        etat,
        detectors,
        supplementaires,
        formesVerbales,
        dateDeReference));
    // Une entité que la seconde lecture trouve à l'identique ne devait rien à
    // la reprise : elle reste telle quelle.
    final independantes = {
      for (final e in sans)
        if (e.type == EntityType.nom) (e.start, e.end),
    };
    ecartees.removeWhere((e) => independantes.contains((e.start, e.end)));
    if (ecartees.isEmpty) return tete;
    final rendus = ecartees.toList()..sort((a, b) => a.start - b.start);
    var i = 0;
    final ajouts = <DetectedEntity>[];
    for (final e in [...sans]..sort((a, b) => a.start - b.start)) {
      while (i < rendus.length && rendus[i].end <= e.start) {
        i++;
      }
      if (i < rendus.length && rendus[i].start < e.end) ajouts.add(e);
    }
    return _avecEtablissementsAjoutes(
        text,
        [
          for (final e in tete)
            if (!ecartees.contains(e)) e,
        ],
        ajouts,
        (e) => e);
  }

  /// Détection pure : lit [etat] (patronymes établis) sans jamais le modifier.
  /// P2-450 : le résultat résolu reçoit, en plus, les noms qui suivent une
  /// civilité abrégée en fin d'adresse ou d'établissement (voir
  /// `civilite_abregee.dart`) ; rien de ce que la lecture de base masque n'est
  /// modifié.
  static Future<List<DetectedEntity>> _detecterToutesMentions(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    final entites = await _detecterAvantMentions(text, etat, detectors,
        supplementaires, formesVerbales, dateDeReference, budget);
    if (!_avecPrenomsInsee(detectors, supplementaires)) return entites;
    // P2-960 : les autres mentions d'un nom lu avec sa liaison. En tout
    // dernier, après toutes les réunions de lectures : posées avant, elles
    // laissaient seul le point d'un empan « . Le Goff », qui était alors
    // écarté.
    final (vue, positions) = _vueDeDetection(text);
    final noms = {
      for (final e in entites)
        if (e.type == EntityType.nom)
          for (var i = e.start; i < e.end; i++) i,
    };
    // P2-1048 : « Claire VON Malvaux », puis ses mentions. Ces paires sont
    // masquées elles aussi : leur patronyme se reprend comme les autres.
    final etrangeres = _lecteurDePaires.particulesEtrangeres(vue);
    bool estMasque(int i) =>
        noms.contains(positions == null ? i : positions[i]) ||
        etrangeres.any((e) => e.start <= i && i < e.end);
    final avecMentions = _avecEtablissementsAjoutes(
        text,
        entites,
        [
          ...etrangeres,
          ..._lecteurDePaires.mentionsALiaison(vue, estMasque),
        ],
        (e) => _auTexte(e, text, positions));
    // P2-1040 : « Margit G. Åkesson », en tout dernier. Seuls les caractères
    // encore en clair sont ajoutés : les entités déjà lues restent intactes, le
    // dossier en apprend les mêmes noms.
    final complet = _avecEtablissementsAjoutes(
        text,
        avecMentions,
        _lecteurDePaires.initialeCentrale(vue).toList(),
        (e) => _auTexte(e, text, positions));
    for (final ajout in complet) {
      if (!avecMentions.contains(ajout)) _ajoutsCentraux[ajout] = true;
    }
    return _avecMentionsCentrales(text, vue, positions, complet);
  }

  /// P2-1069 (décision 287) : « Vu Margit G. Åkesson lundi. Åkesson
  /// rappelle. » La pièce suivante d'un dossier masquait ce patronyme, le même
  /// texte non. La même lecture (`NameDetector` amorcé) est faite ici, une
  /// seule fois et seulement si un tel patronyme reste en clair ; elle n'ajoute
  /// que des mentions de ce patronyme et n'apprend rien au dossier.
  static List<DetectedEntity> _avecMentionsCentrales(String text, String vue,
      List<int>? positions, List<DetectedEntity> base) {
    final masques = <int>{
      for (final e in base)
        if (e.type == EntityType.nom)
          for (var i = e.start; i < e.end; i++) i,
    };
    final patronymes = <String>{};
    void retient(String valeur, double confiance) {
      final nom = NameDetector.patronymeCentral(valeur, confiance);
      // Un mot courant pris pour patronyme (« Claude A. Petit ») masquerait
      // ensuite « Petit à petit ».
      if (nom != null &&
          !repriseEcartee(nom) &&
          !_motCourantDeCellule(nom) &&
          !estMotNeutre(nom.toLowerCase())) {
        patronymes.add(nom.toLowerCase());
      }
    }

    for (final e in base) {
      if (e.type == EntityType.nom) retient(e.value, e.confidence);
    }
    for (final lu in _lecteurDePaires.initialeCentrale(vue)) {
      final e = _auTexte(lu, text, positions);
      if (masques.contains(e.start) || masques.contains(e.end - 1)) {
        retient(e.value, lu.confidence);
      }
    }
    // P2-1142 : de même derrière « J. von Nom », sans prénom.
    for (final lu in PrenomInseeDetector.patronymesAInitialeParticule(vue)) {
      final debut = positions == null ? lu.start : positions[lu.start];
      if (masques.contains(debut) &&
          !repriseEcartee(lu.nom) &&
          !_motCourantDeCellule(lu.nom) &&
          !estMotNeutre(lu.nom.toLowerCase())) {
        patronymes.add(lu.nom.toLowerCase());
      }
    }
    if (patronymes.isEmpty) return base;
    // Un seul parcours du texte, quel que soit le nombre de noms.
    final segments = {
      for (final nom in patronymes)
        for (final m in _motCapitalise.allMatches(nom.toUpperCase()))
          m[0]!.toLowerCase(),
    };
    final occurrences = <int>{};
    for (final m in _motCapitalise.allMatches(text)) {
      if (segments.contains(m[0]!.toLowerCase()) &&
          !masques.contains(m.start)) {
        occurrences.add(m.start);
      }
    }
    if (occurrences.isEmpty) return base;
    final mentions = [
      for (final lu in NameDetector(knownSurnames: patronymes).detect(vue))
        if (lu.type == EntityType.nom) _auTexte(lu, text, positions),
    ];
    final complet = _avecEtablissementsAjoutes(
        text,
        base,
        [
          for (final e in mentions)
            if (occurrences.any((i) => e.start <= i && i < e.end)) e,
        ],
        (e) => e);
    final avant = {...base};
    for (final ajout in complet) {
      if (!avant.contains(ajout)) _ajoutsCentraux[ajout] = true;
    }
    return complet;
  }

  /// Mot qui commence par une majuscule et n'est pas la fin d'un mot.
  static final RegExp _motCapitalise =
      RegExp(r'(?<![\p{L}\p{M}\p{N}])\p{Lu}[\p{L}\p{M}]+', unicode: true);

  static bool _avecPrenomsInsee(
          List<Detector>? detectors, List<Detector> supplementaires) =>
      detectors == null &&
      supplementaires
          .any((d) => d is LegacyDetectorAdapter && d.name == 'prenom_insee');

  /// Empans ajoutés par « Prénom I. Nom » (P2-1040) : rien de ce qu'ils lisent
  /// n'est appris comme un patronyme ordinaire.
  static final Expando<bool> _ajoutsCentraux = Expando();

  static Future<List<DetectedEntity>> _detecterAvantMentions(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-1034 : la partie locale accentuée (P2-1002) recouvre des noms que la
    // lecture précédente lisait (« Mme Dupré.martin@… »). Seconde lecture
    // complète avec l'ancien motif : ce qu'elle masque en plus est ajouté, et
    // les noms passés sous l'adresse restent appris par le dossier. Sans
    // adresse accentuée, une seule lecture.
    final tete = await _detecterAvecOe(text, etat, detectors, supplementaires,
        formesVerbales, dateDeReference, budget);
    final accentuees = [
      for (final e in tete)
        if (e.type == EntityType.email &&
            EmailDetector.aUneLettreAccentuee(e.value))
          e
    ];
    if (accentuees.isEmpty) return rogneTetesDeNom(text, tete);
    final avant = await EmailDetector.sansPartieLocaleAccentuee(() =>
        _detecterAvecOe(text, etat, detectors, supplementaires, formesVerbales,
            dateDeReference));
    for (final courriel in accentuees) {
      final sous = [
        for (final e in avant)
          if (e.type == EntityType.nom &&
              e.start < courriel.end &&
              courriel.start < e.end)
            e
      ];
      if (sous.isNotEmpty) _nomsSousCourriel[courriel] = sous;
    }
    return rogneTetesDeNom(
        text, _avecEtablissementsAjoutes(text, tete, avant, (e) => e));
  }

  /// Noms que l'ancienne lecture trouvait sous une adresse accentuée, portés
  /// par l'entité de cette adresse jusqu'à [_appliquer] : ils ne sont appris
  /// que si elle est bien masquée (l'aperçu peut la refuser).
  static final Expando<List<DetectedEntity>> _nomsSousCourriel = Expando();

  /// Vrai si [patronyme], lu dans [valeur] (un nom passé sous une adresse
  /// accentuée et les quelques caractères qui le précèdent), est un mot d'usage, une civilité ou une commune, et que
  /// rien autour ne fait la preuve d'une personne (P2-1044) : ni le mot
  /// lui-même prénom, ni civilité ou prénom devant, ni prénom juste derrière.
  /// Seul l'apprentissage pour la suite du dossier est retenu : la pièce en
  /// cours reste masquée.
  static bool _motDUsageSousCourriel(String valeur, String patronyme) {
    final mot = patronyme.toLowerCase().replaceAll('.', '');
    final sansAccent = _sansAccentPourUsage(mot);
    if (frenchFirstNames.contains(sansAccent)) return false;
    final mots = valeur.split(RegExp(r'[ \t\r\n\u00A0\u202F]+'));
    final i = mots.indexWhere((m) => m.toLowerCase().startsWith(mot));
    if (i < 0) return false;
    for (final avant in mots.take(i)) {
      final a = _sansAccentPourUsage(avant.toLowerCase().replaceAll('.', ''));
      if (_civilitesDUsage.contains(a) || _estPrenomVoisin(a)) {
        return false;
      }
    }
    if (i + 1 < mots.length &&
        _estPrenomVoisin(mots[i + 1].split(RegExp('[-.]')).first)) {
      return false;
    }
    return _civilitesDUsage.contains(sansAccent) ||
        estMotNeutre(mot) ||
        nomsCommunsSujet.contains(sansAccent) ||
        _motsDUsageDevantAdresse.contains(sansAccent) ||
        _communesDUnMot.contains(normName(mot).replaceAll('-', ' '));
  }

  /// Prénom du fichier INSEE intégré : « Dole Zélie-andré@… ».
  static bool _estPrenomVoisin(String mot) =>
      mot.length > 1 && _prenomsInsee.effectif(mot) > 0;

  static final FirstNameFrequencies _prenomsInsee =
      FirstNameFrequencies.integre();

  static String _sansAccentPourUsage(String mot) => mot
      .replaceAll(RegExp(r'\p{M}', unicode: true), '')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');

  static const Set<String> _civilitesDUsage = {
    'm', 'mm', 'mr', 'mme', 'mlle', 'madame', 'monsieur', 'mademoiselle', //
    'dr', 'docteur', 'pr', 'professeur', 'me', 'maitre',
  };

  /// Étiquettes, fonctions, lieux, sigles et mois vus devant une adresse
  /// (sonde de #1580), absents de [nomsCommunsSujet] parce que plusieurs sont
  /// aussi des patronymes : la preuve d'une personne les fait apprendre.
  static const Set<String> _motsDUsageDevantAdresse = {
    'vu', 'service', 'courriel', 'planning', 'relance', 'urgent', 'rappel', //
    'demande', 'bilan', 'objet', 'courrier', 'compte', 'dossier', 'copie',
    'cadre', 'infirmier', 'infirmiere', 'medecin', 'directeur', 'directrice',
    'secretaire', 'psychologue', 'educateur', 'educatrice', 'chef',
    'responsable', 'referent', 'referente',
    'adresse', 'tel', 'telephone', 'nir', 'nom', 'prenom', 'contact', 'mail',
    'email', 'destinataire', 'expediteur', 'iban', 'rpps', 'cp', 'ipp',
    'finess', 'portable', 'domicile', 'fax', 'nee', 'ne',
    'pharmacie', 'mairie', 'parc', 'tilleuls', 'drh', 'ars', 'cpam', 'admr',
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre',
  };

  /// Communes dont le nom est un seul mot, lues à la première demande.
  static final Set<String> _communesDUnMot = {
    for (final liste in communesParDepartement.values)
      for (final cle in liste.split('\n'))
        if (cle.isNotEmpty && !cle.contains(' ')) cle,
  };

  static Future<List<DetectedEntity>> _detecterAvecOe(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-1035 : un nom à « Œ » relu (P2-973), ou appris ainsi par le dossier,
    // pouvait se poser dans une adresse et la rogner (« 8 rue » en clair). La
    // relecture est additive sur le RÉSULTAT FINAL : la lecture sans elle reste
    // intacte, seuls les caractères qu'elle laisse en clair sont ajoutés.
    final temoin = TemoinOe();
    final tete = await avecTemoinOe(
        temoin,
        () => _detecterSelonTableau(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, budget));
    if (!temoin.appliquee &&
        !(etat.patronymes.any(_porteOe) && _oeEcrit.hasMatch(text))) {
      return tete;
    }
    final avant = await sansRelectureOe(() => _detecterSelonTableau(text, etat,
        detectors, supplementaires, formesVerbales, dateDeReference));
    return _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
  }

  static bool _porteOe(String nom) => nom.contains('œ') || nom.contains('Œ');

  /// Un nom à « Œ » peut aussi se reprendre écrit « Oe ».
  static final RegExp _oeEcrit = RegExp('[Œœ]|[Oo][Ee]');

  /// [patronymes] appris par le dossier, tels que la lecture courante les voit :
  /// sans la relecture « Œ », les noms à « Œ » n'ont pas été appris.
  static Iterable<String> _appris(Set<String> patronymes) {
    final lus =
        relectureOeEteinte ? patronymes.where((p) => !_porteOe(p)) : patronymes;
    // P2-1105 : la lecture sans reprise n'amorce rien avec ces mots.
    return repriseGrammaticaleEteinte
        ? lus.where((p) => !repriseEcartee(p))
        : lus;
  }

  static Future<List<DetectedEntity>> _detecterSelonTableau(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-1011 : la lecture d'un tableau sans recoller ses lignes est additive
    // sur le RÉSULTAT FINAL, comme l'adresse coupée ci-dessous.
    final temoin = _TemoinTableau();
    Future<List<DetectedEntity>> lecture(_BudgetDictes? b) =>
        _detecterAvecAdresses(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, b);
    List<DetectedEntity>? avant;
    try {
      avant = await runZoned(() => lecture(budget),
          zoneValues: {_cleTemoinTableau: temoin});
    } on TableauAmbiguException {
      // Des lignes recollées peuvent faire refuser un tableau cohérent : la
      // lecture ci-dessous tranche, et refuse à son tour s'il ne l'est pas.
      if (!temoin.appliquee) rethrow;
      // P2-1158 : sur la vue recollée, deux rangs sains paraissent un rang trop
      // large. Sans ce refus, cette lecture garde ce qu'elle lisait ; celle qui
      // suit, ligne à ligne, refuse le tableau réellement ambigu.
      try {
        avant = await sansRefusDeRang(() => runZoned(() => lecture(budget),
            zoneValues: {_cleTemoinTableau: temoin}));
      } on TableauAmbiguException {
        // Ambigu aussi sans le refus de rang : la lecture suivante tranche.
      }
    }
    var resultat = avant;
    if (temoin.appliquee) {
      final tete = await runZoned(() => lecture(null),
          zoneValues: {_cleLignesSeparees: true});
      resultat = avant == null
          ? tete
          : _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
    }
    if (!temoin.pied) return resultat!;
    // P2-1641 : ajoute seulement. Un refus de cette lecture-là n'en fait pas
    // un refus nouveau du texte.
    try {
      final pieds = await runZoned(() => lecture(null),
          zoneValues: {_clePiedsSepares: true});
      return _avecEtablissementsAjoutes(text, resultat!, pieds, (e) => e);
    } on TableauAmbiguException {
      return resultat!;
    }
  }

  static Future<List<DetectedEntity>> _detecterAvecAdresses(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-921, reprise (décision 258) : le recollement d'une adresse coupée est
    // additif sur le RÉSULTAT FINAL. S'il a changé la vue, seconde lecture
    // complète sans lui : tout caractère masqué sans la règle reste
    // masqué. Sans adresse coupée, une seule lecture.
    final temoin = TemoinAdressesRecollees();
    final tete = await avecTemoinAdresses(
        temoin,
        () => _detecterAvecColonnes(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, budget));
    if (!temoin.appliquee) return tete;
    final avant = await sansRecollementDAdresses(() => _detecterAvecColonnes(
        text,
        etat,
        detectors,
        supplementaires,
        formesVerbales,
        dateDeReference));
    // Les entités de la lecture sans recollement restent INTACTES (le dossier
    // apprend les mêmes noms) ; seuls les caractères qu'elle laisse en clair
    // sont ajoutés.
    return _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
  }

  static Future<List<DetectedEntity>> _detecterAvecColonnes(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-919, reprise (décision 257) : les colonnes « Patient », « Agent »…
    // sont additives sur le RÉSULTAT FINAL. Si une de leurs cellules a été
    // lue, seconde lecture complète sans elles, puis union : tout caractère
    // masqué sans la règle reste masqué.
    final temoin = TemoinPersonnes();
    Future<List<DetectedEntity>> colonnes(_BudgetDictes? budget) =>
        _detecterColonnes(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, budget,
            temoin: temoin);
    // P2-1045 (décision 286) : même règle pour « Nom_Abonné », un étage
    // au-dessus. La lecture sans ces en-têtes est celle d'avant, colonnes de
    // personnes comprises.
    Future<List<DetectedEntity>> avecSoudees(_BudgetDictes? budget) async {
      final soudees = TemoinPersonnes();
      final tete = await avecTemoinSoudees(soudees, () => colonnes(budget));
      if (!soudees.appliquee) return tete;
      final avant = await sansColonnesSoudees(() => colonnes(null));
      return _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
    }

    // P2-1805 : même règle pour un second en-tête collé sous un tableau.
    Future<List<DetectedEntity>> avecSeconds(_BudgetDictes? budget) async {
      final second = TemoinPersonnes();
      final tete =
          await avecTemoinSecondEntete(second, () => avecSoudees(budget));
      if (!second.appliquee) return tete;
      final avant = await sansSecondEntete(() => avecSoudees(null));
      return _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
    }

    // P2-1749 : même règle pour un tableau repris après une ligne vide. Ce que
    // la reprise ajoute n'est jamais appris : un mot ordinaire pris pour une
    // rangée ne doit pas être masqué dans tout le dossier.
    Future<List<DetectedEntity>> avecColonnes() async {
      final reprise = TemoinPersonnes();
      final tete = await avecTemoinReprise(reprise, () => avecSeconds(budget));
      if (!reprise.appliquee) return tete;
      final avant = await sansReprise(() => avecSeconds(null));
      final complet = _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
      final lues = Set<DetectedEntity>.identity()..addAll(avant);
      for (final ajout in complet) {
        if (!lues.contains(ajout)) _ajoutsCentraux[ajout] = true;
      }
      return complet;
    }

    // P2-960 (reprise, décision 278) : un patronyme appris derrière une
    // liaison (« Tymea LE MALVAUX ») COMPLÈTE la lecture de la pièce, il ne la
    // remplace jamais. Amorcé seul, il faisait lire « Malvaux » dans « Solène
    // J. Malvaux » et le prénom repartait en clair. D'où deux lectures : sans
    // ces noms (entités intactes), puis avec, qui n'ajoute que des caractères.
    final sans = await avecColonnes();
    final minuscules = text.toLowerCase();
    if (!etat.patronymes.any((p) =>
        p.startsWith(_marqueLiaison) && minuscules.contains(p.substring(1)))) {
      return sans;
    }
    final avec = await runZoned(avecColonnes, zoneValues: {_cleLiaisons: true});
    return _avecEtablissementsAjoutes(text, sans, avec, (e) => e);
  }

  static Future<List<DetectedEntity>> _detecterColonnes(
    String text,
    _Etat etat,
    List<Detector>? detectors,
    List<Detector> supplementaires,
    Set<String> formesVerbales,
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget, {
    required TemoinPersonnes temoin,
  }) async {
    final tete = await avecTemoinPersonnes(
        temoin,
        () => _detecterUneFois(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference, budget));
    if (!temoin.appliquee) return tete;
    final avant = await sansColonnesDePersonnes(() => _detecterUneFois(text,
        etat, detectors, supplementaires, formesVerbales, dateDeReference));
    // Les entités de la lecture sans la règle restent INTACTES, comme pour
    // l'adresse coupée : une cellule plus large leur ôtait leur forme, et le
    // dossier n'apprenait plus un nom qu'il masquait dans les pièces suivantes.
    return _avecEtablissementsAjoutes(text, avant, tete, (e) => e);
  }

  static Future<List<DetectedEntity>> _detecterUneFois(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
    _BudgetDictes? budget,
  ]) async {
    // P2-737 : l'extension d'un nom d'un mot (spec P2-735) se calcule sur le
    // RÉSULTAT FINAL, additive par construction. Aucun contexte n'est actif :
    // la liste rendue est celle de `main`, sans copie.
    final entites = extensionNomAdditive(
      text,
      // P2-794 : un seul budget de nombres dictés pour toutes les relectures.
      await runZoned(
          () => _detecterAvantExtension(text, etat, detectors, supplementaires,
              formesVerbales, dateDeReference),
          zoneValues: {_cleBudgetDictes: budget ?? _BudgetDictes()}),
    );
    if (detectors != null) return entites;
    // P2-776 : un e-mail dicté ne complète que ce qui reste en clair. Les noms
    // déjà trouvés dans l'adresse gardent leur entité : les absorber ferait
    // oublier au dossier un patronyme qu'il masque dans les pièces suivantes.
    final avecEmails = _avecEtablissementsAjoutes(
        text, entites, _emailsDictes(text), (e) => e);
    // P2-818 : un zéro de tête perdu sous un en-tête « Téléphone » ou « FINESS »
    // se lit sur le texte d'origine, jamais sur la vue de détection : la vue
    // soude deux lignes dont l'une finit et l'autre commence par un chiffre
    // (une coupure de nombre), ce qui défait les colonnes d'un tableau. Même
    // règle additive : seuls les caractères que rien ne masque sont ajoutés.
    final avecZero = _avecEtablissementsAjoutes(
        text, avecEmails, const ZeroDeTeteDetector().detect(text), (e) => e);
    // P2-811 : en dernier, les suites dictées que rien n'a reconnues ne
    // complètent elles aussi que ce qui reste en clair.
    final avecSuites = _avecEtablissementsAjoutes(
        text, avecZero, _suitesAbimees(text, avecZero), (e) => e);
    // P2-826 : un téléphone ou une date de naissance lu avec une lettre d'OCR
    // (« O6 39 98 … », « l2/O3/1950 ») se lit sur le texte d'origine et ne
    // complète, lui aussi, que ce qui reste en clair.
    final avecTelephone = _avecEtablissementsAjoutes(text, avecSuites,
        const TelephoneDateOcrDetector().detect(text), (e) => e);
    // P2-837 : un FINESS, un RPPS ou un SIREN à clé juste lu avec une lettre
    // d'OCR et sans libellé, en dernier et additif : jamais d'entité remplacée
    // (règle 1 du § 7 de `agent/specs/P2-824.md`).
    final avecIdentifiants = _avecEtablissementsAjoutes(text, avecTelephone,
        const IdentifiantOcrSansLibelleDetector().detect(text), (e) => e);
    // P2-901 : un patronyme à capitale derrière un métier, sans civilité, lu
    // sur la vue de détection (espaces et tirets unifiés) et, lui aussi,
    // additif.
    final (vue, positions) = _vueDeDetection(text);
    final avecMetiers = _avecEtablissementsAjoutes(
        text,
        avecIdentifiants,
        const MetierPatronymeDetector().detect(vue),
        (e) => _auTexte(e, text, positions));
    // P2-985 : les autres mentions d'un nom lu derrière un métier, dans ce
    // texte ou dans une pièce précédente du dossier, additives elles aussi.
    final avecReprises = _avecEtablissementsAjoutes(
        text,
        avecMetiers,
        MetierPatronymeDetector.mentions(vue, {
          for (final p in _appris(etat.patronymes))
            if (p.startsWith(_marqueMetier)) p.substring(1),
          for (final lu in MetierPatronymeDetector.lecturesApprenables(vue))
            for (final nom in MetierPatronymeDetector.nomsDe(lu))
              if (!repriseEcartee(nom)) nom,
          // P2-1265 : un patronyme seul derrière « que » ou une virgule,
          // devant un verbe de personne, et ses autres mentions.
          for (final lu in const NomDerriereQueDetector().detect(vue))
            for (final nom in MetierPatronymeDetector.nomsDe(lu)) nom,
        }),
        (e) => _auTexte(e, text, positions));
    // P2-1547 : « Lefévre » appris reprend « Lefevre », et l'inverse.
    final sansAccent = _avecEtablissementsAjoutes(text, avecReprises,
        _reprisesSansAccent(vue, etat), (e) => _auTexte(e, text, positions));
    // P2-1001 : un nom derrière un libellé de champ (« Bénéficiaire : X »,
    // `{"patronyme": "X"}`), additif lui aussi. Pas dans [defaultDetectors] :
    // la description du moteur tient tout juste dans ses 200 caractères, un nom
    // de plus la réduirait à un nombre dans le journal d'audit.
    final avecChamps = _avecEtablissementsAjoutes(
        text,
        sansAccent,
        const LibelleChampDetector().detect(vue),
        (e) => _auTexte(e, text, positions));
    // P2-1027 : un nom inconnu derrière un introducteur fort, additif lui aussi.
    final avecIntroducteurs = _avecEtablissementsAjoutes(
        text,
        avecChamps,
        const IntroducteurNomDetector().detect(vue),
        (e) => _auTexte(e, text, positions));
    // P2-1202 : un nom désigné par sa position (`INSERT` SQL, vCard, HL7,
    // FHIR), additif lui aussi. Lu sur le texte d'origine : la vue soude des
    // lignes, ce qui défait un segment HL7.
    final avecPositions = _avecEtablissementsAjoutes(text, avecIntroducteurs,
        const PositionsFixesDetector().detect(text), (e) => e);
    // P2-1548 : « D’X » en capitales, « X » appris par le dossier.
    final avecElisions = _avecEtablissementsAjoutes(text, avecPositions,
        _elisionsEnCapitales(vue, etat), (e) => _auTexte(e, text, positions));
    // P2-879 : les autres mentions d'un patronyme lu dans une paire « Prénom
    // Nom » de l'INSEE, en tout dernier et additives elles aussi.
    final avecPaires = supplementaires
            .any((d) => d is LegacyDetectorAdapter && d.name == 'prenom_insee')
        ? _avecEtablissementsAjoutes(
            text,
            avecElisions,
            _mentionsDesPaires(vue, avecChamps),
            (e) => _auTexte(e, text, positions))
        : avecElisions;
    // P2-1033 : les colonnes « Matricule », « ID client »… d'un tableau, lues
    // sur le texte d'origine et additives. **Après toutes les lectures de
    // noms** (P2-1877) : dans une case « kiné Zorvor 483920 », le patronyme
    // reste un nom, que le dossier apprend ; le reste de la case est
    // l'identifiant.
    return _avecEtablissementsAjoutes(
        text,
        avecPaires,
        [
          for (final c in cellulesDIdentifiants(text))
            DetectedEntity(
              type: EntityType.identifiant,
              start: c.start,
              end: c.end,
              value: text.substring(c.start, c.end),
              confidence: 0.7,
            ),
        ],
        (e) => e);
  }

  /// Ce qui montre qu'une donnée décrit une personne : sans cela, la clé « nom »
  /// désigne aussi un produit ou un article, dont le nom ne doit pas suivre le
  /// dossier.
  static final RegExp _preuveDePersonneDeDonnee = RegExp(
    r'pr[ée]nom|first[_-]?name|given|(?<![A-Z])PID\||BEGIN:VCARD|'
    r'"resourceType"\s*:\s*"(?:Patient|Person|Practitioner|RelatedPerson)"',
    caseSensitive: false,
  );

  /// « odile.compta@ » : abréviations de service, et non un patronyme.
  static const Set<String> _partiesDeService = {
    'compta', 'info', 'infos', 'admin', 'pro', 'perso', 'mail', 'rh', //
  };

  /// « odile.quorvaux@ » : un prénom, un séparateur, le patronyme.
  static final RegExp _partieLocaleDePersonne =
      RegExp(r'^(\p{L}{2,})[._](\p{L}{3,})@', unicode: true);

  /// « "commune": {"nom": "Dole"} », « marie.total@ » : une ville, un jour ou un
  /// libellé ne suit pas le dossier (sonde de #1851).
  static bool _choseDUneDonnee(String nom) =>
      communesGrandes.contains(normName(nom)) ||
      const {
        'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', //
        'dimanche', 'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', //
        'juillet', 'aout', 'septembre', 'octobre', 'novembre', 'decembre', //
        'total', 'garde', 'nuit', 'jour', 'matin', 'soir', 'service', //
      }.contains(normName(nom).toLowerCase());

  /// Patronymes lus dans une donnée ([PositionsFixesDetector], clés de
  /// [LibelleChampDetector]) ou dans une adresse électronique, parmi les
  /// [entites] masquées. Rien d'une clé ni d'un domaine : seule la valeur
  /// masquée, ou la seconde moitié de la partie locale quand la première est un
  /// prénom connu.
  static Set<String> _patronymesDeDonnees(String text, String vue,
      List<int>? positions, List<DetectedEntity> entites) {
    final noms = <String>{};
    final masques = [
      for (final e in entites)
        if (e.type == EntityType.nom) e,
    ];
    void retient(String valeur) {
      for (final m in _motDeCellule.allMatches(valeur)) {
        var nom = m[0]!;
        // Un HL7 écrit en capitales ; la reprise part de la forme ordinaire.
        if (nom == nom.toUpperCase()) {
          nom = nom.toLowerCase().replaceAllMapped(
              RegExp(r"(^|['’-])(\p{L})", unicode: true),
              (p) => '${p[1]}${p[2]!.toUpperCase()}');
        }
        final bas = nom.toLowerCase();
        if (!_objetsDeCellule.contains(bas) &&
            !vocabulaireCourant.contains(bas) &&
            !_choseDUneDonnee(nom) &&
            !_motCourantDeCellule(nom) &&
            !frenchFirstNames.contains(bas) &&
            !estMotNeutre(bas) &&
            !repriseEcartee(nom)) {
          noms.add(nom);
        }
      }
    }

    if (_preuveDePersonneDeDonnee.hasMatch(text)) {
      final lus = [
        ...const PositionsFixesDetector().detect(text),
        for (final e in const LibelleChampDetector().detectDeDonnee(vue))
          _auTexte(e, text, positions),
      ];
      for (final lu in lus) {
        if (masques.any((r) => r.start < lu.end && lu.start < r.end)) {
          retient(lu.value);
        }
      }
    }
    for (final e in entites) {
      if (e.type != EntityType.email) continue;
      final m = _partieLocaleDePersonne.firstMatch(e.value);
      if (m == null) continue;
      final prenom = m[1]!.toLowerCase();
      final nom = m[2]!.toLowerCase();
      if (!_lecteurDePaires.estPrenom(normName(prenom)) ||
          _lecteurDePaires.estPrenom(normName(nom)) ||
          _partiesDeService.contains(nom) ||
          _motsDUsageDevantAdresse.contains(nom) ||
          MetierPatronymeDetector.estOrdinaireDerriereRole(nom)) {
        continue;
      }
      retient('${nom[0].toUpperCase()}${nom.substring(1)}');
    }
    return noms;
  }

  /// Lit les patronymes des paires (voir
  /// [PrenomInseeDetector.patronymeDePaire]).
  static final PrenomInseeDetector _lecteurDePaires =
      PrenomInseeDetector(PrenomsInsee.integre());

  /// Ce qui, devant un mot à capitale sans article, désigne une personne.
  static const String _devantUnePersonne =
      r'(?:(?<![\wÀ-ÿ])(?:[Vv]u|[Vv]ue|[Rr]evu|[Rr]evue|[Aa]vec|[Cc]hez|'
      r'[Pp]our|[Pp]ar|[Dd]e|[Àà]|[Aa]ppeler|[Rr]appeler|[Cc]ontacter|'
      r'[Pp]révenir|[Ii]nformer|[Ff]amille|[Dd]it)[ \t\u00A0\u202F]+|'
      r"(?<![\wÀ-ÿ])[Dd]['’])";

  /// Verbe qui, derrière un mot à capitale en tête de phrase, en fait un sujet.
  static const String _verbeDePersonne =
      r'(?=[ \t\u00A0\u202F]+(?:va|sera|revient|refuse|demande|dort|'
      r'souhaite|veut|doit|attend|appelle)(?![\wÀ-ÿ]))';

  /// Les mentions, dans [vue], des patronymes établis par les paires
  /// d'[entites] (P2-879).
  ///
  /// Variante étroite, mesurée : chercher ces patronymes partout, comme pour
  /// les paires de la liste écrite, masquait ailleurs 175 fausses paires sur
  /// 200. En français un nom commun prend un article : seule une mention à
  /// capitale **sans article**, derrière un mot qui désigne une personne ou
  /// sujet en tête de phrase, est rattrapée.
  static List<DetectedEntity> _mentionsDesPaires(
      String vue, List<DetectedEntity> entites) {
    final formes = <String>{};
    for (final e in entites) {
      if (e.type != EntityType.nom || e.confidence != 0.6) continue;
      final p =
          _lecteurDePaires.patronymeDePaire(e.value, _motCourantDeCellule);
      if (p == null || repriseEcartee(p)) continue;
      formes
        ..add(p)
        ..add(p.toUpperCase())
        ..add(_enTitre(p));
    }
    if (formes.isEmpty) return const [];
    final noms = formes.map(RegExp.escape).join('|');
    final motif = RegExp('(?:$_devantUnePersonne($noms)(?![\\wÀ-ÿ])'
        '|(?:^|[.!?][ \\t]+|\\n)($noms)$_verbeDePersonne)');
    return [
      for (final m in motif.allMatches(vue))
        if (m.group(1) ?? m.group(2) case final nom?)
          DetectedEntity(
            type: EntityType.nom,
            // Le patronyme ferme le motif : seul lui est masqué.
            start: m.end - nom.length,
            end: m.end,
            value: nom,
            confidence: 0.6,
          ),
    ];
  }

  static String _enTitre(String mot) => mot
      .split('-')
      .map((m) => m.isEmpty ? m : m[0] + m.substring(1).toLowerCase())
      .join('-');

  /// [e], détectée sur la vue, ramenée au texte d'origine : la table garde la
  /// valeur exacte (invariant 3).
  static DetectedEntity _auTexte(
      DetectedEntity e, String text, List<int>? positions) {
    if (positions == null) {
      return DetectedEntity(
          type: e.type,
          start: e.start,
          end: e.end,
          value: text.substring(e.start, e.end),
          confidence: e.confidence);
    }
    final debut = positions[e.start];
    var fin = positions[e.end - 1] + 1;
    while (fin < text.length && _estCombinant(text.codeUnitAt(fin))) {
      fin++;
    }
    return DetectedEntity(
        type: e.type,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: e.confidence);
  }

  static Future<List<DetectedEntity>> _detecterAvantExtension(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
  ]) async {
    // Reprise 1 de #1015 (principe 0) : les prénoms de l'INSEE, actifs par
    // défaut, sont additifs sur le RÉSULTAT FINAL. Une paire « 2e prénom +
    // patronyme » qui chevauche la paire de prénoms de main (« Marie Ange
    // Dupuis ») gagnait la résolution et laissait « Marie » en clair. Si le
    // détecteur a trouvé une paire, seconde lecture complète sans lui (main),
    // puis union : tout caractère masqué par main reste masqué, et là où
    // les deux lectures se chevauchent sans se recouvrir, les NOM sont unis.
    final sansInsee = [
      for (final d in supplementaires)
        if (d.name != 'prenom_insee') d
    ];
    if (sansInsee.length == supplementaires.length) {
      return _detecterChaine(text, etat, detectors, supplementaires,
          formesVerbales, dateDeReference);
    }
    final temoin = TemoinPrenomsInsee();
    final tete = await avecTemoinPrenoms(
        temoin,
        () => _detecterChaine(text, etat, detectors, supplementaires,
            formesVerbales, dateDeReference));
    if (!temoin.appliquee) return tete;
    final main = await _detecterChaine(
        text, etat, detectors, sansInsee, formesVerbales, dateDeReference);
    return unionAdditive(main, tete, texteNoms: text);
  }

  static Future<List<DetectedEntity>> _detecterChaine(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
  ]) async {
    Future<List<DetectedEntity>> lecture() async => _nomsApresCiviliteAbregee(
          text,
          await _detecterBase(text, etat, detectors, supplementaires,
              formesVerbales, dateDeReference),
        );
    // 3e reprise de #868 (décision 94) : la prolongation d'un nom à particule
    // multiple (P2-489) est additive sur le RÉSULTAT FINAL. Lecture avec la
    // prolongation (tête) ; si elle a changé un empan, lecture sans elle (main),
    // et union : tout caractère masqué sans la prolongation reste masqué.
    Future<List<DetectedEntity>> avecUnion() async {
      final temoin = TemoinProlongation();
      final tete = await avecTemoin(temoin, lecture);
      if (!temoin.appliquee) return tete;
      return unionAdditive(await sansProlongation(lecture), tete);
    }

    // 1re reprise de #901 (P2-528, décision 49) : la règle « onze mots non
    // absorbés derrière une particule » est additive sur le RÉSULTAT FINAL, au
    // dernier niveau. Derrière trois particules (« DE LA DE PORTABLE »), le
    // refus d'absorber laissait la 3e particule en clair alors que main la
    // masquait. Si la règle a joué, seconde lecture complète sans elle, puis
    // union : tout caractère masqué sans la règle reste masqué.
    Future<List<DetectedEntity>> avecUnion528() async {
      final temoin528 = Temoin528();
      final tete = await avecTemoin528(temoin528, avecUnion);
      if (!temoin528.appliquee) return tete;
      return unionAdditive(await sansRegle528(avecUnion), tete,
          tolere: temoin528.refuses);
    }

    // Reprise de #929 (P2-544) : la prolongation d'un établissement lu en
    // minuscules ou en capitales (« foyer entre loue et doubs ») est additive
    // sur le RÉSULTAT FINAL. L'empan allongé absorbait un prénom ; la
    // résolution des chevauchements gardait l'établissement et abandonnait
    // l'entité `nom`, dont le nom de famille sortait en clair. Si la règle a
    // allongé un empan, seconde lecture complète sans elle (main), puis union :
    // tout caractère masqué sans la règle reste masqué.
    final temoin544 = Temoin544();
    final tete544 = await avecTemoin544(temoin544, avecUnion528);
    if (!temoin544.appliquee) return tete544;
    return unionAdditive(await sansProlongation544(avecUnion528), tete544);
  }

  static Future<List<DetectedEntity>> _detecterBase(
    String text,
    _Etat etat,
    List<Detector>? detectors, [
    List<Detector> supplementaires = const [],
    Set<String> formesVerbales = const {},
    ReferenceDate? dateDeReference,
  ]) async {
    // Dans un dossier, les patronymes établis par les documents précédents
    // amorcent la détection de noms (P2-14) ; des détecteurs fournis par
    // l'appelant ne sont jamais modifiés.
    final (vue, positions) = _vueDeDetection(text);
    // P2-985 : les noms lus derrière un métier n'amorcent pas ces détecteurs
    // (voir `_marqueMetier`).
    final patronymes = {
      for (final p in _appris(etat.patronymes))
        if (p.startsWith(_marqueLiaison))
          // P2-960 : seulement dans la seconde lecture, additive.
          ...[
          if (Zone.current[_cleLiaisons] == true) p.substring(1)
        ] else if (!p.startsWith(_marqueMetier))
          p,
    };
    // P2-845 : un nom sous un en-tête « Nom » établit son patronyme pour les
    // mentions seules qui suivent (les mots courants n'en établissent pas).
    final marqueurs = <String>{};
    final deTableau = detectors == null
        ? patronymesDeTableau(vue,
            ecarte: _motCourantDeCellule, marqueurs: marqueurs)
        : const <String>{};
    // P2-1827 : la liste de l'application vaut aussi sans ses accents.
    final deListe = {
      ...etat.fournis._noms,
      ..._ecrituresSansAccent(vue, etat.fournis._noms),
    };
    // Les noms « déjà masqués » (le sas) gardent leur règle, sous toutes leurs
    // écritures.
    final dejaMasques = {
      ...etat.nomsDejaMasques,
      ..._ecrituresSansAccent(vue, etat.nomsDejaMasques),
    };
    // P2-902 : un marqueur qu'une autre source établit reste un nom.
    marqueurs.removeAll({...deTableau, ...patronymes, ...deListe});
    final base = detectors ??
        (patronymes.isEmpty &&
                etat.fournis.isEmpty &&
                formesVerbales.isEmpty &&
                deTableau.isEmpty &&
                marqueurs.isEmpty
            ? defaultDetectors
            : _sansMarqueursSeuls(
                _detecteursAvecPatronymes(
                    {...patronymes, ...deTableau, ...marqueurs},
                    deListe,
                    formesVerbales,
                    // P2-902 : un objet d'une cellule (« Gants ») n'est pas
                    // rattrapé en minuscules ; il le reste avec sa capitale.
                    {
                      ...patronymes,
                      ...marqueurs,
                      ...deTableau.where((m) => !_objetsDeCellule.contains(m)),
                    },
                    {
                      // Un prénom qui s'écrit aussi comme un sigle clinique
                      // (« Eva ») n'amorce pas : « EVA 6/10 » reste lisible.
                      for (final n in deListe.difference(dejaMasques))
                        if (!NameDetector.estSigleExclu(n.toUpperCase())) n,
                    }),
                marqueurs));
    // P2-475 : sans date, la liste reste celle de `base`, inchangée.
    final reference =
        detectors == null ? dateDeReference ?? _dateDuDossier(etat) : null;
    final dates = reference == null ? base : _detecteursDates(base, reference);
    // P2-1129 : la façade relit le même texte sous plusieurs réglages ; ce
    // qu'un détecteur d'Écluse a déjà lu dans cet appel est repris. Jamais avec
    // les détecteurs de l'application, ni pour les noms (leur propre mémoire).
    final engine = EcluseEngine(detectors != null
        ? [...dates, ...supplementaires]
        : [
            for (final d in [...dates, ...supplementaires])
              d.name == 'nom' ? d : _Memorise(d),
          ]);
    final entites = (await engine.run(vue)).entities;
    // Les positions et la valeur sont ramenées au texte d'origine : le texte
    // n'est jamais réécrit, la table garde la valeur exacte (invariant 3).
    // Ramène une entité de la vue au texte d'origine.
    DetectedEntity ramener(DetectedEntity e) {
      final debut = positions == null ? e.start : positions[e.start];
      var fin = positions == null ? e.end : positions[e.end - 1] + 1;
      // Les diacritiques qui suivent la dernière lettre en font partie.
      while (fin < text.length && _estCombinant(text.codeUnitAt(fin))) {
        fin++;
      }
      final ramenee = DetectedEntity(
        type: e.type,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: e.confidence,
        tier: e.tier,
        provenance: e.provenance,
      );
      return e.type == EntityType.etablissement
          ? EtablissementDetector.arreteAvantLaSaisie(text, ramenee)
          : ramenee;
    }

    // P2-462 (reprise 4/5) : la lecture d'établissement ajoutée est unie au
    // RÉSULTAT FINAL de `main` (après dictées, clés invalides, OCR, NIR à clé
    // fausse), jamais avant : unie plus tôt, elle gagnait un chevauchement
    // contre un identifiant relu plus tard (« CMP Les Tilleuls NIR I 85… »).
    // P2-1089 : la vue retire un « _ » final comme une marque Markdown
    // ([_decorations]) ; une clé à longueur fixe n'a alors plus sa longueur.
    // Les secrets qui finissent par « _ » ou « - » sont donc aussi lus sur le
    // texte d'origine. Lecture ajoutée : la retirer de la normalisation aurait
    // défait la lecture d'une clé en italique (`_clé_`).
    // Seules les clés reconnues à leur préfixe (confiance ≥ 0,9) sont gardées :
    // derrière un libellé, « mot de passe _provisoire_ » serait pris pour un
    // secret, et un secret n'est jamais restitué (sonde de #1671).
    final secretsBruts = detectors != null || identical(vue, text)
        ? const <DetectedEntity>[]
        : [
            for (final e in await const SecretDetector()
                .detect(NormalizedText.identity(text)))
              if (e.confidence >= 0.9 &&
                  (e.value.endsWith('_') || e.value.endsWith('-')))
                e,
          ];
    final secretsEnCode = detectors != null
        ? const <DetectedEntity>[]
        : await _secretsEnCode(text);
    List<DetectedEntity> finale(List<DetectedEntity> principale) => detectors ==
            null
        ? _avecSecretsEnCode(
            text,
            _avecEtablissementsAjoutes(
                text,
                secretsBruts.isEmpty
                    ? principale
                    : resolveOverlaps([...principale, ...secretsBruts]),
                const EtablissementDetector(lectureAjoutee: true).detect(vue),
                ramener),
            secretsEnCode)
        : principale;

    final surLeTexte =
        identical(vue, text) ? entites : [for (final e in entites) ramener(e)];
    // P2-267 : identifiants dictés en toutes lettres, lus dans une seconde
    // vue (jamais à la place de la première) ; rien à faire, et rien de
    // changé, sans suite de mots-nombres.
    final dictees = await _detecterNombresDictes(text, (vue) async {
      final ents = (await engine.run(vue)).entities;
      final cle = const IdentifiantCleInvalideDetector().detect(vue);
      final fausse = const NirCleInvalideDetector().detect(vue);
      if (cle.isEmpty && fausse.isEmpty) return ents;
      return _avecCleInvalide(resolveOverlaps([...ents, ...fausse]), cle);
    },
        budget: Zone.current[_cleBudgetDictes] as _BudgetDictes,
        // P2-790 : jamais avec les détecteurs de l'application, dont Écluse ne
        // sait pas quels types ils produisent.
        filtre: detectors == null
            ? _filtreLectures([...dates, ...supplementaires])
            : null);
    final surLeTexteEtDictees = dictees.isEmpty
        ? surLeTexte
        : resolveOverlaps([
            ..._etablissementsRognesParDictees(surLeTexte, dictees, text),
            ...dictees
          ]);
    // P2-188 : identifiant à clé invalide annoncé par un libellé fort, sur
    // [text] directement — jamais sur [vue] (voir le commentaire de
    // `defaultDetectors`).
    // P2-268 : identifiants lus avec des lettres d'OCR (« O » pour 0, « l » pour
    // 1), relus pour être validés ; texte d'origine, jamais la vue.
    final cleInvalide = [
      ...const IdentifiantCleInvalideDetector().detect(text),
      ...const IdentifiantOcrDetector().detect(text),
    ];
    // P2-258 : NIR à clé fausse sans libellé, lui aussi sur [text] (la vue
    // neutralise la « clé » nommée à part de P2-42, qui doit rester intacte).
    final nirCleFausseTexte = const NirCleInvalideDetector().detect(text);
    // P2-263 : le même NIR à clé fausse coupé par une fin de ligne ou écrit en
    // chiffres pleine chasse, lu sur la vue de détection (P2-29). Ne sont gardées
    // que les détections dont l'étendue d'origine contient cette fin de ligne ou
    // ces chiffres : une coupure ordinaire reste jugée par la règle stricte sur le
    // texte (RPPS suivi d'un nombre : jamais un NIR, P2-174), et la clé nommée à
    // part (P2-42, « … clé 39 ») reste intacte, la vue effaçant le mot « clé ».
    final nirCleFausse = identical(vue, text)
        ? nirCleFausseTexte
        : [
            ...nirCleFausseTexte,
            for (final e in const NirCleInvalideDetector(coupuresLibres: true)
                .detect(vue))
              if (_coupureOuPleineChasse(ramener(e).value) &&
                  !_cleNommeeDansLaValeur.hasMatch(ramener(e).value))
                ramener(e),
          ];
    if (nirCleFausse.isNotEmpty) {
      return finale(_avecCleInvalide(
          resolveOverlaps([...surLeTexteEtDictees, ...nirCleFausse]),
          cleInvalide));
    }
    return finale(_avecCleInvalide(surLeTexteEtDictees, cleInvalide));
  }

  /// P2-462 (reprise 3/5, règle additive par construction, arbitrage du pilote
  /// sur la sonde #824) : lecture finale = UNION de la lecture de `main` et de
  /// la lecture d'établissement ajoutée par P2-462
  /// (`EtablissementDetector(lectureAjoutee: true)`).
  ///
  /// [base] est la sortie du moteur avec la lecture de `main` (état de dossier
  /// compris : les détecteurs sont ceux de la session). Chaque établissement
  /// ajouté est réduit à ce que [base] ne couvre pas : un caractère déjà masqué
  /// (par n'importe quel détecteur) garde son entité, son type et son empan ;
  /// les morceaux restants sont de nouvelles entités, jamais fusionnées avec une
  /// voisine. Un texte sans lecture ajoutée garde exactement la sortie de
  /// `main`. Ne lit que des positions : aucune valeur n'est copiée dans un
  /// message.
  static List<DetectedEntity> _avecEtablissementsAjoutes(
      String vue,
      List<DetectedEntity> base,
      List<DetectedEntity> ajoutsDeLaVue,
      DetectedEntity Function(DetectedEntity) ramener) {
    if (ajoutsDeLaVue.isEmpty) return base;
    // Les ajouts sont lus sur la vue de détection ; ramenés au texte d'origine,
    // ils sont comparés à [base] dans le même repère ([vue] est ici le texte).
    // Triés : voir [finDesAjouts].
    final ajouts = [for (final a in ajoutsDeLaVue) ramener(a)]
      ..sort((a, b) => a.start - b.start);
    // Empans couverts, triés et fusionnés pour le seul calcul (les entités de
    // [base] ne sont pas modifiées).
    final couverts = <(int, int)>[];
    final tries = [...base]..sort((a, b) => a.start - b.start);
    for (final e in tries) {
      if (couverts.isNotEmpty && e.start <= couverts.last.$2) {
        if (e.end > couverts.last.$2) {
          couverts[couverts.length - 1] = (couverts.last.$1, e.end);
        }
      } else {
        couverts.add((e.start, e.end));
      }
    }
    final ajoutes = <DetectedEntity>[];
    // P2-820 : les ajouts peuvent se chevaucher ENTRE EUX (un établissement
    // prolongé jusque dans le suivant). Ce qu'un ajout précédent a lu n'est pas
    // repris : sinon le même passage sortait deux fois et l'application du
    // masquage levait une `RangeError`. L'union des caractères masqués ne
    // change pas.
    var finDesAjouts = 0;
    for (final a in ajouts) {
      var curseur = a.start > finDesAjouts ? a.start : finDesAjouts;
      if (a.end > finDesAjouts) finDesAjouts = a.end;
      void garder(int debut, int fin) {
        var d = debut;
        var f = fin;
        while (d < f && vue[d].trim().isEmpty) {
          d++;
        }
        while (f > d && vue[f - 1].trim().isEmpty) {
          f--;
        }
        if (d >= f || !_aUneLettreOuUnChiffre.hasMatch(vue.substring(d, f))) {
          return;
        }
        ajoutes.add(DetectedEntity(
          type: a.type,
          start: d,
          end: f,
          value: vue.substring(d, f),
          confidence: a.confidence,
          tier: DetectorTier.pattern,
          provenance: a.provenance,
        ));
      }

      for (final (debut, fin) in couverts) {
        if (fin <= curseur) continue;
        if (debut >= a.end) break;
        if (debut > curseur) garder(curseur, debut);
        if (fin > curseur) curseur = fin;
      }
      if (curseur < a.end) garder(curseur, a.end);
    }
    return ajoutes.isEmpty
        ? base
        : ([...base, ...ajoutes]..sort((a, b) => a.start - b.start));
  }

  static final RegExp _codePostalEnTete = RegExp(r'^\d{5}(?!\d)');

  static final RegExp _aUneLettreOuUnChiffre =
      RegExp(r'[\p{L}\p{N}]', unicode: true);

  /// P2-271 : un nom d'établissement qui chevauche un identifiant **dicté**
  /// validé (seconde vue de P2-267) est rogné autour de lui. Sans cela, le nom
  /// d'établissement, plus long (« établissement ch de metz finess » avale les
  /// premiers mots-nombres du numéro), l'emportait au tri des chevauchements et
  /// laissait la fin du FINESS dicté en clair (6 à 9 sur 129 selon la variante).
  /// Les deux étendues sont gardées : l'établissement avant (et après) le
  /// numéro, le numéro en entier. Sans identifiant dicté, cette fonction n'est
  /// jamais appelée : le texte sans mot-nombre garde exactement son résultat.
  static List<DetectedEntity> _etablissementsRognesParDictees(
    List<DetectedEntity> base,
    List<DetectedEntity> dictees,
    String text,
  ) {
    final sortie = <DetectedEntity>[];
    for (final e in base) {
      if (e.type != EntityType.etablissement) {
        sortie.add(e);
        continue;
      }
      var segments = <(int, int)>[(e.start, e.end)];
      var touche = false;
      for (final d in dictees) {
        if (d.start >= e.end || d.end <= e.start) continue;
        touche = true;
        segments = [
          for (final (a, b) in segments) ...[
            if (a < d.start) (a, b < d.start ? b : d.start),
            if (b > d.end) (a > d.end ? a : d.end, b),
          ],
        ];
      }
      if (!touche) {
        sortie.add(e);
        continue;
      }
      for (var (a, b) in segments) {
        while (a < b && text[a].trim().isEmpty) {
          a++;
        }
        while (b > a && text[b - 1].trim().isEmpty) {
          b--;
        }
        if (a >= b) continue;
        sortie.add(DetectedEntity(
          type: e.type,
          start: a,
          end: b,
          value: text.substring(a, b),
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        ));
      }
    }
    return sortie;
  }

  static List<DetectedEntity> _avecCleInvalide(
      List<DetectedEntity> surLeTexte, List<DetectedEntity> cleInvalide) {
    if (cleInvalide.isEmpty) return surLeTexte;
    // P2-199 : le libellé fort est une preuve plus forte que l'heuristique
    // d'adresse « cinq chiffres + mot ». Sur « ADELI 209l73939 noté », elle
    // lisait « 73939 noté » comme une adresse, de confiance plus haute que
    // 0,3, et `resolveOverlaps` gardait l'adresse en laissant « 209l » en
    // clair. Une lecture « code postal + mot » qui **commence dans** un
    // identifiant annoncé est une lecture de ses chiffres : écartée. Toute autre
    // adresse garde ce qui précède et ce qui suit l'identifiant (P2-913 :
    // « RPPS … 4 avenue de la Gare » perdait l'adresse entière).
    // Coût en n log m (jamais n x m) : début des candidats triés + plus
    // grande fin vue jusque-là, dichotomie sur le début.
    final candidats = [...cleInvalide]..sort((a, b) => a.start - b.start);
    final finMax = <int>[];
    var plusGrande = 0;
    for (final c in candidats) {
      if (c.end > plusGrande) plusGrande = c.end;
      finMax.add(plusGrande);
    }
    // Les restes d'une adresse autour des identifiants qu'elle chevauche ;
    // l'adresse elle-même si elle n'en chevauche aucun.
    Iterable<DetectedEntity> autour(DetectedEntity e) sync* {
      var bas = 0;
      var haut = candidats.length;
      while (bas < haut) {
        final milieu = (bas + haut) >> 1;
        if (candidats[milieu].start < e.end) {
          bas = milieu + 1;
        } else {
          haut = milieu;
        }
      }
      final touchants = <DetectedEntity>[];
      for (var i = bas - 1; i >= 0 && finMax[i] > e.start; i--) {
        if (candidats[i].end > e.start) touchants.add(candidats[i]);
      }
      if (touchants.isEmpty) {
        yield e;
        return;
      }
      if (e.value.length != e.end - e.start ||
          (touchants.any((c) => c.start <= e.start) &&
              _codePostalEnTete.hasMatch(e.value))) {
        return;
      }
      var curseur = e.start;
      DetectedEntity? reste(int debut, int fin) {
        if (debut >= fin) return null;
        final brut = e.value.substring(debut - e.start, fin - e.start);
        final valeur = brut.trim();
        if (!_aUneLettreOuUnChiffre.hasMatch(valeur)) return null;
        final d = debut + brut.indexOf(valeur);
        return DetectedEntity(
          type: e.type,
          start: d,
          end: d + valeur.length,
          value: valeur,
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        );
      }

      for (final c in touchants.reversed) {
        final r = reste(curseur, c.start);
        if (r != null) yield r;
        if (c.end > curseur) curseur = c.end;
      }
      final r = reste(curseur, e.end);
      if (r != null) yield r;
    }

    return resolveOverlaps([
      for (final e in surLeTexte)
        if (e.type != EntityType.adresse) e else ...autour(e),
      for (final e in cleInvalide)
        DetectedEntity(
          type: e.type,
          start: e.start,
          end: e.end,
          value: e.value,
          confidence: e.confidence,
          tier: DetectorTier.pattern,
          provenance: e.provenance,
        ),
    ]);
  }

  static final RegExp _cellule = RegExp(r'[^\t]+');

  /// P2-1870 : [entites] où les cellules d'un même nom sont rendues à la
  /// mention entière, quand elles y sont toutes. Un appelant qui retient les
  /// patronymes sur une mention complète (le sas de la démo) la lirait sinon
  /// mot par mot, et ne retiendrait rien de « Prénom→Nom » : le nom repartirait
  /// en clair au message suivant.
  static List<DetectedEntity> mentionsEntieres(List<DetectedEntity> entites) =>
      _reunit(entites);

  /// Cellule posée → nom entier et nombre de ses cellules, pour [_reunit].
  static final Expando<(DetectedEntity, int)> _entierDe = Expando();

  /// P2-1831 : un nom qui franchit une tabulation devient un empan par cellule,
  /// sans quoi la rangée envoyée au modèle perd une cellule. Seuls la
  /// tabulation et les blancs qui la touchent redeviennent lisibles.
  static List<DetectedEntity> _parCellule(List<DetectedEntity> entites) => [
        for (final e in entites)
          if (e.type != EntityType.nom || !e.value.contains('\t'))
            e
          else
            ..._cellulesDe(e),
      ];

  static List<DetectedEntity> _cellulesDe(DetectedEntity e) {
    final parts = [
      for (final m in _cellule.allMatches(e.value))
        if (m[0]!.trim() case final valeur when valeur.isNotEmpty)
          DetectedEntity(
            type: e.type,
            start: e.start + m.start + m[0]!.indexOf(valeur),
            end: e.start + m.start + m[0]!.indexOf(valeur) + valeur.length,
            value: valeur,
            confidence: e.confidence,
            tier: e.tier,
            provenance: e.provenance,
          ),
    ];
    for (final part in parts) {
      _entierDe[part] = (e, parts.length);
      // Ce qui n'est pas appris en entier ne l'est pas non plus par cellule.
      if (_ajoutsCentraux[e] ?? false) _ajoutsCentraux[part] = true;
    }
    return parts;
  }

  /// Rend à [_appliquer] le nom entier quand toutes ses cellules sont gardées
  /// par l'aperçu : le dossier apprend alors le patronyme de la paire, comme
  /// par [redact]. Une cellule refusée laisse les autres telles quelles.
  static List<DetectedEntity> _reunit(List<DetectedEntity> entites) {
    final presentes = <DetectedEntity, int>{};
    for (final e in entites) {
      final entier = _entierDe[e]?.$1;
      if (entier != null) presentes[entier] = (presentes[entier] ?? 0) + 1;
    }
    final sortie = <DetectedEntity>[];
    final rendus = <DetectedEntity>{};
    for (final e in entites) {
      final lien = _entierDe[e];
      if (lien == null || presentes[lien.$1] != lien.$2) {
        sortie.add(e);
      } else if (rendus.add(lien.$1)) {
        sortie.add(lien.$1);
      }
    }
    return sortie;
  }

  static Future<RedactResult> _redact(
    String text,
    _Etat etat,
    _Options options,
    ReferenceDate? dateDeReference,
    Set<FamilleEtendue> familles,
  ) async {
    final resolved = _etendues(
        text,
        // P2-1082 : une mémoire des lectures par appel, vidée avec lui.
        await avecMemoire(() => _detecter(text, etat, options.detectors,
            options.supplementaires, options.formesVerbales, dateDeReference)),
        familles);

    final secretCount =
        resolved.where((e) => e.type == EntityType.secret).length;
    final journal = options.journal;
    final moteur = journal == null
        ? ''
        : descriptionMoteur(options.supplementaires.isEmpty
            ? options.detectors
            : [
                ...options.detectors ?? defaultDetectors,
                ...options.supplementaires
              ]);
    if (options.refuseSecrets && secretCount > 0) {
      await journal?.enregistrerRefusSecrets(
          moteur: moteur, nombre: secretCount);
      throw SecretsRefusedException(secretCount);
    }
    // Le journal est écrit avant l'application, qui seule modifie l'état du
    // dossier : si l'écriture échoue, rien n'est masqué ni attribué. Les
    // comptes sont ceux des entités détectées, secrets compris.
    await journal?.enregistrerMasquage(
        moteur: moteur, comptes: AuditChain.countsOf(_parCellule(resolved)));
    return _appliquer(
        text, resolved, etat, options.restoreSecrets, options.riskReference,
        dateDeReference: dateDeReference);
  }

  /// P2-1195 : vrai si le dernier texte relu pour numéroter les jetons est
  /// encore retenu. Rend un booléen, jamais le texte.
  static bool get retientDuTextePourTest =>
      _texteExamine != null || _zoneExaminee.isNotEmpty;

  /// Masque [resolved] (entités triées, sans chevauchement) dans [text] et
  /// met à jour [etat]. Seule étape qui modifie l'état : [_redact] et
  /// l'aperçu (`Apercu.applique`) passent par ici, pour que « tout accepté »
  /// reste identique à [redact].
  static RedactResult _appliquer(
    String text,
    List<DetectedEntity> resolved,
    _Etat etat,
    bool restoreSecrets,
    EcluseReference? riskReference, {
    ReferenceDate? dateDeReference,
  }) {
    try {
      // La date du dossier vaut aussi pour l'aperçu, qui ne passe que l'état.
      return _appliquerEtRetenir(text, resolved, etat, restoreSecrets,
          riskReference, dateDeReference ?? _dateDuDossier(etat));
    } finally {
      // P2-1195 : la numérotation des jetons garde le dernier texte relu, ici
      // toutes les valeurs masquées en clair : rien ne reste après l'appel.
      _texteExamine = null;
      _zoneExaminee = '';
    }
  }

  static RedactResult _appliquerEtRetenir(
    String text,
    List<DetectedEntity> resolved,
    _Etat etat,
    bool restoreSecrets,
    EcluseReference? riskReference,
    ReferenceDate? dateDeReference,
  ) {
    _verifieMargeDeNumerotation(resolved, etat);
    final secretCount =
        resolved.where((e) => e.type == EntityType.secret).length;
    // Identifiant à clé invalide masqué quand même, grâce au libellé fort
    // qui l'annonce (P2-188) : confiance 0.3, unique à
    // `IdentifiantCleInvalideDetector` et, pour l'IBAN de forme française à
    // clé invalide sans libellé, à `IbanCleInvalideDetector` (P2-252).
    final cleInvalideCount = resolved
            .where((e) =>
                (e.type == EntityType.nir ||
                    e.type == EntityType.iban ||
                    e.type == EntityType.carteBancaire ||
                    e.type == EntityType.rpps ||
                    e.type == EntityType.adeli ||
                    // FINESS à clé fausse sous son libellé (P2-1799).
                    e.type == EntityType.finess ||
                    // SIRET nommé à clé de Luhn fausse (P2-259), TVA
                    // intracommunautaire à clé fausse derrière son libellé
                    // (P2-260).
                    e.type == EntityType.siren) &&
                e.confidence == 0.3 &&
                e.provenance != Provenance.lectureOcr)
            .length +
        // ADELI à clé fausse derrière son libellé (P2-204) : masqué par
        // `AdeliDetector` à confiance 0,6 (inchangée, `LIMITES.md` § 2), donc
        // hors du compte ci-dessus. Le message ne porte jamais la valeur.
        resolved.where(_adeliCleFausse).length;

    // Identifiants relus après des lettres d'OCR (P2-268) : masqués à confiance
    // 0,3, avertissement distinct, jamais la valeur dans le message.
    final ocrCount =
        resolved.where((e) => e.provenance == Provenance.lectureOcr).length;

    // Jetons déjà attribués dans le dossier qui figurent en clair dans ce
    // texte : ils seront remplacés à la restauration (relevé avant tout
    // changement d'état).
    // Le passage d'un jeton attribué dans la valeur d'une entité (un littéral
    // dans une adresse) reste dans la valeur masquée : seul celui-là est encore
    // en clair dans la table. Les autres sont protégés plus bas (P2-400).
    etat.zoneValeurs = [for (final e in resolved) e.value].join('\n');
    // Le texte d'abord, les valeurs ensuite : `_zoneCrochets` ne garde que le
    // dernier texte examiné, et `_freshToken` relit celui des valeurs.
    final segmentsDuTexte = _zoneCrochets(text);
    etat.zoneEntree = '$segmentsDuTexte\n${_zoneCrochets(etat.zoneValeurs)}';
    final litteraux = etat.jetonsLitteraux(etat.zoneValeurs);
    final protegesDuTexte = _litterauxHorsEntites(text, resolved);
    final docId = etat.documents++;
    // Sans casse ordinaire, les noms viennent de `NomMinusculesDetector`, qui
    // a ses propres confiances (P2-144).
    final sansCasse = casseDuTexte(text) != CasseTexte.ordinaire;
    // P2-1034 : les noms passés sous une adresse accentuée s'apprennent comme
    // les autres.
    final sousCourriel = [
      for (final e in resolved) ...?_nomsSousCourriel[e],
    ];
    final aApprendre = [
      ...resolved,
      ...sousCourriel,
      for (final e in resolved) ...?_nomsAussiAppris[e],
    ];
    for (final entity in aApprendre) {
      if (entity.type != EntityType.nom) continue;
      if (_ajoutsCentraux[entity] ?? false) continue;
      // En capitales, `NameDetector` peut aussi avoir rendu la mention.
      // N7 (P2-737) : le patronyme se lit sur la valeur d'avant l'extension.
      final valeur = valeurPourEtat(entity);
      final patronyme = (sansCasse
              ? NomMinusculesDetector.patronymeEtabli(valeur, entity.confidence)
              : null) ??
          NameDetector.patronymeEtabli(valeur, entity.confidence);
      if (patronyme != null) {
        // P2-1044 : « Service Dupré-andré@… » : la lecture sous l'adresse prend
        // « Service » pour le patronyme.
        if (!(sousCourriel.contains(entity) &&
            _motDUsageSousCourriel(
                // Le titre (« Dr ») peut rester hors de la valeur.
                '${text.substring(entity.start > 24 ? entity.start - 24 : 0, entity.start)}$valeur',
                patronyme))) {
          etat.patronymes.add(patronyme.toLowerCase());
        }
      } else if (NameDetector.patronymeDeVoie(
              text, entity.start, entity.end, entity.value)
          case final nom?) {
        // P2-1106 : « Nom : X », « Sa fille X », « née X », signature. Marqué :
        // repris tel quel, avec sa capitale seulement.
        etat.patronymes.add('$_marqueMetier$nom');
      }
      // P2-1548 : « Julie de X » établit « X », comme « M. de X ».
      if (_nomApresPrenomEtDe(valeur) case final nom?) {
        etat.patronymes.add(nom);
      }
      // P2-1183 : « M. X EST LÀ. » : X seul, tel quel.
      if (NameDetector.patronymeDevantSuite(valeur, entity.confidence)
          case final nom?) {
        etat.patronymes.add('$_marqueMetier$nom');
      }
      // P2-1131 : chaque moitié d'un nom double est reprise dans la pièce
      // suivante, telle quelle, avec sa capitale seulement.
      for (final partie
          in NameDetector.partiesDeNomDouble(valeur, entity.confidence)) {
        etat.patronymes.add('$_marqueMetier$partie');
      }
      if (patronyme == null &&
          (entity.confidence == 0.6 || entity.confidence == 0.9)) {
        // P2-960 : « Tymea LE MALVAUX », « Tymea de MALVAUX » n'établissaient
        // rien, et « Vu Malvaux lundi. » partait en clair dans la pièce
        // suivante. Marqué à part : voir [_detecterAvecColonnes].
        // P2-1040 : le patronyme de « Prénom I. Nom » est marqué de même.
        final lie = PrenomInseeDetector.patronymeALiaison(
                NameDetector.sansCivilite(valeur)) ??
            NameDetector.patronymeCentral(valeur, entity.confidence);
        if (lie != null) {
          etat.patronymes.add('$_marqueLiaison${lie.toLowerCase()}');
        }
      }
    }
    // P2-1048 : un nom à particule étrangère est établi pour la pièce suivante,
    // s'il est bien masqué ici. Marqué comme les autres noms à liaison.
    final (vueLiee, positionsLiees) = _vueDeDetection(text);
    for (final lu in [
      ...PrenomInseeDetector.patronymesAParticuleEtrangere(vueLiee),
      // P2-1142 : « J. von Nom », sans prénom.
      ...PrenomInseeDetector.patronymesAInitialeParticule(vueLiee)
          .where((lu) => !_motCourantDeCellule(lu.nom)),
    ]) {
      final e = _auTexte(
          DetectedEntity(
            type: EntityType.nom,
            start: lu.start,
            end: lu.end,
            value: lu.nom,
            confidence: 0.6,
          ),
          text,
          positionsLiees);
      if (aApprendre.any((r) =>
          r.type == EntityType.nom && r.start < e.end && e.start < r.end)) {
        etat.patronymes.add('$_marqueLiaison${lu.nom.toLowerCase()}');
      }
    }
    // P2-985 : un nom lu derrière un métier seul est établi lui aussi, s'il est
    // bien masqué ici (l'aperçu a pu le refuser).
    final (vue, positions) = _vueDeDetection(text);
    for (final lu in [
      ...MetierPatronymeDetector.lecturesApprenables(vue),
      ...const NomDerriereQueDetector().detect(vue),
    ]) {
      final e = _auTexte(lu, text, positions);
      if (aApprendre.any((r) =>
          r.type == EntityType.nom && r.start < e.end && e.start < r.end)) {
        etat.patronymes.addAll([
          for (final nom in MetierPatronymeDetector.nomsDe(lu))
            '$_marqueMetier$nom',
        ]);
      }
    }
    // P2-1242 : un nom lu dans une colonne « Nom » n'était repris que dans le
    // même texte ; dans la pièce suivante, « Vu Malvaux ce matin. » partait en
    // clair. Repris seul, tel quel, s'il est bien masqué ici.
    // Sans la reprise après une ligne vide (P2-1749) : rien de ce qu'elle lit
    // n'est appris.
    final deTableau = sansReprise(() =>
        patronymesDeTableau(vue, ecarte: _motCourantDeCellule, marqueurs: {}));
    if (deTableau.isNotEmpty) {
      for (final e in aApprendre) {
        if (e.type != EntityType.nom) continue;
        for (final m in _motDeCellule.allMatches(e.value)) {
          final nom = m[0]!;
          final bas = nom.toLowerCase();
          if (deTableau.contains(bas) &&
              !_objetsDeCellule.contains(bas) &&
              !frenchFirstNames.contains(bas) &&
              !estMotNeutre(bas) &&
              !repriseEcartee(nom)) {
            etat.patronymes.add('$_marqueMetier$nom');
          }
        }
      }
    }
    // P2-1253 : un nom masqué dans un JSON, un SQL, un HL7, un FHIR ou une
    // adresse électronique partait en clair dans la pièce suivante. Repris seul,
    // tel quel, s'il est bien masqué ici.
    for (final nom in _patronymesDeDonnees(text, vue, positions, aApprendre)) {
      etat.patronymes.add('$_marqueMetier$nom');
    }
    // P2-1040 : le nom entier « Prénom I. Nom », même quand seul un de ses
    // morceaux a été ajouté.
    for (final lu in _lecteurDePaires.initialeCentrale(vue)) {
      final e = _auTexte(lu, text, positions);
      if (!resolved.any((r) =>
          r.type == EntityType.nom && r.start < e.end && e.start < r.end)) {
        continue;
      }
      final nom = NameDetector.patronymeCentral(e.value, lu.confidence);
      if (nom != null) {
        etat.patronymes.add('$_marqueLiaison${nom.toLowerCase()}');
      }
    }
    final naissances = _jetonsParNaissance(etat);
    // P2-1831 : l'apprentissage ci-dessus lit les noms entiers (le patronyme se
    // déduit de la paire) ; les jetons, eux, se posent cellule par cellule.
    final poses = _parCellule(resolved);
    etat.nomsACheval.addAll([
      for (final e in resolved)
        if (e.type == EntityType.nom && e.value.contains('\t')) e.value,
    ]);
    final utilises = <String>{};
    final buffer = StringBuffer();
    var cursor = 0;

    var suivantLitteral = 0;
    // Les passages protégés et les entités sont disjoints : deux files triées.
    void ecritLitteraux(int jusqua) {
      while (suivantLitteral < protegesDuTexte.length &&
          protegesDuTexte[suivantLitteral].start < jusqua) {
        final l = protegesDuTexte[suivantLitteral++];
        buffer.write(text.substring(cursor, l.start));
        final jeton = _jetonDeLitteral(text.substring(l.start, l.end), etat);
        utilises.add(jeton);
        buffer.write(jeton);
        cursor = l.end;
      }
    }

    for (final entity in poses) {
      ecritLitteraux(entity.start);
      buffer.write(text.substring(cursor, entity.start));
      final String token;
      if (entity.type == EntityType.nom) {
        token = _resolveNomToken(entity, etat, docId, text);
      } else {
        final key = _identityKey(entity);
        var existant = etat.tokenByIdentity[key];
        // P2-1888 : le même jour écrit autrement est une variante du même
        // jeton (`[DATE_NAISSANCE_1.2]`), pour que la restauration rende
        // exactement ce qui était écrit.
        final jour = entity.type == EntityType.dateNaissance
            ? jourEcrit(entity.value)
            : null;
        if (existant == null && jour != null) {
          if (naissances.trouve(jour) case final base?) {
            existant = _jetonDeSurface(base, entity.value, etat);
            etat.tokenByIdentity[key] = existant;
          }
        }
        if (existant == null) {
          existant = _freshToken(
              entity.type, etat.counterByType, etat.zoneValeurs,
              depart: etat.decalage);
          etat.tokenByIdentity[key] = existant;
          etat.attribues.add(existant);
          if (jour != null) {
            naissances.ajoute(jour, _identiteDeDate(existant, entity.value));
          }
        }
        token = existant;
        if (entity.type != EntityType.secret || restoreSecrets) {
          etat.mapping[token] = entity.value;
        }
      }
      utilises.add(token);
      buffer.write(token);
      cursor = entity.end;
    }
    ecritLitteraux(text.length + 1);
    buffer.write(text.substring(cursor));

    final maskedText = buffer.toString();
    return RedactResult(
      maskedText: maskedText,
      mapping: TableDeCorrespondance.depuis({
        for (final token in utilises)
          if (etat.mapping.containsKey(token)) token: etat.mapping[token]!
      }),
      entities: poses,
      warnings: [
        if (secretCount > 0)
          'Un secret a été masqué ($secretCount occurrence'
              '${secretCount > 1 ? 's' : ''}) : pensez à le révoquer s\'il a '
              'déjà été partagé ailleurs.',
        if (cleInvalideCount > 0)
          'identifiant à clé invalide masqué : à vérifier'
              '${cleInvalideCount > 1 ? " ($cleInvalideCount occurrences)" : ""}.',
        if (ocrCount > 0)
          "identifiant lu avec des lettres d'OCR masqué : à vérifier"
              '${ocrCount > 1 ? " ($ocrCount occurrences)" : ""}.',
        ..._avertissementNombreDicte(text, resolved),
        ..._avertissementsSiretTva(text, resolved),
        ..._avertissementsDevantDate(text, resolved),
        ..._avertissementHomonymesEcartes(text, resolved),
        ..._avertissementNomSeul(text, resolved),
        ..._avertissementIbanEcarte(text, resolved),
        ..._avertissementsSuiteAbimee(text, resolved),
        ..._avertissementNirCoupures(text, resolved),
        if (_sansMajuscule(text))
          _avertissementSansMajuscule
        else if (_casseDePhrase(text, resolved))
          _avertissementCasseDePhrase,
        if (protegesDuTexte.isNotEmpty)
          '${protegesDuTexte.length} passage'
              '${protegesDuTexte.length > 1 ? "s" : ""} du texte '
              '${protegesDuTexte.length > 1 ? "ont" : "a"} la forme d\'un '
              'jeton : masqué${protegesDuTexte.length > 1 ? "s" : ""} par '
              '[${_libelleLitteral}_n] et rendu${protegesDuTexte.length > 1 ? "s" : ""} '
              'à l\'identique à la restauration.',
        for (final token in litteraux)
          'Le texte contient en clair $token (littéral), jeton déjà attribué '
              'dans ce dossier : il sera remplacé à la restauration, qui ne '
              'sera pas identique à ce passage du texte.',
      ],
      risque: riskReference == null
          ? null
          : evaluerRisque(riskReference, maskedText,
              dateDeReference: dateDeReference),
    );
  }

  /// Les jours de naissance déjà numérotés dans le dossier, chacun avec son
  /// jeton de base et les écritures qu'il a reçues.
  static JoursDeNaissance<_NomIdentity> _jetonsParNaissance(_Etat etat) {
    final prefixe = '[${entityTypeLabel(EntityType.dateNaissance)}_';
    final jours = JoursDeNaissance<_NomIdentity>();
    final identites = <String, _NomIdentity>{};
    for (final e in etat.mapping.entries) {
      if (!e.key.startsWith(prefixe)) continue;
      final numero = e.key.substring(prefixe.length, e.key.length - 1);
      final [n, ...variante] = numero.split('.');
      final identite = identites.putIfAbsent(
          n, () => _identiteDeDate('$prefixe$n]', e.value));
      identite.surfaces[e.value] = e.key;
      if (variante.isNotEmpty) {
        final k = int.parse(variante.first);
        if (k > identite.variantes) identite.variantes = k;
      }
      if (jourEcrit(e.value) case final j?) jours.ajoute(j, identite);
    }
    return jours;
  }

  /// Une date de naissance porte ses variantes comme un nom (P2-400).
  static _NomIdentity _identiteDeDate(String jeton, String valeur) =>
      _NomIdentity(const {}, jeton, null, 0, surfaces: {valeur: jeton});

  /// Signalement non bloquant d'une suite dictée non reconnue (P2-267, option
  /// B de la spec P2-155) : positions et compte seulement, jamais de valeur.
  ///
  /// P2-299 : une suite que la garde du mot voisin dispense du signalement
  /// ordinaire (« code », « digicode »… dans les 100 caractères avant, sans
  /// libellé d'identifiant) reçoit un avertissement distinct : une garde ne
  /// rend jamais une donnée silencieuse.
  ///
  /// P2-811 : la suite est masquée, et l'avertissement le dit, pour que
  /// l'utilisateur sache pourquoi la réponse ignore ce passage. La liste est
  /// celle d'**avant** ce masquage, sans quoi rien ne serait plus signalé.
  /// Une suite restée en clair (masquage refusé dans l'aperçu, détecteurs de
  /// l'application) garde l'ancien message.
  static List<String> _avertissementNombreDicte(
      String text, List<DetectedEntity> resolved) {
    final avant = _suitesNonReconnues(text, [
      for (final e in resolved)
        if (!_estSuiteAbimee(e)) e
    ]);
    final enClair = _suitesNonReconnues(text, resolved);
    String passages(Iterable<(int, int)> suites) {
      final n = suites.length;
      final liste = suites.take(5).map((s) => s.$1).join(', ');
      return '($n passage${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '$liste${n > 5 ? ", …" : ""})';
    }

    Set<(int, int)> masquees(
            List<(int, int)> avant, List<(int, int)> enClair) =>
        avant.toSet().difference(enClair.toSet());
    final signalees = masquees(avant.signalees, enClair.signalees);
    final coupees = masquees(avant.coupees, enClair.coupees);

    return [
      if (signalees.isNotEmpty)
        'nombre dicté non reconnu, masqué : à vérifier '
            '${passages(signalees)}.',
      if (enClair.signalees.isNotEmpty)
        'nombre dicté non reconnu, relire avant envoi '
            '${passages(enClair.signalees)}.',
      if (coupees.isNotEmpty)
        "suite de nombres dictés précédée d'un mot comme « code » : masquée, "
            'à vérifier ${passages(coupees)}.',
      if (enClair.coupees.isNotEmpty)
        "suite de nombres dictés précédée d'un mot comme « code » : non "
            'masquée, à vérifier ${passages(enClair.coupees)}.',
    ];
  }

  /// Avertissements du SIRET de clé juste sans le mot « siret » et du numéro
  /// de TVA à clé fausse sans libellé (P2-307, principe du 26 novembre,
  /// point 0). Depuis P2-323 (décision du 27 novembre), le détecteur de FINESS
  /// les **masque** (SIRET à confiance 0,5, TVA à 0,3 : un SIRET d'entrepreneur
  /// individuel identifie une personne) ; l'avertissement « à vérifier » est
  /// conservé (compte et positions, **jamais la valeur**) parce qu'une
  /// référence de quatorze chiffres sur dix passe la clé de Luhn par hasard
  /// (P2-311). Il n'est tu que si une entité **à confiance forte** (≥ 0,9)
  /// couvre déjà le passage en entier : la propre entité à 0,5 ou 0,3 du
  /// détecteur ne compte pas, sinon l'avertissement disparaîtrait avec le
  /// masquage.
  static List<String> _avertissementsSiretTva(
      String text, List<DetectedEntity> resolved) {
    if (!_contientChiffre.hasMatch(text)) return const [];
    String ligne(String quoi, List<int> positions) {
      final n = positions.length;
      return '$quoi, masqué : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).';
    }

    final sures = [
      for (final e in resolved)
        if (e.confidence >= _confianceCouvertureSure) e
    ];
    List<int> positions(Iterable<({int start, int end})> ecartes) => [
          for (final e in ecartes)
            if (!_couvertEnEntier(sures, e.start, e.end)) e.start
        ];

    final siret = positions(FinessDetector.ecartesSiret(text));
    final tva = _contientFr.hasMatch(text)
        ? positions(FinessDetector.ecartesTva(text))
        : const <int>[];
    return [
      if (siret.isNotEmpty)
        ligne('SIRET (quatorze chiffres de clé juste) sans le mot « siret »',
            siret),
      if (tva.isNotEmpty)
        ligne('numéro de TVA à clé fausse sans libellé « TVA »', tva),
    ];
  }

  /// Avertissements des candidats écartés devant une date complète (P2-309,
  /// principe du 26 novembre, point 0) : `DigitCompaction` écarte, pour tous les
  /// détecteurs, un identifiant dont les derniers chiffres ouvrent une date en
  /// chiffres (« … 12/03/2024 »). Un NIR, un RPPS ou un FINESS à clé juste
  /// partait ainsi en clair sans un mot. Le candidat est signalé « à vérifier »
  /// (type, compte et positions, **jamais la valeur**), sauf si une autre entité
  /// le couvre déjà en entier (P2-312 : on regarde les chiffres de l'identifiant,
  /// sans le début de la date que le candidat avale). Aucun masquage ne change.
  /// Le texte n'est repassé aux détecteurs que s'il contient une date complète
  /// en chiffres.
  static List<String> _avertissementsDevantDate(
      String text, List<DetectedEntity> resolved) {
    if (!_contientDateComplete.hasMatch(text)) return const [];
    final parType = <EntityType, List<int>>{};
    for (final c in candidatsEcartesDevantDate(text)) {
      // P2-312 : « couvert » se lit sur les chiffres de l'identifiant, sans le
      // début de la date que le candidat avale (`finIdentifiant`), et par des
      // entités à confiance forte seulement. Un FINESS à 0,5 (neuf chiffres
      // de Luhn juste sans libellé) a la même forme que les neuf premiers
      // chiffres d'un RPPS dont les deux derniers touchent la date : s'y fier
      // rendrait silencieux un RPPS dont deux chiffres restent en clair.
      if (_couvertEnEntier([
        for (final e in resolved)
          if (e.confidence >= _confianceCouvertureSure) e
      ], c.start, c.finIdentifiant)) {
        continue;
      }
      if (_couvertEnEntier(resolved, c.start, c.end)) continue;
      (parType[c.type] ??= []).add(c.start);
    }
    String nom(EntityType t) => switch (t) {
          EntityType.nir => 'NIR',
          EntityType.rpps => 'RPPS',
          EntityType.iban => 'IBAN',
          EntityType.finess => 'FINESS',
          _ => 'identifiant',
        };
    return [
      for (final e in parType.entries)
        '${nom(e.key)} de clé juste suivi d\'une date, non masqué : à vérifier '
            '(${e.value.length} occurrence${e.value.length > 1 ? "s" : ""}, '
            'position${e.value.length > 1 ? "s" : ""} '
            '${e.value.take(5).join(", ")}${e.value.length > 5 ? ", …" : ""}).'
    ];
  }

  /// Confiance à partir de laquelle une entité couvrant l'identifiant d'un
  /// candidat écarté devant une date suffit à taire l'avertissement (P2-312) :
  /// 0,9 est le niveau d'un identifiant confirmé par son libellé ou sa forme.
  static const double _confianceCouvertureSure = 0.9;

  static final RegExp _contientDateComplete =
      RegExp(r'[0-9][/.\-][0-9]{1,2}[/.\-](?:19|20)[0-9]{2}');

  /// Une entité commence juste après [fin], séparée par des blancs de ligne
  /// seulement : le mot qui précède est un titre ou un qualificatif du nom
  /// masqué, pas un nom laissé en clair (P2-315).
  static bool _suiviImmediatementDUneEntite(
      String text, int fin, List<DetectedEntity> resolved) {
    for (final r in resolved) {
      if (r.start <= fin) continue;
      if (RegExp(r'^[ \t\u00A0\u202F]+$')
          .hasMatch(text.substring(fin, r.start))) {
        return true;
      }
    }
    return false;
  }

  /// Avertissement des mots que les listes d'exclusion des noms laissent en
  /// clair là où un nom était attendu (P2-310, principe du 26 novembre,
  /// point 0) : un patronyme homonyme d'un verbe conjugué, d'un statut, d'un
  /// jour ou d'un mois, d'un mot de rôle n'est pas masqué (choix assumé,
  /// `LIMITES.md`). Signalé « à vérifier » (compte et positions, **jamais la
  /// valeur**), peu pressant, sauf si une entité couvre déjà le mot. Aucun
  /// masquage ne change.
  static List<String> _avertissementHomonymesEcartes(
      String text, List<DetectedEntity> resolved) {
    final positions = [
      for (final e in NameDetector.homonymesEcartes(text))
        if (!resolved.any((r) => r.start < e.end && r.end > e.start) &&
            // Le mot qui suit un nom complet déjà masqué (« rappel chloé
            // martin est ») n'est pas un nom (P2-318, règle 2). L'entité doit
            // commencer **avant** le mot précédent : « sophie porte » (seul
            // « sophie » est masqué) reste signalé, « porte » peut être le
            // patronyme (principe du 26 novembre, point 0).
            !(e.avantDebut != null &&
                resolved.any(
                    (r) => r.start < e.avantDebut! && r.end >= e.avantFin!)) &&
            !(e.sansMajuscule &&
                _suiviImmediatementDUneEntite(text, e.end, resolved)))
          e.start
    ];
    if (positions.isEmpty) return const [];
    final n = positions.length;
    return [
      'mot pris pour un nom commun derrière un prénom, une civilité ou « le '
          'dossier de », non masqué : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).'
    ];
  }

  /// Libellés de suivi, en tête de ligne, et le mot à majuscule qui les suit,
  /// seul jusqu'à la fin de ligne ou à un séparateur.
  static final RegExp _libelleDeSuivi = RegExp(
      r'^[ \t]*(?:[-*•][ \t]*)?'
      r'(?:[Dd]ossier suivi par|DOSSIER SUIVI PAR|[Aa]ffaire suivie par|'
      r'AFFAIRE SUIVIE PAR|[Ss]uivi par|SUIVI PAR|[Rr]éférente?|RÉFÉRENTE?|'
      r'[Cc]ontact|CONTACT|(?:[Vv]otre )?[Ii]nterlocut(?:eur|rice)|'
      r'INTERLOCUT(?:EUR|RICE)|(?:[Vv]otre )?[Cc]orrespondante?|'
      r'CORRESPONDANTE?)'
      r'[ \t\u00A0\u202F]*:[ \t\u00A0\u202F]*'
      r'(\p{Lu}[\p{L}\p{M}]+(?:[-\u0027’]\p{L}+)*)'
      r'(?=[ \t\u00A0\u202F]*(?:\r?$|[—–|,;(/.]|-[ \t]))',
      multiLine: true,
      unicode: true);

  /// P2-1403 (spec P2-1364, décision A) : un nom seul derrière un libellé de
  /// suivi reste en clair quand rien ne prouve le formulaire, parce que le
  /// masquer d'office emporterait aussi les services et les métiers. Il est
  /// signalé « à vérifier » (compte et positions, **jamais la valeur**) ; aucun
  /// masquage ne change.
  ///
  /// Les réponses ordinaires sont écartées par la voie des formulaires
  /// (P2-1093) : le mot n'est signalé que s'il serait masqué sous « Référent »
  /// dans un formulaire prouvé. Ses listes fermées servent ainsi sans copie.
  static List<String> _avertissementNomSeul(
      String text, List<DetectedEntity> resolved) {
    final positions = <int>[];
    for (final m in _libelleDeSuivi.allMatches(text)) {
      final mot = m.group(1)!;
      final debut = m.end - mot.length;
      if (resolved.any((r) => r.start < m.end && r.end > debut)) continue;
      final prouve = 'Référent : $mot\nTéléphone : 03 00 00 00 00';
      if (cellulesDeNoms(prouve).isEmpty) continue;
      positions.add(debut);
    }
    if (positions.isEmpty) return const [];
    final n = positions.length;
    return [
      'mot seul derrière un libellé de suivi ou de contact, peut-être un nom, '
          'non masqué : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).'
    ];
  }

  /// Avertissement d'un IBAN à clé fausse que la garde `iban_g45` n'a pas
  /// masqué (P2-300, décision du 26 novembre, points 0 et 1) : « FR » + 25
  /// caractères en groupes inhabituels (de trois par exemple) est le plus
  /// souvent un code de pièce, parfois un IBAN recopié autrement. Une garde ne
  /// rend jamais une donnée silencieuse : le passage est signalé « à vérifier »
  /// (compte et positions, jamais la valeur), sauf si une autre entité le
  /// couvre déjà en entier (libellé fort, OCR…).
  static List<String> _avertissementIbanEcarte(
      String text, List<DetectedEntity> resolved) {
    // Rien à chercher sans « FR » : évite de refaire la compaction du texte.
    if (!_contientFr.hasMatch(text)) return const [];
    final positions = [
      for (final e in const IbanCleInvalideDetector().ecartes(text))
        if (!_couvertEnEntier(resolved, e.start, e.end)) e.start
    ];
    if (positions.isEmpty) return const [];
    final n = positions.length;
    return [
      'IBAN à clé fausse écrit en groupes inhabituels, non masqué : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).'
    ];
  }

  /// Avertissements des trois gardes de P2-276 (`nir_suitelettre`,
  /// `finess_suitelettre`, `adr_confusables`, P2-304 ; principe du 26 novembre,
  /// point 0) : un candidat suivi d'une suite à lettre de confusion d'OCR est
  /// pris pour un numéro de pièce plus long et n'est pas masqué ; il est
  /// signalé « à vérifier » (type, compte et positions, **jamais la valeur**),
  /// sauf si une autre entité le couvre déjà en entier. Aucun masquage ne
  /// change. Chaque détecteur n'est interrogé que si le texte contient de quoi
  /// le déclencher (un chiffre, ou un code postal suivi d'un mot à chiffres).
  static List<String> _avertissementsSuiteAbimee(
      String text, List<DetectedEntity> resolved) {
    if (!_contientChiffre.hasMatch(text)) return const [];
    String ligne(String quoi, List<int> positions, {bool feminin = false}) {
      final n = positions.length;
      return '$quoi, non masqué${feminin ? "e" : ""} : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).';
    }

    List<int> positions(Iterable<({int start, int end})> ecartes) => [
          for (final e in ecartes)
            if (!_couvertEnEntier(resolved, e.start, e.end)) e.start
        ];

    final nir = positions(const NirCleInvalideDetector().ecartes(text));
    final finess = positions(FinessDetector.ecartes(text));
    final adresse = _codePostalPuisMotAChiffres.hasMatch(text)
        ? positions(const AdresseDetector().ecartes(text))
        : const <int>[];
    return [
      if (nir.isNotEmpty)
        ligne("NIR à clé fausse suivi d'une suite à lettres d'OCR", nir),
      if (finess.isNotEmpty)
        ligne("FINESS suivi d'une suite à lettres d'OCR", finess),
      if (adresse.isNotEmpty)
        ligne(
            "adresse dont la commune est faite de chiffres et de lettres d'OCR",
            adresse,
            feminin: true),
    ];
  }

  /// Avertissement d'un NIR à clé fausse que la garde `nir_coupures` n'a pas
  /// masqué (P2-305, principe du 26 novembre, point 0) : écrit en groupes qui
  /// ne sont pas ceux d'un NIR (de quatre par exemple), il est le plus souvent
  /// un autre numéro, parfois un NIR recopié autrement. Signalé « à vérifier »
  /// (compte et positions, **jamais la valeur**), sauf si une autre entité le
  /// couvre déjà en entier. Aucun masquage ne change.
  static List<String> _avertissementNirCoupures(
      String text, List<DetectedEntity> resolved) {
    if (!_contientChiffre.hasMatch(text)) return const [];
    final positions = [
      for (final e in const NirCleInvalideDetector().ecartesCoupures(text))
        if (!_couvertEnEntier(resolved, e.start, e.end)) e.start
    ];
    if (positions.isEmpty) return const [];
    final n = positions.length;
    return [
      'NIR à clé fausse écrit en groupes inhabituels, non masqué : à vérifier '
          '($n occurrence${n > 1 ? "s" : ""}, position${n > 1 ? "s" : ""} '
          '${positions.take(5).join(", ")}${n > 5 ? ", …" : ""}).'
    ];
  }

  static final RegExp _contientChiffre = RegExp(r'[0-9]');
  static final RegExp _codePostalPuisMotAChiffres =
      RegExp(r'[0-9]{5}[ \t]+[0-9oOlI]');

  static final RegExp _contientFr = RegExp(r'[Ff][Rr]');

  /// Vrai si l'union des entités de [resolved] (triées, disjointes) couvre
  /// `[debut, fin)` sans trou.
  static bool _couvertEnEntier(
      List<DetectedEntity> resolved, int debut, int fin) {
    var pos = debut;
    for (final e in resolved) {
      if (e.end <= pos) continue;
      if (e.start > pos) return false;
      pos = e.end;
      if (pos >= fin) return true;
    }
    return pos >= fin;
  }

  /// Vrai pour un ADELI de neuf chiffres dont la clé Luhn est fausse, masqué à
  /// confiance 0,6 (P2-204). Un numéro corse (lettre dans la valeur) n'a pas de
  /// règle de clé établie : il n'est pas jugé faux et ne déclenche rien.
  static bool _adeliCleFausse(DetectedEntity e) {
    if (e.type != EntityType.adeli || e.confidence != 0.6) return false;
    final chiffres = e.value.replaceAll(RegExp(r'[\s\u00A0\u202F.\-]'), '');
    if (!RegExp(r'^[0-9]{9}$').hasMatch(chiffres)) return false;
    return !isLuhnValid(chiffres);
  }

  /// Avertissement d'un texte sans aucune majuscule (P2-118). Mesure P2-117 :
  /// les détecteurs de noms, d'adresses et d'établissements reposent sur la
  /// majuscule initiale ; sur un texte en minuscules, leur fuite passe à
  /// 100 %. Sans ce message, le résultat ressemblait à un texte sans donnée
  /// nominative (règle 4 : pas d'échec silencieux).
  ///
  /// Depuis P2-119, P2-120 et P2-131, des détecteurs dédiés rattrapent une
  /// partie de ces entités (fuite globale du corpus réaliste en minuscules :
  /// 0,6 %, adversarial : 13,4 %) : le message ne dit plus « ne sont pas
  /// détectés », ce qui serait faux, mais que la détection y est moins sûre
  /// (P2-133). Il reste nécessaire : patronyme seul, voie sans indice, faux
  /// amis hors liste.
  static const String _avertissementSansMajuscule =
      'Le texte ne contient aucune majuscule : la détection des noms, '
      'adresses et établissements y est moins sûre (un nom de famille seul, '
      'par exemple, peut passer). Relisez le texte avant de l\'envoyer.';

  /// Au moins trois mots de deux lettres ou plus, et aucune lettre
  /// majuscule. En deçà (« ok merci », un numéro seul), le message serait du
  /// bruit ; un texte entièrement en MAJUSCULES n'est pas concerné ici.
  /// Casse de phrase (P2-138) : des majuscules, mais seulement en début de
  /// phrase, de ligne ou dans un sigle ; mêmes détecteurs dédiés qu'un texte
  /// sans majuscule, même réserve.
  static const String _avertissementCasseDePhrase =
      'Les noms propres du texte ne portent pas de majuscule : la détection '
      'des noms, adresses et établissements y est moins sûre (un nom de '
      'famille seul, par exemple, peut passer). Relisez le texte avant de '
      'l\'envoyer.';

  ///
  /// Émis seulement si un nom, une adresse ou un établissement y a été
  /// trouvé : une phrase ordinaire sans nom propre (« Le patient va bien. »)
  /// est aussi en casse de phrase, et l'avertir serait du bruit. Un patronyme
  /// seul, sans civilité ni prénom, peut donc passer sans avertissement ici
  /// (`LIMITES.md` § 5).
  static bool _casseDePhrase(String text, List<DetectedEntity> trouvees) =>
      casseDuTexte(text) == CasseTexte.minuscules &&
      trouvees.any((e) =>
          e.type == EntityType.nom ||
          e.type == EntityType.adresse ||
          e.type == EntityType.etablissement);

  static bool _sansMajuscule(String text) {
    if (text.contains(RegExp(r'\p{Lu}', unicode: true))) return false;
    return RegExp(r'\p{Ll}{2,}', unicode: true).allMatches(text).length >= 3;
  }

  /// Remplace chaque jeton présent dans [text] par sa valeur réelle depuis
  /// [mapping]. Tolère une déformation raisonnable du jeton par le LLM
  /// (espaces superflus, casse) mais ne devine jamais une correspondance
  /// approximative — voir [tolerantTokenPattern].
  static String restore(String text, TableDeCorrespondance table) =>
      _restoreCarte(
          text, {for (final (jeton, valeur) in table.entrees) jeton: valeur});

  /// Comme [restore], mais rend en plus la liste des jetons de forme connue
  /// restés dans le texte après restauration : un jeton sans crochets (le
  /// LLM les a retirés), un numéro que [redact] n'a jamais émis (inventé),
  /// ou un libellé qui n'est pas celui attendu (traduit, mal recopié) — voir
  /// [JetonNonRestaure]. Sondé le 15 novembre (P2-190) : aucun appelant ne
  /// pouvait jusqu'ici s'apercevoir qu'un jeton attendu n'avait pas été
  /// restauré, donc qu'une information pseudonymisée restait affichée telle
  /// quelle — risque de fuite résiduelle silencieuse.
  ///
  /// Une variante de nom inconnue de la table (`[NOM_1.3]`) dont la base
  /// (`[NOM_1]`) y figure est remplacée par la valeur de la base et signalée
  /// avec `parRepli` à `true` ; sans base, elle reste dans le texte et est
  /// signalée comme tout jeton inconnu (P2-400).
  ///
  /// Ne change rien au texte rendu par [restore] ni à sa signature. La liste
  /// est calculée sur le texte **avant** restauration, segments restaurés
  /// retirés : une valeur insérée n'y entre jamais, même quand elle a la
  /// forme d'un jeton ou qu'elle se recolle à un reste de jeton voisin
  /// (`[[NOM_1]_3]`, P2-432). Un jeton
  /// correctement restauré (y compris `\[NOM_1]`, où la barre oblique est un
  /// séparateur de chemin conservé à dessein, P2-72) n'apparaît jamais dans
  /// la liste rendue.
  ///
  /// La liste ne contient jamais la valeur réelle : seulement le type et le
  /// numéro tels que vus dans le texte (jamais interprétés comme un entier,
  /// un jeton inventé peut porter n'importe quoi). Une détection par forme
  /// reste approximative par nature : un texte contenant par coïncidence un
  /// segment `[QUELQUE_CHOSE_3]` sans lien avec Écluse serait aussi signalé
  /// (voir `packages/ecluse_redact/README.md`).
  static (String, List<JetonNonRestaure>) restoreAvecRapport(
    String text,
    TableDeCorrespondance table,
  ) {
    final replis = <JetonNonRestaure>[];
    final (texteRestaure, squelette) = _restoreCarteEtSquelette(text,
        {for (final (jeton, valeur) in table.entrees) jeton: valeur}, replis);
    return (texteRestaure, [...replis, ..._jetonsNonRestaures(squelette)]);
  }
}

/// Patronymes attestés qui sont aussi des mots du français et que les autres
/// listes ne donnent pas (P2-1279) : le vocabulaire courant écarte par
/// construction tout nom de l'Insee. Liste fermée, écrite d'après la langue,
/// en minuscules sans accent. Un mot en trop n'est repris que devant un verbe
/// de personne ou derrière une civilité ; un mot qui manque est repris partout.
final Set<
    String> _motsAussiPatronymes = ('abri age aide aigle aile air alerte allee aller alliance ami amour ane '
        'ange anglais aout appel appetit arbre argent arrive art assis attente '
        'aube avis avocat avril bain balle banc bar barbe barre barreau bas '
        'base bataille bec bel besoin berger bien bilan blanc blanche blanchet bloc '
        'blond boire bois boite bon bonjour bonne bonnet bord borne bouche '
        'boucher boulanger boulet bouquet bourg bouton brancard brasseur breton '
        'brin brosse brouillard bruit brun bureau cadet cadre cage caillou '
        'calme cambrai camp canal canard canon carre carreau carton cas cause '
        'cave cerf cerise chagrin chaine chaise chambre champ chance change '
        'chanson chapeau chapelle charbonnier charge charpentier chat chateau '
        'chaud chauve chef chemin chenal cher cheval chevalier chevreuil '
        'chevrier chien chiffre choix chose chou christ chute ciel cire clair '
        'claire classe clef clement clocher clos clou coche code coeur coin col '
        'colin colle colombe compte comte conseil conte copie coq corbeau '
        'corbeil corde cordier cordonnier corps coste cote coton couche coucher '
        'coude coudre coulon coup coupe cour courbe courrier cours court courte '
        'cousin couteau couturier couvreur creux cri crise croix cruche '
        'cuisinier cuisse cure dame danger date david debout debut defaut '
        'deleau delor demande demi dent depart dernier desire dessert dessin '
        'dessus detail dette devant devis digne dimanche dire direct dispute '
        'doigt don donner dormir dos dose dossier double douche douleur doute '
        'doux drapeau droit dubois dur durand duree eau ecart ecole egal eglise '
        'eleve emploi enfant entre envie envoi epine erreur espace espoir essai '
        'essence etage etat ete etienne etoile etude fabre face facile faible '
        'faim faire faisant fait faivre famille fauteuil faux femme fenetre fer '
        'ferme ferrand fete feu feuille fevre fevrier fiche fier fievre figure '
        'fil file filet fille film fils fin fine flamand fleur foie foin fois '
        'fond fontaine forestier forge forme fort fortin fosse fou foule four '
        'fournier frais fraise franc francais frein frere froid fromage front '
        'fruit fuite fumee gabriel gagne gaillard gain gallois gant garage '
        'garcon garde gare gars gateau gauche gay gazon gel gendre gene genou '
        'genre gentil germain gervais geste gibier gilet girard glace gland '
        'gorge goudron gout goutte grace grain graine grand grange gras grave '
        'greffe gris gros grosse groupe guerre gueux guichet guide habit haie '
        'haine hameau hanche haut heraut herbe hermine heure hier hiver homme '
        'honte hopital horaire hotel huet huile huit humbert humeur idee image '
        'jacques jamais jambe jambon janvier jardin jardinier jaune jeu jeudi '
        'jeune joie joint joli joly joue jour juge juillet juin jumeau jupe '
        'juste labbe lac lache lacroix lafleur laine laisse lait lame lampe '
        'lamy lance langue lapin lard large lasne laurier lavande lave lebon '
        'lebrun leclerc lecon lecoq leger lemaire lemaitre lenoir lent leroux '
        'leroy lettre levant leve levee lever levre liberal libre lien lieu '
        'lievre ligne linge lion lire lis liste lit litre livre local loge '
        'loger logis loi loin loisir long longue lors lot loup lourd loyer '
        'lumiere lundi lune lunette lys macon mai maillard maille main maint '
        'maire mais maison maitre mal malade male mallet manche mange manger '
        'manoir manque manteau marais marbre marc marchal marchand marche '
        'marcher mardi mare marechal marge mari marin marine marque marquis '
        'mars marteau masse matin mauvais meche medecin meilleur menage mene '
        'menton menu mer merci mercier mercredi mere merle messager messe '
        'mesure metayer mettre meuble meunier meurtre midi miel mieux mignon '
        'milieu mille mine mise mode moelle moindre moine mois moisson moitie '
        'moment monde monnier mont montant monter montre mordu moreau morel '
        'morin mort mot mouche mouille moule moulin mousse mouton moyen muet '
        'mur muret nain nappe nature naud navarre navet neant nee neige nerf '
        'net neuf neveu nez nid noble noel noeud noir noix nom nombre nord '
        'normand note nouveau nuage nuit nul numero objet oeil oeuf oeuvre '
        'offre oiseau olivier ombre ongle or orage orange ordre oreille orge os '
        'oubli ours outil ouvert page paget paie paille pain paire paix palais '
        'pale pan panier panne pansement papier papillon paquet parc pardon '
        'pareil parent parfait pari paris parisot parler paroisse parole part '
        'parti partie pascal pasquier passage passe passer pate patient patron '
        'patte paume pause pauvre pave pavillon paye pays paysan peau peche '
        'pecheur peigne peine peintre pelle pelletier pelote pene pension pente '
        'perdrix perdu pere perle permis perrin perron perte petit petite peu '
        'peuple peur phare phrase picard pie piece pied piege pierre pigeon '
        'pile pilon pilule pin pince pinceau pinson pion pique piquet piste '
        'pitie place plage plaie plaine plainte plaire plan planche plant '
        'plante plaque plat plateau plein pleine pleur pli plomb plonge pluie '
        'plume poche poele poids poignet poil point pointe poire poirier pois '
        'poisson poitrine poivre poli police pomme pommier pompe pont porc '
        'porche port porte porter portier pose poser poste pot potier pouce '
        'poudre poulain poule poulet pouls poumon poupon pourpre pousse pouvoir '
        'pre prendre preuve prevost prevot prier prieur prime prince printemps '
        'pris prise prive prix proche profit prompt propre prudent prune puce '
        'puis puits pull punir pur quai quand quant quart quartier queue quinze '
        'race racine radio rage raide raie rail raison rame rameau rampe rang '
        'range rapide rappel rare ras rat rate ravi ravin raymond rayon recu '
        'recul redit refait refus regard regime regle rein reine reins rejet '
        'relais releve remis remise rempart renard renaud renault rendre rendu '
        'renfort rente repas repit repli repos reprise reste rester retard '
        'retour retrait reve reveil revenu revue riche ride rideau rien rire '
        'risque rivage rive riviere robe robin robinet roc roche rocher roi '
        'role rolland romain roman rompu rond ronde rose roseau rossignol rot '
        'roue rouge rouille roule rousse rousseau route roux roy royal ruban '
        'ruche rude rue ruelle ruine ruse sable sabot sac sage sain saint '
        'saison sale salle salon salut samedi sang sangle sante sapin sarrazin '
        'sauce saut sauvage sauve savant savoir savon scene scie sec seche '
        'second secours secret seigneur sein seize sel selle selles semaine '
        'semer sens sent sente sept serein sergent serie serment serre '
        'serrurier service seuil seul seve sexe siege sien sieste signe silence '
        'simple singe sire sirop site six soeur soie soif soigne soin soins '
        'soir sol soldat solde soleil sombre somme sommeil sommet son sonde '
        'songe sonne sorbier sort sorte sortie sortir sot souche souci soudan '
        'soude souffle soufre souhait soulier soupe source sourd sourire souris '
        'soutien stock store stylo sucre sud suisse suite suivant suivre sujet '
        'sur sursaut survie tabac table tableau tablette tache tact taillandier '
        'taille tailleur talon talus tambour tamis tampon tandis tanneur tant '
        'tante tapis tard tarif tarte tas tasse taux taxe teint teinte tel tele '
        'tellier temoin tempe temps tendre tendu tenir tenon tension tente '
        'tenue terme terne terrain terre tertre tessier tete texier tiare tige '
        'tilleul timbre tir tiroir tisane tisserand tissier titre toile '
        'toilette toit tole tombe tombee tome ton tonne tonnelier toque torche '
        'tordu toro tort total touche tour tourbe tourneur toussaint toux trace '
        'tract train trait traite tranche trappe travail travers treille treize '
        'tremble trente tresor tresse treve tri tribu tricot trier trinquet '
        'trio triste troc trois trompe tronc trop trot trou trouble troupe '
        'trousse trouve truc truite tube tuer tuile turc tuteur tuyau type '
        'urbain usage usine utile vacance vache vacher vague vaillant vain '
        'vaincu vaisseau val valet valeur valise vallee vallon valoir vanne '
        'vapeur vase vasseur vaste veau veille veine velo velours vendre '
        'vendredi venir vent vente ventre venu ver verbe verdier verdure verge '
        'verger verite verne verni verre verrier verrou vers vert vertu veste '
        'vetu veuf veuve viande vice vide vie vieil vieux vif vigne vigneron '
        'vigueur vilain village ville vin vingt violette violon virage vis visa '
        'visage viser visite vite vitre vivant vivre voeu voici voie voila '
        'voile voir voisin voisine voiture voix vol volant volet volonte volume '
        'vote voute voyage voyant vrai vue yeux')
    .split(' ')
    .toSet();

/// Vrai si [bas], nom appris écrit en minuscules, se lit aussi comme un mot.
bool _seLitCommeUnMot(String bas) {
  const avec = 'àâäéèêëîïôöùûüÿç';
  const sans = 'aaaeeeeiioouuuyc';
  final cle = [
    for (final c in bas.split('')) avec.contains(c) ? sans[avec.indexOf(c)] : c,
  ].join();
  return cle.length < 3 ||
      estMotCourant(cle, aussiEs: true) ||
      estMotNeutre(bas) ||
      _motsAussiPatronymes.contains(cle) ||
      motsHomonymesDePatronymes.contains(cle) ||
      nomsCommunsSujet.contains(cle) ||
      verbesConjuguesCourants.contains(cle) ||
      verbesDeConsigne.contains(cle);
}

/// [mot] en minuscules, « é », « è » et « ë » écrits « e ». Les autres accents
/// restent : « pêcheur » n'est pas « pécheur ».
String _sansAccentSurE(String mot) =>
    mot.toLowerCase().replaceAll(RegExp('[éèë]'), 'e');

/// P2-1547 : les noms du dossier écrits avec un accent de plus ou de moins.
/// Seule l'écriture **différente** est ajoutée : la même reste aux reprises
/// existantes et à leurs gardes. Un mot du vocabulaire courant, une fois sans
/// accent, n'est jamais repris. Un nom d'une
/// voie prudente ([_marqueMetier], [_marqueLiaison]) n'est repris qu'avec sa
/// capitale, comme à écriture égale.
List<DetectedEntity> _reprisesSansAccent(String vue, _Etat etat) {
  if (etat.patronymes.isEmpty) return const [];
  final ecrits = <String>{};
  final forts = <String>{};
  final prudents = <String>{};
  for (final p in etat.patronymes) {
    var i = 0;
    while (i < p.length && p.codeUnitAt(i) < 0x20) {
      i++;
    }
    final nom = p.substring(i).toLowerCase();
    if (nom.length < 3 || repriseEcartee(p)) continue;
    ecrits.add(nom);
    (i == 0 ? forts : prudents).add(_sansAccentSurE(nom));
  }
  return [
    for (final m in _motEcrit.allMatches(vue))
      if (_estRepriseSansAccent(m[0]!, ecrits, forts, prudents) &&
          !_determinantAvantVariante.hasMatch(
              vue.substring(m.start > 12 ? m.start - 12 : 0, m.start)))
        DetectedEntity(
          type: EntityType.nom,
          start: m.start,
          end: m.end,
          value: m[0]!,
          confidence: 0.6,
        ),
  ];
}

/// « le passe » après un nom « Passé » : derrière un déterminant, la variante
/// reste lisible.
final RegExp _determinantAvantVariante = RegExp(
    r'(?<![\p{L}])(?:le|la|les|un|une|des|ce|cet|cette|ces|mon|ton|son|ma|ta|'
    r'sa|mes|tes|ses|notre|votre|leur)[ \t\u00A0\u202F]+$',
    caseSensitive: false,
    unicode: true);

bool _estRepriseSansAccent(
    String mot, Set<String> ecrits, Set<String> forts, Set<String> prudents) {
  if (mot.length < 3) return false;
  final bas = mot.toLowerCase();
  if (ecrits.contains(bas)) return false;
  final cle = _sansAccentSurE(mot);
  final minuscule = mot.codeUnitAt(0) == bas.codeUnitAt(0);
  if (!forts.contains(cle) && (minuscule || !prudents.contains(cle))) {
    return false;
  }
  return !estMotCourant(cle) &&
      !verbesConjuguesCourants.contains(cle) &&
      !verbesDeConsigne.contains(cle) &&
      !estMotNeutre(bas) &&
      !_motCourantDeCellule(mot) &&
      !NameDetector.estGrammatical(mot);
}

final RegExp _prenomDeNom = RegExp(
    r"^(\p{Lu}[\p{L}\p{M}-]+) +(?:(?:de|De|DE) +|[dD]['’])"
    r'(\p{Lu}[\p{L}\p{M}-]{2,})$',
    unicode: true);

/// « X » de « Julie de X », en minuscules, ou `null`. Les gardes sont celles
/// de « Julie de X » en capitales (P2-960) : ni commune, ni mot courant, ni
/// temps ni lieu.
String? _nomApresPrenomEtDe(String valeur) {
  final m = _prenomDeNom.firstMatch(valeur.trim());
  if (m == null || !frenchFirstNames.contains(m[1]!.toLowerCase())) return null;
  final nom = m[2]!;
  final bas = nom.toLowerCase();
  if (frenchFirstNames.contains(bas) ||
      estMotCourant(bas) ||
      estMotNeutre(bas)) {
    return null;
  }
  return PrenomInseeDetector.patronymeALiaison(
              '${m[1]} de ${nom.toUpperCase()}') ==
          null
      ? null
      : bas;
}

/// « D’ » ou « d’ » devant un mot écrit tout en capitales.
final RegExp _elisionEnCapitales = RegExp(
    r"(?<![\p{L}\p{M}])[dD]['’](\p{Lu}{3,}(?:-\p{Lu}+)*)(?![\p{L}\p{M}])",
    unicode: true);

/// P2-1548 : un nom établi par le dossier, derrière « D’ » en capitales
/// (« LE SAC D’ARVELIN »). « D’ » reste lisible. « D’ACCORD » n'est pas un nom
/// établi : inchangé.
List<DetectedEntity> _elisionsEnCapitales(String vue, _Etat etat) {
  if (etat.patronymes.isEmpty) return const [];
  final noms = {
    for (final p in etat.patronymes)
      if (p.isNotEmpty && p.codeUnitAt(0) >= 0x20) p.toLowerCase(),
  };
  return [
    for (final m in _elisionEnCapitales.allMatches(vue))
      if (noms.contains(m[1]!.toLowerCase()) &&
          !estMotCourant(m[1]!.toLowerCase()) &&
          !NameDetector.estGrammatical(m[1]!))
        DetectedEntity(
          type: EntityType.nom,
          start: m.end - m[1]!.length,
          end: m.end,
          value: m[1]!,
          confidence: 0.6,
        ),
  ];
}

/// Les noms, en minuscules, que ce texte ou les précédents font masquer : les
/// patronymes établis de [entites], ceux du dossier et ceux d'une session.
Set<String> _nomsAReprendre(_Etat etat, List<DetectedEntity> entites) {
  final noms = <String>{...etat.nomsDejaMasques};
  for (final p in etat.patronymes) {
    // Un nom d'une voie moins sûre (métier, donnée, tableau) garde sa règle :
    // repris avec sa capitale seulement. La marque de liaison est retirée.
    if (p.startsWith(_marqueMetier)) continue;
    noms.add(p.startsWith(_marqueLiaison) ? p.substring(1) : p);
  }
  for (final e in entites) {
    if (e.type != EntityType.nom) continue;
    final valeur = valeurPourEtat(e);
    final p = NameDetector.patronymeEtabli(valeur, e.confidence);
    if (p != null) noms.add(p);
    // « tavimbert rappelle » après « Mme Anne Quorvaux-Tavimbert ».
    noms.addAll(NameDetector.partiesDeNomDouble(valeur, e.confidence));
  }
  return {
    for (final n in noms)
      if (!NameDetector.estGrammatical(n)) n.toLowerCase(),
  };
}

final RegExp _motEcrit =
    RegExp(r'[\p{L}\p{M}]+(?:-[\p{L}\p{M}]+)*', unicode: true);
final RegExp _colleAvant =
    RegExp(r'(?:[\p{L}\p{M}\p{N}_@/\\-]|\p{L}\p{L}\.)$', unicode: true);
final RegExp _colleApres =
    RegExp(r'[\p{L}\p{M}\p{N}_@-]|\.\p{L}', unicode: true);
final RegExp _civiliteDevant = RegExp(
    r'(?<![\p{L}])(?:mme|madame|mlle|mademoiselle|m\.|mr|monsieur|dr|'
    r'docteur)[ \t\u00A0\u202F]+$',
    caseSensitive: false,
    unicode: true);

/// « le petit dort » parle d'un enfant : derrière un déterminant, un mot reste
/// un mot, même devant un verbe de personne.
final RegExp _determinantDevant = RegExp(
    r"(?<![\p{L}])(?:l['’]|(?:le|la|les|un|une|des|du|de|ce|cet|cette|ces|son|sa|"
    r'ses|mon|ma|mes|ton|ta|tes|au|aux|leur|leurs|votre|vos|notre|nos|chaque|'
    r'quel|quelle|aucun|aucune|tout|toute|très|plus|trop|petit|petite|grand|'
    r'grande)[ \t\u00A0\u202F]+)$',
    caseSensitive: false,
    unicode: true);

final RegExp _verbeApresUnNom = RegExp(
    r"[ \t\u00A0\u202F]+(?:(?:ne|se)[ \t]+|[ns]['’])?(?:va[ \t]+(?:mieux|bien|mal)|"
    r'a[ \t]+(?:(?:bien|mal|pas|encore)[ \t]+)?(?:chuté|appelé|téléphoné|rappelé|'
    r'demandé|signalé|refusé|mangé|dormi|pleuré|crié|vomi)|'
    r'est[ \t]+(?:venue?|passée?|partie?|sortie?|tombée?|rentrée?|arrivée?|'
    r'hospitalisée?|décédée?)|demande|rappelle|appelle|téléphone|viendra|'
    r'passera|souhaite|refuse|dort|mange|pleure|crie|plaint)(?![\p{L}])',
    unicode: true);

/// P2-1279 : « quorvaux va mieux » après « Mme Julie Quorvaux ». Seuls les
/// mots écrits **tout en minuscules** sont repris ici : les autres casses le
/// sont déjà. Un nom qui se lit aussi comme un mot (« petit », « blanc ») n'est
/// repris que derrière une civilité, ou devant un verbe de personne sans
/// déterminant.
List<DetectedEntity> _reprisesEnMinuscules(String vue, Set<String> noms) {
  if (noms.isEmpty) return const [];
  final trouves = <(int, int)>[];
  final composes = [
    for (final n in noms)
      if (_motEcrit.matchAsPrefix(n)?.end != n.length) n,
  ];
  for (final m in _motEcrit.allMatches(vue)) {
    if (noms.contains(m[0])) trouves.add((m.start, m.end));
  }
  for (final n in composes) {
    for (var i = vue.indexOf(n); i >= 0; i = vue.indexOf(n, i + 1)) {
      trouves.add((i, i + n.length));
    }
  }
  trouves.sort((a, b) => a.$1 - b.$1);
  final rendus = <DetectedEntity>[];
  var fin = 0;
  for (final (debut, bout) in trouves) {
    if (debut < fin) continue;
    final avant = vue.substring(max(0, debut - 16), debut);
    if (_colleAvant.hasMatch(avant) ||
        _colleApres.matchAsPrefix(vue, bout) != null) {
      continue;
    }
    final nom = vue.substring(debut, bout);
    if (_seLitCommeUnMot(nom) &&
        !_civiliteDevant.hasMatch(avant) &&
        (_determinantDevant.hasMatch(avant) ||
            _verbeApresUnNom.matchAsPrefix(vue, bout) == null)) {
      continue;
    }
    fin = bout;
    rendus.add(DetectedEntity(
      type: EntityType.nom,
      start: debut,
      end: bout,
      value: nom,
      confidence: 0.6,
    ));
  }
  return rendus;
}

/// « prénom ou civilité, particule, Nom » à la fin d'un nom masqué.
final RegExp _finAParticule = RegExp(
    r'\s((?:[Dd][Ee]\s+[Ll][Aa])|[Dd][Ee]|[Dd][Uu]|[Dd][Ee][Ss]|[Ll][Ee]|'
    r'[Ll][Aa]|[Vv][Aa][Nn]|[Vv][Oo][Nn]|[Bb][Ee][Nn]|[Ee][Ll])\s+'
    r'(\p{Lu}[\p{L}\p{M}’\x27-]+(?:\s+\p{Lu}[\p{L}\p{M}’\x27-]+)?)\s*$',
    unicode: true);

const _pasUnNomSeul = {
  'de', 'du', 'des', 'le', 'la', 'les', 'van', 'von', 'der', 'den', 'ben', //
  'el',
};

/// Première lettre en capitale, après un trait d'union ou une apostrophe aussi.
String _enTitre(String mot) => mot.toLowerCase().replaceAllMapped(
    RegExp(r'(^|[-’\x27\s])(\p{L})', unicode: true),
    (m) => '${m[1]}${m[2]!.toUpperCase()}');

/// P2-1639 : la forme entière « particule + Nom » d'une personne masquée, avec
/// une majuscule au nom ou tout en capitales. La particule se lit dans toute
/// casse ; le nom écrit en minuscules (« la tour de contrôle ») reste lisible.
/// [valeurs] : les noms masqués, tels qu'écrits.
List<DetectedEntity> _reprisesAParticule(String vue, Iterable<String> valeurs) {
  final formes = <String>{};
  for (final valeur in valeurs) {
    final m = _finAParticule.firstMatch(valeur);
    // « Anne DE LA », valeur coupée devant son nom : « LA » n'est pas un nom.
    if (m == null ||
        m[2]!.toLowerCase().split(RegExp(r'\s+')).any(_pasUnNomSeul.contains)) {
      continue;
    }
    String mots(String s, String Function(String) un) =>
        s.trim().split(RegExp(r'\s+')).map(un).join(r'\s+');
    final particule = mots(
        m[1]!,
        (w) => w
            .split('')
            .map((c) => '[${c.toUpperCase()}${c.toLowerCase()}]')
            .join());
    final nom = {
      mots(m[2]!, RegExp.escape),
      mots(_enTitre(m[2]!), RegExp.escape),
      mots(m[2]!.toUpperCase(), RegExp.escape),
    }.join('|');
    formes.add('$particule\\s+(?:$nom)');
  }
  if (formes.isEmpty) return const [];
  // Une seule expression pour toutes les formes : le texte n'est lu qu'une fois.
  final recherche = RegExp(
      '(?<![\\p{L}\\p{M}\\p{N}_@])(?:${formes.join('|')})'
      '(?![\\p{L}\\p{M}\\p{N}_@-]|\\.\\p{L})',
      unicode: true);
  return [
    for (final m in recherche.allMatches(vue))
      DetectedEntity(
        type: EntityType.nom,
        start: m.start,
        end: m.end,
        value: m[0]!,
        confidence: 0.6,
      ),
  ];
}

/// Tête d'un patronyme d'état lu derrière un métier seul (P2-985) ou sur une
/// voie faible (P2-1106, `NameDetector.patronymeDeVoie`). Cette
/// lecture est moins sûre qu'une civilité : le nom n'amorce aucun détecteur et
/// n'est repris que tel quel, avec sa capitale. Aucun mot d'un texte ne
/// commence par ce caractère de contrôle.
const _marqueMetier = '\u0001';

/// Tête d'un patronyme d'état lu derrière une liaison (P2-960) : il n'amorce
/// les détecteurs que dans une seconde lecture, unie à la première.
const _marqueLiaison = '\u0002';
const _cleLiaisons = #ecluseLiaisons;

/// Un mot de cellule qui est un mot courant et non un nom (P2-845) : la liste
/// fermée de `nomsCommunsSujet`, dont aucun mot n'est un patronyme INSEE.
bool _motCourantDeCellule(String mot) {
  const avec = 'àâäéèêëîïôöùûüÿç';
  const sans = 'aaaeeeeiioouuuyc';
  final cle = StringBuffer();
  for (final c in mot.toLowerCase().replaceAll('’', "'").split('')) {
    final i = avec.indexOf(c);
    cle.write(i < 0 ? c : sans[i]);
  }
  return nomsCommunsSujet.contains(cle.toString());
}

/// Noms communs d'objets qu'une colonne « Nom » de stock contient (P2-902).
/// Liste fermée, au pluriel pour ne pas rencontrer un patronyme ; le coût est
/// une personne ainsi nommée, non rattrapée en minuscules plus loin.
final _motDeCellule = RegExp(
    r"\p{Lu}[\p{L}\p{M}]{2,}(?:['’-]\p{L}[\p{L}\p{M}]*)*",
    unicode: true);

const _objetsDeCellule = {
  'gants', 'insuline', 'compresses', 'seringues', 'pansements', 'lingettes', //
  'perfusions',
};

/// Les détecteurs par défaut, avec un [NameDetector] amorcé par [patronymes]
/// (établis par les pièces du dossier) et [fournis] (liste de l'application,
/// P2-243). `NomMinusculesDetector` est amorcé par les établis et par
/// [listeEnMinuscules] (P2-1606) : la liste fournie, moins les noms qu'une
/// application déclare « déjà masqués » (le sas, qui passe par les deux
/// canaux et garde sa propre règle, P2-1279).
List<Detector> _detecteursAvecPatronymes(Set<String> patronymes,
        [Set<String> fournis = const {},
        Set<String> formesVerbales = const {},
        Set<String>? enMinuscules,
        Set<String> listeEnMinuscules = const {}]) =>
    [
      for (final detecteur in Ecluse.defaultDetectors)
        if (detecteur is LegacyDetectorAdapter && detecteur.name == 'nom')
          LegacyDetectorAdapter(
            NameDetector(knownSurnames: {...patronymes, ...fournis}),
            DetectorTier.reference,
            name: 'nom',
          )
        else if (detecteur is LegacyDetectorAdapter &&
            detecteur.name == 'nom_minuscules')
          LegacyDetectorAdapter(
            _SansReprise(NomMinusculesDetector(
              // Clés composées de P2-440 : décomposées, comme pour `NameDetector`.
              // P2-1606 : la liste de l'application amorce aussi la lecture en
              // minuscules ; sans liste, l'ensemble est celui d'avant.
              knownSurnames: {
                ...NameDetector.etatsDePatronymes(enMinuscules ?? patronymes)
                    .tete,
                ...listeEnMinuscules,
              },
              formesVerbales: formesVerbales,
              nomsDeListe: listeEnMinuscules,
            )),
            DetectorTier.reference,
            name: 'nom_minuscules',
          )
        else
          detecteur,
    ];

/// P2-1105 : dans la lecture sans reprise, `NomMinusculesDetector` ne rend
/// plus la mention seule (confiance 0,6) d'un mot grammatical.
final class _SansReprise implements EntityDetector {
  const _SansReprise(this._base);

  final EntityDetector _base;

  @override
  EntityType get type => _base.type;

  @override
  List<DetectedEntity> detect(String text) => [
        for (final e in _base.detect(text))
          if (e.confidence != 0.6 || !repriseEcartee(e.value)) e,
      ];
}

/// [base] dont les détecteurs de noms ne rendent plus un marqueur seul
/// (« née », « Madame » d'une cellule, P2-902). Le marqueur reste connu d'eux :
/// le nom qui le suit (« Nee Quorvel ») est toujours repéré.
List<Detector> _sansMarqueursSeuls(
        List<Detector> base, Set<String> marqueurs) =>
    marqueurs.isEmpty
        ? base
        : [
            for (final detecteur in base)
              if (detecteur is LegacyDetectorAdapter &&
                  (detecteur.name == 'nom' ||
                      detecteur.name == 'nom_minuscules'))
                _SansMarqueurs(detecteur, marqueurs)
              else
                detecteur,
          ];

final class _SansMarqueurs implements Detector {
  const _SansMarqueurs(this._base, this._marqueurs);

  final Detector _base;
  final Set<String> _marqueurs;

  @override
  DetectorTier get tier => _base.tier;

  @override
  String get name => _base.name;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async => [
        for (final e in await _base.detect(text))
          if (!_marqueurs.contains(e.value.toLowerCase())) e,
      ];
}

/// P2-1129 : [_base], dont les lectures sont gardées le temps d'un appel.
final class _Memorise implements Detector {
  const _Memorise(this._base);

  final Detector _base;

  @override
  DetectorTier get tier => _base.tier;

  @override
  String get name => _base.name;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) =>
      memoireDuMoteur(_base, text.raw, () => _base.detect(text),
          empreinte: (lues) => [
                for (final e in lues)
                  '${e.type.name}:${e.start}:${e.end}:${e.confidence}:'
                      '${e.value}:${e.tier}:${e.provenance}',
              ].join('|'));
}

/// [base] avec le détecteur de dates de naissance remplacé par sa version à
/// date de référence (P2-475) ; les autres sont repris tels quels.
List<Detector> _detecteursDates(List<Detector> base, ReferenceDate reference) =>
    [
      for (final detecteur in base)
        if (detecteur is LegacyDetectorAdapter &&
            detecteur.name == 'date_naissance')
          LegacyDetectorAdapter(
            DateNaissanceDetector(reference: reference),
            DetectorTier.pattern,
            name: 'date_naissance',
          )
        else
          detecteur,
    ];

/// Refuse une date qui n'existe pas (P2-475) : mal formée, elle désactiverait
/// la règle sans le dire (règle 4). Le message ne cite aucune composante.
void _verifieDateDeReference(ReferenceDate? date) {
  if (date == null) return;
  final (annee, mois, jour) = date;
  BirthDate(annee, mois, jour);
}

/// Levée par `Ecluse.redact(refuseSecrets: true)` quand le texte contient au
/// moins un secret. Le message ne reproduit jamais le secret.
final class SecretsRefusedException implements Exception {
  const SecretsRefusedException(this.count);

  /// Nombre d'occurrences de secrets détectées.
  final int count;

  @override
  String toString() => 'SecretsRefusedException: $count secret(s) détecté(s) ; '
      'envoi refusé (mode strict).';
}
