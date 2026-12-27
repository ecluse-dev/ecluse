import '../detection/detector.dart';
import '../detection/detector_tier.dart';
import '../detection/normalized_text.dart';
import '../digit_compaction.dart';
import '../entity.dart';
import '../luhn.dart';
import 'rpps_detector.dart' show dansUneEmpreinte;

/// Détecteur de numéros FINESS — identifiant national d'établissement de
/// santé français (Fichier National des Établissements Sanitaires et
/// Sociaux).
///
/// Structure : 9 chiffres, dont le dernier est une clé de contrôle Luhn
/// mod 10 (source : documentation SNDS / Health Data Hub) — le même
/// algorithme que `RppsDetector`, réutilisé ici sans duplication.
///
/// **Collision structurelle avec le SIREN** (identifiant d'entreprise
/// français, 9 chiffres, même Luhn) : la validation structurelle ne peut
/// **pas** distinguer un FINESS d'un SIREN — contrairement au NIR/RPPS/IBAN,
/// dont les structures sont uniques. Ce détecteur ne prétend pas résoudre
/// cette ambiguïté par la structure ; il gradue la confiance selon la
/// présence d'un indice de contexte (« FINESS » à proximité) : confiance
/// haute si présent, basse sinon (collision SIREN assumée). Un SIREN
/// capté par erreur à confiance basse est un sur-masquage d'un identifiant
/// d'organisation, pas une fuite — coût acceptable (cf. `LIMITES.md` § 1).
///
/// Le préfixe département (2 premiers chiffres) n'est délibérément **pas**
/// vérifié, même comme signal doux : le format outre-mer reste incertain
/// (sources contradictoires) et le modèle de confiance de ce détecteur est
/// déjà entièrement défini par Luhn + contexte — ajouter une vérification
/// de préfixe non branchée sur une décision réelle serait du code mort.
///
/// **SIREN nommé (P2-248).** Quand le texte appelle le nombre « SIREN » ou
/// « SIRET » (même fenêtre de 40 caractères que le mot « FINESS », avant ou
/// après), l'entité est de type [EntityType.siren], à confiance haute : le
/// mot lève l'ambiguïté que la structure ne peut pas lever, et le SIREN d'un
/// entrepreneur individuel désigne une personne, donc il reste **masqué**. Si
/// le mot « FINESS » est aussi dans la fenêtre (deux mots contradictoires), le
/// mot le plus **proche** du nombre décide, à égalité la lecture « établissement
/// de santé » (P2-346). « RCS », « Kbis », « registre du commerce », « société »
/// et « entreprise » nomment aussi un SIREN (P2-346).
/// Sans aucun de ces mots, rien ne change : FINESS à confiance basse.
///
/// **SIRET nommé (P2-259).** Quatorze chiffres (collés, ou groupés « 3 3 3 5 »)
/// à moins de 40 caractères du mot « SIRET » sont masqués en entier, type
/// [EntityType.siren] : le SIRET contient le SIREN, qui désigne une personne
/// quand il s'agit d'un entrepreneur individuel (décision du 23 novembre).
/// Clé de Luhn sur les quatorze chiffres juste : confiance haute ; fausse :
/// confiance [confianceSiretCleFausse] (0,3), que `Ecluse.redact` accompagne de
/// l'avertissement « identifiant à clé invalide masqué : à vérifier ». Sans le
/// mot « SIRET » (P2-323, décision du 27 novembre), quatorze chiffres de clé
/// **juste** sont masqués aussi, à confiance 0,5, avec l'avertissement « à
/// vérifier » de `Ecluse.redact` : environ une référence de quatorze chiffres
/// sur dix passe Luhn (P2-311), c'est un sur-masquage assumé, jamais une fuite.
/// Seules les écritures propres d'un SIRET sont masquées sans le mot (collé ou
/// 3-3-3-5) ; une autre écriture (4-4-4-2, suite soudée par la compaction à un
/// nombre voisin) reste signalée sans être masquée. De clé fausse et sans le
/// mot, ils ne sont ni masqués ni signalés (rien ne les distingue d'un nombre
/// ordinaire).
///
/// **Numéro de TVA intracommunautaire (P2-260).** « FR » + clé de deux
/// caractères + SIREN de neuf chiffres (blancs simples admis entre les
/// groupes) : masqué en entier, type [EntityType.siren], pour la même raison
/// que le SIREN nommé. La clé se vérifie par calcul, `(12 + 3 × (SIREN mod 97))
/// mod 97` : clé juste (deux chiffres) → confiance haute, sans libellé exigé ;
/// clé fausse ou à lettre → confiance [confianceTvaCleFausse] (0,3), avec
/// l'avertissement « à vérifier » de `Ecluse.redact` ; sans « TVA » ni
/// « intracommunautaire » à moins de 40 caractères, elle est masquée aussi
/// depuis P2-323 (décision du 27 novembre) et l'avertissement dit « sans
/// libellé ». L'entité (treize
/// caractères) l'emporte dans `resolveOverlaps` sur le RPPS de onze chiffres
/// qu'une clé et un SIREN formaient par hasard (6 cas sur 35 au corpus étendu,
/// « FR » restait en clair). Coût : « FR » + onze chiffres dont la clé est
/// juste (1 chance sur 97) qui n'est pas une TVA est masqué : sur-masquage,
/// jamais une fuite.
final class FinessDetector implements Detector {
  const FinessDetector();

