/// Lexique optionnel de formes verbales pour Écluse (P2-251).
///
/// **Ce paquet est sous LGPL-LR** (voir `LICENSE` du paquet), comme le fichier
/// `assets/formes_verbales.txt.gz` qu'il sait lire, dérivé de Morphalou 3.1
/// (ATILF, CNRS - Université de Lorraine). Le cœur d'Écluse et `ecluse_redact`
/// restent sous Apache 2.0 : ils n'importent **jamais** ce paquet et ne
/// reçoivent qu'un ensemble de mots (`Ecluse.redact(formesVerbales: …)`).
///
/// Le fichier est **remplaçable** par l'utilisateur (LGPL-LR § 4b) : [charger]
/// lit n'importe quel fichier au même format (une forme par ligne, minuscules,
/// lignes `#` ignorées, gzip si le nom finit par `.gz`).
library;

import 'dart:convert';
import 'dart:io';

/// Ensemble de formes verbales chargé par l'application.
final class FormesVerbales {
  FormesVerbales._(this.formes);

  /// Formes verbales, en minuscules, accents conservés.
  final Set<String> formes;

  /// Nombre de formes.
  int get nombre => formes.length;

  /// Lit un lexique depuis son [texte] : une forme par ligne, blancs de bord
  /// retirés, lignes vides et lignes commençant par `#` ignorées.
  ///
  /// Refus explicite plutôt qu'un lexique vide silencieux : un texte sans
  /// aucune forme lève [FormatException] (le message ne cite aucune ligne).
  factory FormesVerbales.depuisTexte(String texte) {
    final formes = <String>{};
    for (final ligne in const LineSplitter().convert(texte)) {
      final forme = ligne.trim();
      if (forme.isEmpty || forme.startsWith('#')) continue;
      formes.add(forme);
    }
    if (formes.isEmpty) {
      throw const FormatException(
          'lexique de formes verbales vide ou illisible');
    }
    return FormesVerbales._(formes);
  }

  /// Charge le fichier [chemin] (gzip si le nom finit par `.gz`).
  ///
  /// Lève [FileSystemException] si le fichier est absent ou illisible (un
  /// dossier, par exemple), [FormatException] si le gzip est invalide ou
  /// tronqué, si le texte n'est pas de l'UTF-8 valide ou s'il ne contient
  /// aucune forme.
  ///
  /// Motifs fixes (P2-720) : le chemin peut porter un nom de personne (dossier
  /// utilisateur), et les exceptions du SDK le recopient, comme elles gardent
  /// les octets lus dans `source`. Un texte **non compressé** coupé entre deux
  /// caractères ne se distingue pas d'un lexique plus court : il est accepté.
  static Future<FormesVerbales> charger(String chemin) async {
    final List<int> brut;
    try {
      brut = await File(chemin).readAsBytes();
    } on FileSystemException {
      throw const FileSystemException(
          'lexique de formes verbales absent ou illisible');
    }
    final String texte;
    try {
      texte = utf8.decode(chemin.endsWith('.gz') ? _degzippe(brut) : brut);
    } on FormatException {
      throw const FormatException('lexique de formes verbales : gzip invalide '
          'ou tronqué, ou texte non UTF-8');
    }
    return FormesVerbales.depuisTexte(texte);
  }

  /// [gzip.decode] rend sans erreur le début d'un fichier coupé. On accole
  /// donc un second membre gzip, connu : il n'est relu tel quel que si [brut]
  /// est complet. C'est une ligne `#`, ignorée par [depuisTexte].
  static List<int> _degzippe(List<int> brut) {
    final temoin = utf8.encode('\n# fin du lexique');
    final octets = gzip.decode([...brut, ...gzip.encode(temoin)]);
    final debut = octets.length - temoin.length;
    for (var i = 0; i < temoin.length; i++) {
      if (debut < 0 || octets[debut + i] != temoin[i]) {
        throw const FormatException('gzip tronqué');
      }
    }
    return octets;
  }
}
