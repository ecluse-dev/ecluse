import '../detector.dart';
import '../digit_compaction.dart';
import '../entity.dart';
import '../luhn.dart';
import 'nir_detector.dart';

/// Détecteur de numéros RPPS — Répertoire Partagé des Professionnels de
/// Santé, l'identifiant national unique des professionnels de santé
/// français (médecins, pharmaciens, infirmiers, etc.).
///
/// Structure : 11 chiffres, dont le dernier est une clé de contrôle
/// calculée selon l'algorithme de Luhn sur le numéro complet.
///
/// Contrairement au NIR, le RPPS n'a pas de structure interne vérifiable
/// (pas de mois, pas de département) : la validation repose uniquement sur
/// la longueur et la clé de Luhn. Un nombre aléatoire de 11 chiffres a
/// environ 10 % de chances de passer Luhn, d'où une confiance de 0.9 et
/// non 1.0 — c'est l'illustration du modèle de confiance graduée d'Écluse.
final class RppsDetector implements EntityDetector {
  const RppsDetector();

  @override
  EntityType get type => EntityType.rpps;

  /// 11 chiffres, séparés au plus par un espace, un point ou un tiret, non
  /// enchâssés dans une séquence de chiffres plus longue.
  ///
  /// S'applique au texte *compacté* par [DigitCompaction] : les blancs
  /// exotiques (NBSP, espace fine insécable, tabulation, espaces multiples)
  /// y ont déjà disparu, comme pour `NirDetector`.
  static final RegExp _candidate = RegExp(
    r'(?<![0-9])[0-9](?:[ .\-]?[0-9]){10}(?![0-9])',
  );

  /// Écritures groupées d'un RPPS, groupement **strict** (P2-384) : 1-2-2-2-2-2
  /// espacé « 1 97 66 10 54 15 », pointé « 1.97.66.10.54.15 », et 5-5-1
  /// « 19766 10541 5 ».
  ///
  /// Pourquoi : précédé d'un nombre ou d'une date (« 6282 1 97 66 10 54 15 »,
  /// « 12/03/2026 19766 10541 5 »), la fenêtre de onze chiffres de [_candidate]
  /// démarre dans le nombre voisin, prend les premiers groupes de
  /// l'identifiant, et le vrai RPPS, déjà passé, n'est plus lu : la clé de
  /// Luhn rejette la fenêtre (en clair) ou, une fois sur dix, l'accepte (masqué
  /// en partie, nombre avalé). Mesure P2-381 (`Ecluse.redact`, graine 42) :
  /// 206 + 112 documents sur 840 en clair ou en partie pour l'espacé, 297 +
  /// 103 pour le pointé, 22 + 4 pour le 5-5-1 après une date. Ces motifs ne
  /// prennent que les onze chiffres de l'identifiant : le nombre qui précède
  /// n'est jamais avalé. La clé de Luhn s'applique comme partout.
  ///
  /// Garde de bord : le premier chiffre n'est pas collé à un chiffre ; pour le
  /// pointé, il n'est pas non plus précédé de « chiffre. » ni suivi de
  /// « .chiffre » (une date pointée « 3.11.22 » suivie d'un téléphone « 06.12… »
  /// ne doit pas livrer onze chiffres). Un téléphone en cinq groupes de deux
  /// n'a pas la forme (un chiffre isolé puis cinq groupes de deux).
  static final List<RegExp> _candidatesGroupes = [
    RegExp(r'(?<![0-9])[0-9](?: [0-9]{2}){5}(?![0-9])'),
    RegExp(r'(?<![0-9])(?<![0-9]\.)[0-9](?:\.[0-9]{2}){5}(?![0-9])(?!\.[0-9])'),
    RegExp(r'(?<![0-9])[0-9]{5} [0-9]{5} [0-9](?![0-9])'),
  ];