  @override
  DetectorTier get tier => DetectorTier.structural;

  @override
  String get name => 'finess';

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async =>
      _detectSync(text.raw);

  /// Mêmes entités que [detect], mais **sans** l'écart d'un candidat qui finit
  /// au milieu d'une date complète (P2-309) : sert à mesurer ce que cette
  /// garde écarte, jamais à masquer.
  static List<DetectedEntity> detectSansGardeDate(String text) =>
      _detectSync(text, null, null, null, false);

  /// Entités de [detect] (avec la garde), en version synchrone : référence de
  /// la comparaison de P2-309.
  static List<DetectedEntity> detectSansGardeDateReference(String text) =>
      _detectSync(text);

  /// 9 chiffres exacts après `DigitCompaction` (espacements irréguliers
  /// déjà neutralisés), sans tolérance de séparateur additionnelle dans le
  /// motif lui-même : tolérer un point/tiret par chiffre (comme le fait
  /// `NirDetector`) rouvrirait une fenêtre de 9 chiffres valide à
  /// l'intérieur d'un NIR ou RPPS **pointé**, puisque `DigitCompaction` ne
  /// neutralise que les espaces, jamais la ponctuation.
  static final RegExp _candidate = RegExp(r'(?<![0-9])[0-9]{9}(?![0-9])');

  /// Écriture groupée usuelle d'un FINESS, « 12 345 678 9 » (2-3-3-1), avec
  /// une espace simple entre les groupes (P2-174).
  ///
  /// Pourquoi un second motif : sans nombre voisin, la compaction ramène
  /// cette écriture à neuf chiffres collés et [_candidate] suffit. Mais suivi
  /// d'une date, d'un âge ou d'une quantité (`12 345 678 9 12/03/2024`), la
  /// compaction soude le voisin, [_candidate] voit onze chiffres et rejette :
  /// le FINESS partait en clair (312 cas sur 800 au témoin
  /// `bench/generate_corpus_identifiant_suivi.py`). Ce motif n'est cherché que
  /// sur le texte d'origine et sur le texte régularisé, où les espaces
  /// subsistent. Groupement **strict** et espace seule : un point ou un tiret
  /// rouvrirait la fenêtre de neuf chiffres dans un NIR ou un RPPS pointé
  /// (voir [_candidate]) ; les groupes d'un NIR (1-2-2-2-3-3-2), d'un RPPS
  /// (5-5-1) ou d'un IBAN (par 4) n'ont pas cette forme.
  static final RegExp _candidateGroupe =
      RegExp(r'(?<![0-9])[0-9]{2} [0-9]{3} [0-9]{3} [0-9](?![0-9])');

