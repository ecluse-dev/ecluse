import 'dart:convert';
import 'dart:typed_data';

/// Écrit une archive ZIP **sans compression** (méthode « stored ») qui
/// contient [entrees] (nom → contenu), dans l'ordre donné (P2-667).
///
/// Pourquoi à la main : `archive` n'est pas une dépendance de la démo (une
/// dépendance de plus n'est ajoutée que si la tâche le prévoit), et les trois
/// pièces du dossier de preuve sont du texte de quelques dizaines de
/// kilooctets : la compression n'apporterait rien. Aucune horloge n'est lue :
/// la date de chaque entrée est le 1er janvier 1980 (origine du format DOS),
/// de sorte que deux sessions au contenu identique donnent le même fichier.
///
/// Les noms sont écrits en UTF-8 (bit 11 des options). Pas de ZIP64 : au plus
/// 65 535 entrées de moins de 4 Gio, sinon [ArgumentError] (refus explicite).
/// Le message ne reprend aucun nom ni contenu.
Uint8List ecritZipStocke(Map<String, List<int>> entrees) {
  if (entrees.length > 0xFFFF) {
    throw ArgumentError('Trop d\'entrées pour un ZIP sans ZIP64.');
  }
  const dateDos = 0x0021; // 1980-01-01
  final locales = BytesBuilder(copy: false);
  final centrales = BytesBuilder(copy: false);
  for (final e in entrees.entries) {
    final nom = utf8.encode(e.key);
    final contenu = e.value;
    if (contenu.length >= 0xFFFFFFFF || locales.length >= 0xFFFFFFFF) {
      throw ArgumentError('Entrée trop grande pour un ZIP sans ZIP64.');
    }
    final crc = _crc32(contenu);
    final decalage = locales.length;
    locales
      ..add(_u32(0x04034b50))
      ..add(_u16(20)) // version nécessaire
      ..add(_u16(0x0800)) // noms en UTF-8
      ..add(_u16(0)) // méthode : stored
      ..add(_u16(0)) // heure
      ..add(_u16(dateDos))
      ..add(_u32(crc))
      ..add(_u32(contenu.length))
      ..add(_u32(contenu.length))
      ..add(_u16(nom.length))
      ..add(_u16(0)) // champ extra
      ..add(nom)
      ..add(contenu);
    centrales
      ..add(_u32(0x02014b50))
      ..add(_u16(20)) // version « made by »
      ..add(_u16(20)) // version nécessaire
      ..add(_u16(0x0800))
      ..add(_u16(0))
      ..add(_u16(0))
      ..add(_u16(dateDos))
      ..add(_u32(crc))
      ..add(_u32(contenu.length))
      ..add(_u32(contenu.length))
      ..add(_u16(nom.length))
      ..add(_u16(0)) // extra
      ..add(_u16(0)) // commentaire
      ..add(_u16(0)) // numéro de disque
      ..add(_u16(0)) // attributs internes
      ..add(_u32(0)) // attributs externes
      ..add(_u32(decalage))
      ..add(nom);
  }
  final debutCentral = locales.length;
  final tailleCentral = centrales.length;
  return (BytesBuilder(copy: false)
        ..add(locales.takeBytes())
        ..add(centrales.takeBytes())
        ..add(_u32(0x06054b50))
        ..add(_u16(0))
        ..add(_u16(0))
        ..add(_u16(entrees.length))
        ..add(_u16(entrees.length))
        ..add(_u32(tailleCentral))
        ..add(_u32(debutCentral))
        ..add(_u16(0)))
      .takeBytes();
}

List<int> _u16(int v) => [v & 0xFF, (v >> 8) & 0xFF];

List<int> _u32(int v) =>
    [v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >> 24) & 0xFF];

/// CRC-32 standard (polynôme 0xEDB88320).
int _crc32(List<int> octets) {
  var crc = 0xFFFFFFFF;
  for (final o in octets) {
    crc ^= o;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