  /// Forme syntaxique d'un IBAN FR (mêmes tolérances que
  /// `IbanFrDetector._candidate`), **sans validation de la clé de
  /// contrôle**.
  ///
  /// Un IBAN affiché par blocs de chiffres séparés d'un espace unique a
  /// exactement la forme que tolère [_candidate] (un chiffre puis jusqu'à
  /// dix fois « espace optionnel + chiffre ») : une somme de blocs
  /// consécutifs totalisant 11 chiffres peut passer Luhn par coïncidence.
  /// Quand l'IBAN englobant est lui-même invalide, `IbanFrDetector` ne
  /// produit aucune entité — rien pour départager ce faux positif via
  /// `resolveOverlaps`. Se fier à la seule *forme* (pas à la validité)
  /// écarte le candidat à la source, que l'IBAN soit valide ou non.
  static final RegExp _ibanShapedContext = RegExp(
    r'(?<![A-Za-z0-9])[Ff][Rr][0-9]{2}(?:[ \-./]?[0-9A-Za-z]){23}(?![0-9A-Za-z])',
  );

  /// P2-1841 : « 12/03/1948⇥934853⇥2 » (date, matricule, chambre d'un
  /// tableau) compacté donne onze chiffres, une fois sur dix à clé juste, et la
  /// rangée perdait deux cellules. La garde est étroite : le candidat commence
  /// **dans** une date en chiffres à année 1900 à 2099 (à son jour, son mois ou
  /// son année, selon le séparateur) qu'une tabulation suit, et il déborde
  /// au-delà. Un RPPS coupé par une tabulation ailleurs reste lu ; un RPPS ne
  /// commence pas au milieu d'une date.
  ///
  /// L'écart n'a lieu que si les cellules qui suivent la date ne forment pas
  /// elles-mêmes un RPPS ou un NIR : rien d'autre ne les relit après ce
  /// candidat, et « 4.10.1984⇥8138⇥5501788 » partirait en entier en clair.
  static final RegExp _dateEnCellule =
      RegExp(r'(?<![0-9])[0-9]{1,2}([/.\-])[0-9]{1,2}\1(?:19|20)[0-9]{2} *\t');

  static bool _aChevalSurUneDate(String text, int start, int end) {
    // L'année commence au plus six caractères après le jour : la recherche
    // est bornée, le coût par candidat est constant.
    for (var p = start < 6 ? 0 : start - 6; p <= start; p++) {
      final date = _dateEnCellule.matchAsPrefix(text, p);
      if (date != null && start < date.end && end > date.end) {
        return !_identifiantApres(text, date.end);
      }
    }
    return false;
  }

  /// Devant le premier chiffre : les cases vides et les blancs de toute sorte.
  static const String _avant = '[ \\t\u00A0\u2007\u2009\u202F]{0,8}';

  /// Entre deux chiffres, ce qui peut couper un identifiant, borné lui aussi.
  static const String _entre = '[ .\\-/\t\u00A0\u2007\u2009\u202F]{0,8}';

  /// Onze chiffres à clé de Luhn juste : le coût reste constant.
  static final RegExp _onzeApres =
      RegExp('$_avant([0-9](?:$_entre[0-9]){10})(?![0-9])');

  /// La longueur d'un NIR avec sa clé, Corse comprise.
  static final RegExp _quinzeApres =
      RegExp('$_avant[12](?:$_entre[0-9AB]){14}(?![0-9])');

  static final RegExp _horsChiffre = RegExp(r'[^0-9]');

  static bool _identifiantApres(String text, int position) {
    final onze = _onzeApres.matchAsPrefix(text, position);
    if (onze != null &&
        isLuhnValid(onze.group(1)!.replaceAll(_horsChiffre, ''))) {
      return true;
    }
    final quinze = _quinzeApres.matchAsPrefix(text, position);
    return quinze != null &&
        const NirDetector().detect(quinze.group(0)!).isNotEmpty;
  }