  /// Écriture groupée « 031 051 832 » (3-3-3), espace simple entre les groupes
  /// (P2-383).
  ///
  /// Pourquoi : précédé d'un nombre ou d'une date (« 9051 031 051 832 »,
  /// « 12/03/2026 031 051 832 »), la compaction soude le nombre voisin et les
  /// trois groupes en une suite de douze chiffres ou plus, que [_candidate]
  /// rejette (garde de bord) ; aucun autre motif ne lisait cette écriture. La
  /// mesure P2-381 (`Ecluse.redact`, graine 42) : 769 documents sur 840 en
  /// clair, quel que soit le séparateur. Le motif ne prend que les trois
  /// groupes : le nombre qui précède n'est jamais avalé (restauration et
  /// entités voisines intactes, décision 41). Comme [_candidateGroupe],
  /// groupement **strict** et espace seule, et la clé de Luhn s'applique : un
  /// nombre à neuf chiffres en trois groupes dont la clé est fausse
  /// (téléphone, montant) n'est pas masqué. Un montant dont les trois derniers
  /// groupes passent Luhn (un cas sur dix) est masqué à confiance basse :
  /// sur-masquage assumé, comme pour neuf chiffres collés.
  ///
  /// Un quatrième groupe de trois ou cinq chiffres (code postal, montant) est
  /// lu par [_candidateGroupe333Suivi] depuis P2-403, dans un second passage :
  /// un seul `allMatches` ne rend pas de matchs qui se chevauchent, et
  /// « 961 744 518 705 » masquait « 744 518 705 » (un FINESS lu aujourd'hui)
  /// derrière « 961 744 518 », de clé fausse. Un nombre voisin de un, deux ou
  /// quatre chiffres (âge, date, année) n'écarte rien.
  static final RegExp _candidateGroupe333 = RegExp(
    r'(?<![0-9])[0-9]{3} [0-9]{3} [0-9]{3}(?![0-9])'
    r'(?!(?: [0-9]{3}| [0-9]{5})(?![0-9]))',
  );

  /// Les mêmes trois groupes quand un quatrième groupe de trois ou cinq
  /// chiffres les suit (P2-403) : « 137 535 563 25000 » (code postal),
  /// « 400 206 793 150 euros » (montant). Seul le SIRET de clé juste, que le
  /// motif SIRET masque en entier, est écarté (voir [_debutDunSiretJuste]).
  static final RegExp _candidateGroupe333Suivi = RegExp(
    r'(?<![0-9])[0-9]{3} [0-9]{3} [0-9]{3}(?![0-9])'
    r'(?=(?: [0-9]{3}| [0-9]{5})(?![0-9]))',
  );

  /// Vrai si les neuf chiffres groupés « 732 829 320 » de [start, end) sont
  /// suivis d'un cinquième groupe qui fait, avec eux, un SIRET écrit en 3-3-3-5
  /// de clé de Luhn juste (P2-403).
  ///
  /// Avant P2-403, le motif 3-3-3 refusait tout nombre suivi d'un groupe de
  /// trois ou cinq chiffres : un FINESS suivi d'un code postal ou d'un montant
  /// (« 137 535 563 25000 », « 400 206 793 150 euros ») partait en clair. Seul
  /// le SIRET de clé juste, que le motif SIRET masque en entier, reste écarté
  /// ici. Un IBAN groupé ou un montant « 1 234 567 890 123 » dont les trois
  /// premiers groupes passent Luhn (un cas sur dix) est désormais masqué à
  /// confiance basse : sur-masquage assumé, jamais une fuite.
  static bool _debutDunSiretJuste(String raw, int start, int end) {
    if (end - start != 11 || end + 6 > raw.length) return false;
    final suite = raw.substring(end, end + 6);
    if (!RegExp(r'^ [0-9]{5}$').hasMatch(suite)) return false;
    if (end + 6 < raw.length && RegExp(r'[0-9]').hasMatch(raw[end + 6])) {
      return false;
    }
    return isLuhnValid(raw.substring(start, end + 6).replaceAll(' ', ''));
  }

