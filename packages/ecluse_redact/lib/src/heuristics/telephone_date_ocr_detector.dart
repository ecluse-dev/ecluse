import 'package:ecluse_core/ecluse_core.dart';

import 'date_naissance_detector.dart';
import 'telephone_detector.dart';

/// Téléphone ou date de naissance lu avec des **lettres d'OCR** à la place de
/// chiffres (P2-826, § 5 de `agent/specs/P2-824.md`) : « O » ou « o » pour 0,
/// « l » ou « I » pour 1.
///
/// Pourquoi : tout numéro français commence par 0, donc par la lettre la plus
/// souvent confondue (« O6 39 98 … »). Les détecteurs de [TelephoneDetector] et
/// de [DateNaissanceDetector] exigent des chiffres : avec une seule lettre, 500
/// phrases sur 500 laissaient au moins un caractère en clair pour chacune des
/// quatre formes mesurées (« Téléphone : », « Joindre … au », « Date de
/// naissance : », « né le »), alors que les mêmes phrases en chiffres étaient
/// toutes masquées. Un numéro mal lu n'est pas moins sensible.
///
/// **Méthode** : une copie de même longueur du texte où seuls les jetons
/// entièrement faits de chiffres et de ces quatre lettres sont relus comme des
/// chiffres. Un mot ordinaire (« Iode », « Oral », « Il y a ») contient une
/// autre lettre et n'est jamais touché. Les détecteurs existants jugent cette
/// copie, libellé compris ; les positions sont celles du texte d'origine.
/// **Le texte n'est jamais réécrit** : la valeur gardée est l'écriture
/// d'origine, la table de restauration aussi (invariant 3).
///
/// Un téléphone n'est relu que derrière un mot d'annonce (« tél », « portable »,
/// « joindre »… : [_annonceTelephone]) ; une date, comme en chiffres, que
/// derrière son libellé ou « né le » (règle de [DateNaissanceDetector]).
///
/// Une entité n'est gardée que si la relecture a changé au moins un caractère
/// de son étendue : sans lettre d'OCR, rien ne change (les détecteurs stricts
/// jugent, sortie identique à `main`).
///
/// Sortie : confiance 0,3 et [Provenance.lectureOcr] (l'avertissement
/// « à vérifier » en dépend), jamais de valeur dans un message. Les autres
/// confusions (« S » pour 5, « B » pour 8) ne sont pas lues. Détecteur pur.
final class TelephoneDateOcrDetector implements EntityDetector {
  const TelephoneDateOcrDetector();

  @override
  EntityType get type => EntityType.telephone;

  /// Confiance des numéros relus : la valeur peut être fausse, le masquage
  /// tient.
  static const double confidence = 0.3;

  static final RegExp _jeton = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  /// Mot d'annonce d'un téléphone, cherché sur la même ligne, dans les 60
  /// caractères qui précèdent. Sans lui, une suite de lettres et de chiffres
  /// qui a la forme d'un numéro est le plus souvent une référence : le témoin
  /// durci de P2-268 passait de 0,1 % à 8,1 % de documents touchés sans cette
  /// condition. Liste fermée.
  static final RegExp _annonceTelephone = RegExp(
      r'(?:t[ée]l|portable|mobile|fixe|gsm|fax|joindre|appel|contact|'
      r'num[ée]ro|coordonn)',
      caseSensitive: false);

  static bool _annonce(String text, int start) {
    var debut = start > 60 ? start - 60 : 0;
    // Rien ne précède un numéro placé au tout début du texte : pas de mot
    // d'annonce possible (et `lastIndexOf` refuse un index négatif).
    if (start == 0) return false;
    final nl = text.lastIndexOf('\n', start - 1);
    if (nl >= debut) debut = nl + 1;
    return _annonceTelephone.hasMatch(text.substring(debut, start));
  }

  static bool _estLettreOcr(int c) =>
      c == 0x4F || c == 0x6F || c == 0x6C || c == 0x49;

