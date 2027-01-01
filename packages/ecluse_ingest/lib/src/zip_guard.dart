import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Plafond par défaut partagé par tous les extracteurs basés sur ZIP
/// (`.docx`, `.odt`, …) : la taille décompressée déclarée dans l'en-tête ZIP
/// ne doit jamais le dépasser, et la décompression réelle de l'entrée lue
/// (`word/document.xml`, `content.xml`, …) ne doit jamais le dépasser non
/// plus. 50 Mo, aligné sur `docs/spec-ecluse-ingest.md` § 6 (limite « taille
/// décompressée »).
const int maxSafeZipEntryBytes = 50 * 1024 * 1024;

/// Longueur maximale du texte extrait d'un `.docx` ou d'un `.odt`, en unités
/// UTF-16 (P2-742).
///
/// Pourquoi un plafond distinct de [maxSafeZipEntryBytes] : le texte peut être
/// plus long que le XML dont il vient (une cellule fusionnée de 40 octets rend
/// 64 tabulations). Un `.docx` de 108 ko donnait 64 millions de caractères en
/// 12 à 15 s. 2 Mi, parce que la démo refuse déjà d'envoyer un texte de plus de
/// 2 Mio : au-delà, elle l'aurait chargé pour rien.
const int maxSafeExtractedChars = 2 * 1024 * 1024;

/// Levée par les extracteurs XML dès que le texte produit dépasse la longueur
/// maximale, sans lire la suite (P2-742). Le message ne cite aucun contenu.
final class ExtractedTextTooLong implements Exception {
  const ExtractedTextTooLong();

  @override
  String toString() => 'texte extrait au-dessus de la longueur maximale';
}

/// Levée par les extracteurs `.docx` et `.odt` quand une liste à colonne de
/// naissance est placée dans un autre tableau (P2-1806). Le message ne cite
/// aucun contenu.
final class ListeEncadreeADates implements Exception {
  const ListeEncadreeADates();

  @override
  String toString() => 'liste à dates de naissance placée dans un tableau';
}

/// Levée par [decompressBounded] quand le contenu décompressé ne correspond pas
/// à la somme de contrôle (CRC-32) enregistrée dans l'archive : le texte lu
/// serait altéré sans que rien ne le dise (P2-27). Le message ne cite aucun
/// contenu.
final class ZipCrcMismatch implements Exception {
  const ZipCrcMismatch();

  @override
  String toString() => 'somme de contrôle (CRC-32) incohérente avec le contenu';
}

/// Levée par [decompressBounded] dès que le plafond est dépassé.
final class ZipBombDetected implements Exception {
  const ZipBombDetected();
}

/// Décompresse [file] en bornant les octets réellement écrits à
/// [maxBytes], quelle que soit la méthode de compression déclarée. Lève
/// [ZipBombDetected] dès que le plafond est dépassé, pendant l'écriture —
/// jamais après coup, quand la mémoire a déjà servi à tout stocker.
Uint8List decompressBounded(ArchiveFile file, int maxBytes) {
  final raw = file.rawContent;
  if (raw == null) return Uint8List(0);

  final output = _BoundedOutputStream(maxBytes);
  if (file.compression == CompressionType.none) {
    output.writeStream(raw.getStream(decompress: false));
  } else {
    // OOXML (docx) et OpenDocument (odt) ne produisent que « stored » ou
    // « deflate » ; toute autre méthode est traitée comme deflate par
    // défaut, cohérent avec le comportement de `package:archive` lui-même.
    ZLibDecoder().decodeStream(
      raw.getStream(decompress: false),
      output,
      raw: true,
    );
  }
  final bytes = output.getBytes();
  // `package:archive` 4.x ne vérifie pas le CRC-32 (son option `verify` est
  // sans effet) : on le fait ici, sur les octets réellement produits.
  final attendu = file.crc32;
  if (attendu != null && getCrc32(bytes) != attendu) {
    throw const ZipCrcMismatch();
  }
  return bytes;
}

/// Décompresse un flux zlib (en-tête RFC 1950, celui de `FlateDecode` des
/// PDF) en bornant les octets produits à [maxBytes] : [ZipBombDetected] dès
/// le dépassement, pendant l'écriture (P2-430). Les erreurs de flux sont
/// levées telles quelles ; l'appelant ne reprend jamais leur texte.
Uint8List inflateZlibBounded(Uint8List data, int maxBytes) {
  final output = _BoundedOutputStream(maxBytes);
  ZLibDecoder().decodeStream(InputMemoryStream(data), output);
  return output.getBytes();
}

/// [OutputStream] qui refuse d'accumuler plus de [maxBytes] octets — le
/// dépassement est détecté au fil de l'écriture, pas en relisant le
/// résultat final, pour ne jamais laisser la mémoire gonfler au-delà du
/// plafond avant de s'en apercevoir.
final class _BoundedOutputStream extends OutputStream {
  _BoundedOutputStream(this.maxBytes)
      : super(byteOrder: ByteOrder.littleEndian);

  final int maxBytes;
  final List<Uint8List> _chunks = [];
  int _length = 0;

  @override
  int get length => _length;

  void _accumulate(Uint8List chunk) {
    _length += chunk.length;
    if (_length > maxBytes) {
      throw const ZipBombDetected();
    }
    _chunks.add(chunk);
  }

  @override
  void writeByte(int value) => _accumulate(Uint8List.fromList([value]));

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    final n = length ?? bytes.length;
    _accumulate(Uint8List.fromList(bytes.take(n).toList()));
  }

  @override
  void writeStream(InputStream stream) => _accumulate(stream.toUint8List());

  @override
  void flush() {}

  @override
  void clear() {
    _chunks.clear();
    _length = 0;
  }

  @override
  Uint8List subset(int start, [int? end]) {
    final all = getBytes();
    return all.sublist(start, end);
  }

  @override
  Uint8List getBytes() {
    final result = Uint8List(_length);
    var offset = 0;
    for (final chunk in _chunks) {
      result.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    return result;
  }
}