  /// Fenêtre de recherche du mot-clé de contexte, en caractères de chaque
  /// côté du match (sur le texte brut).
  static const int _contextWindow = 40;

  /// Seul indice de contexte nécessaire : les variantes du §2 du spec
  /// (« FINESS », « N° FINESS », « n°FINESS », « établissement … FINESS »)
  /// contiennent toutes littéralement cette sous-chaîne, insensible à la
  /// casse — pas besoin de pliage d'accents ici.
  static const String _contextKeyword = 'finess';

  /// Mots qui nomment un SIREN (« SIRET » : son préfixe de neuf chiffres), et
  /// ceux qui désignent un registre d'entreprises ou une entreprise (P2-346) :
  /// « RCS », « Kbis », « registre du commerce », « société », « entreprise ».
  /// Un FINESS identifie un établissement de santé, jamais une société : un
  /// nombre de neuf chiffres d'une clé juste à côté d'un de ces mots est
  /// l'identifiant de l'entreprise. Le type change (SIREN, confiance haute),
  /// **le nombre reste masqué** : un FINESS qu'on lirait à tort comme un SIREN
  /// serait masqué tout autant. Le mot décide par sa **distance** au nombre
  /// quand le mot « FINESS » est aussi dans la fenêtre (voir [_lectureDuNombre]).
  static final RegExp _sirenKeyword = RegExp(
    // Pas de `\b` : Dart ne compte pas « é » parmi les lettres d'un mot.
    r'siren|siret|(?<![a-zà-ÿ])rcs(?![a-zà-ÿ])|(?<![a-zà-ÿ])kbis(?![a-zà-ÿ])|'
    r'registre du commerce|(?<![a-zà-ÿ])soci[ée]t[ée]s?(?![a-zà-ÿ])|'
    r'(?<![a-zà-ÿ])entreprises?(?![a-zà-ÿ])',
  );

  /// Quatorze chiffres d'un SIRET, collés après compaction (P2-259).
  static final RegExp _siretCandidate = RegExp(r'(?<![0-9])[0-9]{14}(?![0-9])');

  /// Écriture groupée « 732 829 320 00124 » (3-3-3-5), espace simple : comme
  /// [_candidateGroupe], pour qu'un nombre voisin soudé par la compaction ne
  /// fasse pas rejeter le SIRET.
  static final RegExp _siretGroupe =
      RegExp(r'(?<![0-9])[0-9]{3} [0-9]{3} [0-9]{3} [0-9]{5}(?![0-9])');

  /// Écriture propre d'un SIRET : quatorze chiffres collés, ou « 732 829 320
  /// 00009 » (3-3-3-5, espaces simples), lue sur le texte d'origine (P2-323).
  static final RegExp _formeSiret =
      RegExp(r'^(?:[0-9]{14}|[0-9]{3} [0-9]{3} [0-9]{3} [0-9]{5})$');

  /// Confiance d'un SIRET nommé dont la clé de Luhn est fausse (P2-259) : la
  /// même que les autres identifiants à clé invalide masqués à tort permis.
  static const double confianceSiretCleFausse = 0.3;

  /// « FR » + clé (deux caractères) + SIREN, avec au plus un blanc simple (espace
  /// ou insécable) entre « FR », la clé et chaque groupe de trois chiffres
  /// (P2-260). Lu sur le texte d'origine, hors compaction.
  static final RegExp _tvaCandidate = RegExp(
    r'(?<![0-9A-Za-z])[Ff][Rr][ \u00A0\u202F]?[0-9A-Za-z]{2}'
    r'[ \u00A0\u202F]?[0-9]{3}[ \u00A0\u202F]?[0-9]{3}[ \u00A0\u202F]?[0-9]{3}'
    r'(?![0-9A-Za-z])',
  );