  /// Jeton « Il » (pronom) suivi d'un blanc et d'un mot en minuscules : « Il
  /// rappellera », « Il pèse ». Il peut être aussi le groupe « 11 » d'un
  /// numéro abîmé, d'où [detect].
  static final RegExp _ilAmbigu =
      RegExp(r'(?<![\p{L}\p{N}])Il(?=[ \u00A0]+\p{Ll})', unicode: true);

  /// Texte relu : même longueur que [text]. Vide (`null`) si aucun jeton n'est
  /// à relire. Avec [lireIlAmbigu] faux, le « Il » de [_ilAmbigu] n'est pas
  /// relu.
  static String? _relu(String text, {required bool lireIlAmbigu}) {
    final unites = text.codeUnits;
    final ambigus = <int>{
      if (!lireIlAmbigu)
        for (final m in _ilAmbigu.allMatches(text)) m.start
    };
    List<int>? sortie;
    for (final m in _jeton.allMatches(text)) {
      var lettres = false;
      var chiffre = false;
      var pur = true;
      for (var i = m.start; i < m.end; i++) {
        final c = unites[i];
        if (_estLettreOcr(c)) {
          lettres = true;
        } else if (c < 0x30 || c > 0x39) {
          pur = false;
          break;
        } else {
          chiffre = true;
        }
      }
      if (!pur || !lettres) continue;
      // P2-846 : une lettre isolée (« l' », « l ») n'est pas un groupe de
      // chiffres : aucun groupe d'un numéro ou d'une date n'est une lettre
      // seule. « ll », « lO » et « II » restent lus.
      if (!chiffre && m.end - m.start < 2) continue;
      if (ambigus.contains(m.start)) continue;
      sortie ??= List<int>.of(unites);
      for (var i = m.start; i < m.end; i++) {
        final c = unites[i];
        if (_estLettreOcr(c)) {
          sortie[i] = (c == 0x4F || c == 0x6F) ? 0x30 : 0x31;
        }
      }
    }
    return sortie == null ? null : String.fromCharCodes(sortie);
  }

  static List<DetectedEntity> _juge(String lu) => [
        ...const TelephoneDetector().detect(lu),
        ...const DateNaissanceDetector().detect(lu),
      ];

  @override
  List<DetectedEntity> detect(String text) {
    final lu = _relu(text, lireIlAmbigu: false);
    final ambigus = [for (final m in _ilAmbigu.allMatches(text)) m];
    // Rien à relire : sortie immédiate, comme avant P2-846.
    if (lu == null && ambigus.isEmpty) return const [];
    final sortie = <DetectedEntity>[];

    void garde(DetectedEntity e) {
      if (e.type == EntityType.telephone && !_annonce(text, e.start)) return;
      sortie.add(DetectedEntity(
        type: e.type,
        start: e.start,
        end: e.end,
        value: text.substring(e.start, e.end),
        confidence: confidence,
        provenance: Provenance.lectureOcr,
      ));
    }

    final jugees = _juge(lu ?? text);
    for (final e in jugees) {
      if ((lu ?? text).substring(e.start, e.end) ==
          text.substring(e.start, e.end)) {
        continue;
      }
      garde(e);
    }

    // P2-846 : « Il rappellera » n'est pas « 11 rappellera ». Mais le dernier
    // groupe d'un numéro français abîmé peut s'écrire « Il » devant un mot
    // en minuscules (« au 06 39 98 12 Il pour le suivi »). Relu avec ce « Il »,
    // un téléphone n'est gardé que si, sans lui, aucun jugement ne commence au
    // même endroit (un numéro étranger de longueur variable est déjà jugé :
    // le « Il » n'en fait pas partie) ; une date ne l'est jamais (« né le
    // 3 avril. Il pèse »).
    if (ambigus.isNotEmpty) {
      final avec = _relu(text, lireIlAmbigu: true)!;
      for (final e in _juge(avec)) {
        if (e.type != EntityType.telephone) continue;
        if (!ambigus.any((m) => e.start <= m.start && m.end <= e.end)) {
          continue;
        }
        if (jugees.any((j) => j.start == e.start)) continue;
        if (avec.substring(e.start, e.end) == text.substring(e.start, e.end)) {
          continue;
        }
        garde(e);
      }
    }
    return sortie..sort((a, b) => a.start - b.start);
  }
}