  /// Pas de garde « FINESS suivi d'une date » (P2-306). Neuf chiffres de Luhn
  /// juste, un blanc, deux chiffres puis une date ou « ans » se lisent comme
  /// un FINESS suivi du jour d'une date, mais aussi comme un RPPS écrit en deux
  /// groupes ; rien ne les départage. Une garde de P2-174 écartait ce candidat
  /// et les deux derniers chiffres d'un RPPS partaient en clair (mesure
  /// P2-303 : 39 / 39, 117 caractères sur 468). Décision du mainteneur, « dans
  /// le doute, masquer » : les onze chiffres sont masqués en entier. Coût : un
  /// FINESS suivi d'un jour dont les onze chiffres passent Luhn (un sur dix)
  /// est masqué comme RPPS, jour compris (`LIMITES.md`).

  /// Mêmes entités que [detect], mais **sans** l'écart d'un candidat qui finit
  /// au milieu d'une date complète (`DigitCompaction`). Sert uniquement à
  /// mesurer ce que cette garde écarte (P2-309, principe du 26 novembre,
  /// point 0) : la différence avec [detect] donne les candidats écartés.
  /// Ne produit aucun masquage.
  List<DetectedEntity> detectSansGardeDate(String text) =>
      _detecte(text, ecarteDevantDate: false);

  @override
  List<DetectedEntity> detect(String text) => _detecte(text);

  List<DetectedEntity> _detecte(String text, {bool ecarteDevantDate = true}) {
    final results = <DetectedEntity>[];
    final compaction =
        DigitCompaction(text, ecarteDevantDate: ecarteDevantDate);
    // La forme d'IBAN est cherchée par les mêmes passages que les candidats
    // (P2-174) : sinon un IBAN à blancs irréguliers (insécables, espaces
    // multiples), que le passage régularisé lit maintenant groupe par groupe,
    // n'était plus reconnu comme contexte et l'un de ses blocs de onze
    // chiffres pouvait passer pour un RPPS.
    final ibanShapedRanges = [
      for (final m in compaction.candidates(_ibanShapedContext))
        (m.start, m.end),
    ];
    bool recevable(int start, int end, String digits) {
      if (!isLuhnValid(digits)) return false;
      if (_aChevalSurUneDate(text, start, end)) return false;
      return !ibanShapedRanges.any((r) => start < r.$2 && r.$1 < end);
    }

    // Écritures groupées d'abord (P2-384) : un candidat du motif général qui
    // recouvre l'une d'elles est la fenêtre de onze chiffres décalée sur le
    // nombre voisin, pas un autre identifiant ; il est écarté.
    final groupes = <(int, int)>[];
    for (final motif in _candidatesGroupes) {
      for (final match in compaction.candidates(motif)) {
        final digits = match.text.replaceAll(RegExp(r'[ .\-]'), '');
        if (!recevable(match.start, match.end, digits)) continue;
        if (groupes.contains((match.start, match.end))) continue;
        groupes.add((match.start, match.end));
      }
    }
    for (final match in compaction.candidates(_candidate)) {
      // Positions déjà dans le texte d'origine (invariant d'offsets).
      final start = match.start;
      final end = match.end;
      final digits = match.text.replaceAll(RegExp(r'[ .\-]'), '');
      if (!recevable(start, end, digits)) continue;
      final decale = groupes.any(
        (g) => start < g.$2 && g.$1 < end && (start, end) != g,
      );
      if (decale) continue;
      if (groupes.contains((start, end))) continue; // déjà pris ci-dessus
      results.add(
        DetectedEntity(
          type: EntityType.rpps,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: 0.9,
        ),
      );
    }
    for (final g in groupes) {
      results.add(
        DetectedEntity(
          type: EntityType.rpps,
          start: g.$1,
          end: g.$2,
          value: text.substring(g.$1, g.$2),
          confidence: 0.9,
        ),
      );
    }
    results.sort((a, b) => a.start - b.start);
    return results;
  }
}