  /// Libellé qui annonce une TVA : le mot « TVA » entier ou « intracommunautaire ».
  static final RegExp _tvaLibelle = RegExp(r'\btva\b|intracommunautaire');

  /// Confiance d'une TVA à clé fausse derrière son libellé (P2-260).
  static const double confianceTvaCleFausse = 0.3;

  /// Luhn OK + indice de contexte à proximité.
  static const double _highConfidence = 0.9;

  /// Luhn OK seul, sans contexte — collision SIREN assumée.
  static const double _lowConfidence = 0.5;

  /// Blanc ou séparateur facultatif, puis groupe de un à trois caractères parmi
  /// chiffres et confusions d'OCR (o, O, l, I) dont au moins une lettre, collé
  /// à la suite d'un FINESS sans contexte (P2-276).
  static final RegExp _suiteAbimee = RegExp(
    r'[\s\u00A0\u202F.\-/]?(?=[0-9oOlI]{0,2}[oOlI])[0-9oOlI]{1,3}'
    r'(?![0-9A-Za-z])',
  );

  /// Empans des FINESS sans contexte que la garde « suite abîmée » (P2-276) a
  /// écartés (bornes dans [text], jamais la valeur). `Ecluse.redact` en tire un
  /// avertissement « à vérifier » : une garde ne rend jamais une donnée
  /// silencieuse (principe du 26 novembre, point 0 ; P2-304).
  static List<({int start, int end})> ecartes(String text) {
    final ecartes = <({int start, int end})>[];
    _detectSync(text, ecartes);
    return ecartes;
  }

  /// Empans des quatorze chiffres de **clé de Luhn juste** sans le mot « siret »
  /// dans la fenêtre (P2-307, principe du 26 novembre, point 0) : un SIRET
  /// d'entrepreneur individuel identifie une personne, et le texte ne le dit
  /// pas. Depuis P2-323 (décision du 27 novembre), le détecteur les **masque**
  /// (confiance 0,5) ; cette liste reste celle de l'avertissement « à vérifier ».
  /// Quatorze chiffres de clé fausse ne sont pas rendus : rien ne les distingue
  /// d'un nombre ordinaire. Bornes seulement, jamais la valeur.
  static List<({int start, int end})> ecartesSiret(String text) {
    final ecartes = <({int start, int end})>[];
    _detectSync(text, null, ecartes);
    return ecartes;
  }

  /// Empans des SIRET **de clé juste, écrits comme un SIRET** (quatorze chiffres
  /// collés ou « 732 829 320 00009 » en 3-3-3-5), avec ou sans le mot « siret »
  /// (P2-324). `AdresseDetector` s'en sert pour ne pas lire les cinq derniers
  /// chiffres d'un tel SIRET, suivis d'un mot, comme un code postal et une
  /// commune : l'« adresse » (20 caractères) était plus longue que le SIRET (17)
  /// et gagnait dans `resolveOverlaps`, ce qui laissait le SIREN en clair.
  /// Bornes seulement, jamais la valeur ; mêmes empans que ceux des SIRET que
  /// [detect] masque à confiance 0,5 ou 0,9.
  static List<({int start, int end})> siretsDeCleJuste(String text) {
    final empans = <({int start, int end})>[];
    _detectSync(text, null, null, null, true, empans);
    return empans;
  }

  /// Empans des numéros de TVA (« FR » + clé + SIREN) à clé fausse ou à lettre
  /// sans libellé « TVA » ni « intracommunautaire » dans la fenêtre (P2-307).
  /// Depuis P2-323 (décision du 27 novembre), le détecteur les **masque**
  /// (confiance 0,3) ; cette liste reste celle de l'avertissement « à vérifier ».
  /// Bornes seulement, jamais la valeur.
  static List<({int start, int end})> ecartesTva(String text) {
    final ecartes = <({int start, int end})>[];
    _detectSync(text, null, null, ecartes);
    return ecartes;
  }

