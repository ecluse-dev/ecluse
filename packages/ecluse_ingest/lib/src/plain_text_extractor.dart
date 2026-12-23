import 'dart:convert';

import 'ingest_result.dart';
import 'magic_bytes.dart';

/// Extrait le texte d'un fichier `.txt`/`.md` (et, depuis P2-67, `.csv`, `.tsv`,
/// `.json`, `.html`, `.xml`, lus comme du texte brut).
///
/// Aucun rendu Markdown : la syntaxe brute est déjà le texte que le
/// pipeline doit voir, et interpréter la syntaxe n'ajoute rien à la
/// détection tout en risquant de décaler des offsets pour rien.
///
/// UTF-8 strict, sans repli silencieux vers un autre encodage : un fichier
/// UTF-16 ou Windows-1252 mal décodé en UTF-8 décale les caractères
/// accentués et casse le masquage sans qu'on le voie. On refuse plutôt que
/// de deviner.
IngestResult ingestPlainText(List<int> bytes, IngestFormat format) {
  final binaryMatch = matchKnownBinarySignature(bytes);
  if (binaryMatch != null) {
    return IngestRefused(
      'Le contenu du fichier correspond à un format ${binaryMatch.label}, '
      "pas à du texte brut : incohérence entre l'extension déclarée et le "
      'contenu réel, fichier refusé.',
    );
  }

  if (hasUtf16Bom(bytes)) {
    return const IngestRefused(
      'Fichier encodé en UTF-16, pas en UTF-8 : ré-enregistrez-le en UTF-8 '
      'avant de le déposer.',
    );
  }

  final String text;
  try {
    text = utf8.decode(stripUtf8Bom(bytes));
  } on FormatException {
    return const IngestRefused(
      'Encodage non reconnu (ni UTF-8 ni UTF-16) : ré-enregistrez le '
      'fichier en UTF-8 avant de le déposer.',
    );
  }

  // Un NUL n'a rien à faire dans un fichier texte : c'est presque toujours
  // de l'UTF-16 sans BOM (un octet nul entre chaque lettre), que le décodage
  // UTF-8 accepte sans erreur. Les détecteurs ne trouveraient alors rien.
  if (text.contains('\u0000')) {
    return const IngestRefused(
      'Le fichier contient des caractères NUL : probablement de l\'UTF-16 '
      'sans BOM ou un fichier binaire. Ré-enregistrez-le en UTF-8 avant de '
      'le déposer.',
    );
  }

  if (_tropDeControles(text)) {
    return const IngestRefused(
      'Le fichier contient trop de caractères de contrôle : ce n\'est '
      'probablement pas du texte brut, fichier refusé.',
    );
  }

  return IngestedText(
    text: text,
    format: format,
    // Fait de blancs seuls : « vide » aussi, comme `.docx` et `.odt` (P2-867).
    warnings: text.trim().isEmpty ? const ['empty'] : const [],
  );
}

/// Part maximale de caractères de contrôle dans un texte, en pour cent (P2-756).
///
/// Pourquoi : chacun devient six caractères (`\u0001`) dans une réponse JSON.
/// 14 Mio de ces caractères faisaient prendre 330 Mio à la démo (mesure P2-748).
/// À 10 %, le texte s'allonge au plus de moitié. Un vrai texte en reste loin :
/// un journal de terminal en couleur, cas le plus chargé, en porte deux par
/// ligne.
const int _maxPourcentControles = 10;

/// Vrai si [text] porte plus de [_maxPourcentControles] % de caractères de
/// contrôle. Tabulation, fins de ligne et saut de page sont du texte ordinaire.
bool _tropDeControles(String text) {
  var controles = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text.codeUnitAt(i);
    if (c < 0x20 && c != 0x09 && c != 0x0A && c != 0x0C && c != 0x0D) {
      controles++;
    }
  }
  return controles * 100 > text.length * _maxPourcentControles;
}
