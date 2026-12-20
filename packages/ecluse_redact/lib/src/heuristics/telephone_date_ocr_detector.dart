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

  static bool _estLettreOcr(int c) =>
      c == 0x4F || c == 0x6F || c == 0x6C || c == 0x49;

  /// Texte relu : même longueur que [text]. Vide (`null`) si aucun jeton n'est
  /// à relire.
  static String? _relu(String text) {
    final unites = text.codeUnits;
    List<int>? sortie;
    for (final m in _jeton.allMatches(text)) {
      var lettres = false;
      var pur = true;
      for (var i = m.start; i < m.end; i++) {
        final c = unites[i];
        if (_estLettreOcr(c)) {
          lettres = true;
        } else if (c < 0x30 || c > 0x39) {
          pur = false;
          break;
        }
      }
      if (!pur || !lettres) continue;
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

  @override
  List<DetectedEntity> detect(String text) {
    final lu = _relu(text);
    if (lu == null) return const [];
    final sortie = <DetectedEntity>[];
    for (final e in [
      ...const TelephoneDetector().detect(lu),
      ...const DateNaissanceDetector().detect(lu),
    ]) {
      if (lu.substring(e.start, e.end) == text.substring(e.start, e.end)) {
        continue;
      }
      sortie.add(DetectedEntity(
        type: e.type,
        start: e.start,
        end: e.end,
        value: text.substring(e.start, e.end),
        confidence: confidence,
        provenance: Provenance.lectureOcr,
      ));
    }
    return sortie..sort((a, b) => a.start - b.start);
  }
}