  static List<DetectedEntity> _detectSync(
    String raw, [
    List<({int start, int end})>? ecartes,
    List<({int start, int end})>? ecartesSiret,
    List<({int start, int end})>? ecartesTva,
    bool ecarteDevantDate = true,
    List<({int start, int end})>? siretsJustes,
  ]) {
    final compaction = DigitCompaction(raw, ecarteDevantDate: ecarteDevantDate);
    final results = <DetectedEntity>[];
    final vus = <(int, int)>{};
    final candidats = [
      ...compaction.candidates(_candidate),
      ...compaction.candidates(_candidateGroupe),
      ...compaction.candidates(_candidateGroupe333),
      ...compaction.candidates(_candidateGroupe333Suivi),
    ]..sort((a, b) => a.start - b.start);
    for (final match in candidats) {
      final digits = match.text.replaceAll(' ', '');
      if (!isLuhnValid(digits)) continue;

      final start = match.start;
      final end = match.end;
      if (!vus.add((start, end))) continue;
      // Les trois premiers groupes d'un SIRET de clé juste sont son SIREN, que
      // l'entité SIRET (plus longue) masque déjà : pas de FINESS en double.
      if (_debutDunSiretJuste(raw, start, end)) continue;
      final (hasContext, siren) = _lectureDuNombre(raw, start, end);
      // Sans contexte, neuf chiffres suivis d'un groupe court à lettre de
      // confusion d'OCR (« 697 296 556 I1 ») sont un identifiant plus long
      // (P2-276). Avec contexte ou mot SIREN, la suite ne compte pas.
      if (!hasContext &&
          !siren &&
          _suiteAbimee.matchAsPrefix(raw, end) != null) {
        ecartes?.add((start: start, end: end));
        continue;
      }
      results.add(
        DetectedEntity(
          type: siren ? EntityType.siren : EntityType.finess,
          start: start,
          end: end,
          value: raw.substring(start, end),
          confidence: (hasContext || siren) ? _highConfidence : _lowConfidence,
        ),
      );
    }
    final siretVus = <(int, int)>{};
    final siret = [
      ...compaction.candidates(_siretCandidate),
      ...compaction.candidates(_siretGroupe),
    ]..sort((a, b) => a.start - b.start);
    for (final match in siret) {
      if (!siretVus.add((match.start, match.end))) continue;
      final juste = isLuhnValid(match.text.replaceAll(' ', ''));
      final nomme = _fenetre(raw, match.start, match.end).contains('siret');
      if (!nomme) {
        // Sans le mot « siret », quatorze chiffres de clé fausse restent un
        // nombre ordinaire (rien ne les distingue). De clé juste, ils sont
        // masqués à confiance 0,5 (décision du 27 novembre, P2-323 : le SIRET
        // d'un entrepreneur individuel contient son SIREN) **et** relevés pour
        // l'avertissement « à vérifier » de `Ecluse.redact`.
        if (!juste) continue;
        ecartesSiret?.add((start: match.start, end: match.end));
        // Masqué seulement écrit comme un SIRET : quatorze chiffres collés ou
        // groupés 3-3-3-5. La compaction soude aussi un identifiant et le
        // nombre voisin (« RPPS 12345678901 123 ») ; une telle suite de clé
        // juste (un cas sur dix) passerait pour un SIRET plus long que
        // l'identifiant, qui perdrait le chevauchement (P2-323 : RPPS lu
        // « siren » sur 5 documents du témoin « identifiant suivi »). Elle
        // reste signalée, jamais silencieuse.
        if (!_formeSiret.hasMatch(raw.substring(match.start, match.end))) {
          continue;
        }
      }
      if (juste &&
          _formeSiret.hasMatch(raw.substring(match.start, match.end))) {
        siretsJustes?.add((start: match.start, end: match.end));
      }
      results.add(
        DetectedEntity(
          type: EntityType.siren,
          start: match.start,
          end: match.end,
          value: raw.substring(match.start, match.end),
          confidence: !juste
              ? confianceSiretCleFausse
              : (nomme ? _highConfidence : _lowConfidence),
        ),
      );
    }
    for (final m in _tvaCandidate.allMatches(raw)) {
      final compact = m.group(0)!.replaceAll(RegExp(r'[ \u00A0\u202F]'), '');
      final cle = compact.substring(2, 4);
      final siren = compact.substring(4);
      final cleNumerique = int.tryParse(cle);
      final juste = cleNumerique != null &&
          RegExp(r'^[0-9]{2}$').hasMatch(cle) &&
          cleNumerique == (12 + 3 * (int.parse(siren) % 97)) % 97;
      if (!juste && !_tvaLibelle.hasMatch(_fenetre(raw, m.start, m.end))) {
        // Clé fausse sans libellé : masquée à confiance 0,3 comme avec le
        // libellé (décision du 27 novembre, P2-323), et relevée pour
        // l'avertissement « à vérifier » de `Ecluse.redact`.
        ecartesTva?.add((start: m.start, end: m.end));
      }
      results.add(
        DetectedEntity(
          type: EntityType.siren,
          start: m.start,
          end: m.end,
          value: raw.substring(m.start, m.end),
          confidence: juste ? _highConfidence : confianceTvaCleFausse,
        ),
      );
    }
    // P2-1501 : des chiffres au milieu d'une empreinte ne sont pas un FINESS.
    // Un SIREN nommé, lui, reste lu.
    results.removeWhere((e) =>
        e.type == EntityType.finess && dansUneEmpreinte(raw, e.start, e.end));
    return results;
  }

