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

  /// Texte relu : même longueur que [text]. Vide (`null`) si aucun jeton n'est
  /// à relire.
  static String? _relu(String text) {
    final unites = text.codeUnits;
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
      // P2-846 : un mot fait de lettres seules et plus court que deux
      // caractères (« l' », « l ») ou le pronom « Il » n'est pas un groupe de
      // chiffres : aucun groupe d'un numéro ou d'une date n'est une lettre
      // isolée, et « Il » collait un faux « 11 » derrière une date sans année
      // ou un numéro étranger (sondes de #1327). « ll », « lO » et « II »,
      // eux, restent lus.
      if (!chiffre && (m.end - m.start < 2 || m.group(0) == 'Il')) continue;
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
      if (e.type == EntityType.telephone && !_annonce(text, e.start)) continue;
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