  /// Lecture d'un nombre de neuf chiffres de clé juste : `(contexte, siren)`.
  ///
  /// `contexte` : un mot de contexte (« FINESS » ou un mot du SIREN) est dans la
  /// fenêtre de [_contextWindow] caractères. `siren` : le nombre est un SIREN.
  /// Un seul des deux mots dans la fenêtre : il décide, comme avant. **Les deux
  /// mots** (P2-346) : le plus **proche** du nombre décide, à égalité le FINESS
  /// (la lecture d'avant). Avant, « FINESS » l'emportait toujours, et le SIREN
  /// voisin d'un FINESS (« la société 732829320 exploite la structure FINESS
  /// 570000125 ») était lu FINESS : 50 cas sur 100 du pendant FINESS. Le type
  /// seul change : le nombre est masqué dans les deux lectures.
  static (bool, bool) _lectureDuNombre(String raw, int start, int end) {
    final debut = (start - _contextWindow).clamp(0, raw.length);
    final fin = (end + _contextWindow).clamp(0, raw.length);
    final fenetre = raw.substring(debut, fin).toLowerCase();
    final a = start - debut;
    final b = end - debut;
    final distanceFiness = _distance(fenetre, _contextKeyword, a, b);
    final distanceSiren = _distance(fenetre, _sirenKeyword, a, b);
    final siren = distanceSiren != null &&
        (distanceFiness == null || distanceSiren < distanceFiness);
    return (distanceFiness != null || distanceSiren != null, siren);
  }

  /// Plus petit écart, en caractères, entre le nombre `[a, b)` et une
  /// occurrence de [motif] dans [fenetre] ; `null` sans occurrence.
  static int? _distance(String fenetre, Pattern motif, int a, int b) {
    int? meilleure;
    for (final m in motif.allMatches(fenetre)) {
      final ecart = m.end <= a ? a - m.end : (m.start >= b ? m.start - b : 0);
      if (meilleure == null || ecart < meilleure) meilleure = ecart;
    }
    return meilleure;
  }

  /// Texte en minuscules dans une fenêtre de [_contextWindow] caractères autour
  /// de `raw[start:end)`, où l'on cherche les mots de contexte.
  static String _fenetre(String raw, int start, int end) {
    final windowStart = (start - _contextWindow).clamp(0, raw.length);
    final windowEnd = (end + _contextWindow).clamp(0, raw.length);
    return raw.substring(windowStart, windowEnd).toLowerCase();
  }
}
