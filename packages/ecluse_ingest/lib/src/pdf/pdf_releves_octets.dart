import 'dart:typed_data';

/// Relevés larges sur les octets d'un contenu de page (P2-766, cause D de la
/// mesure P2-759).
///
/// Pourquoi : chacun était une expression régulière appliquée au contenu
/// entier, qui essaie un début de motif à chaque blanc. Une page de 31 Mio de
/// blancs, sous le plafond décodé et sans lexème, y passait 1 s par relevé
/// (2 à 5 s pour la page). Ici on cherche d'abord un octet rare (`/`, `T`),
/// puis on vérifie autour. Les réponses sont celles des motifs cités, octet
/// pour octet (`pdf_releves_octets_test.dart` les compare).

/// `\s` d'une expression régulière Dart, restreint aux octets.
bool _blanc(int b) => b == 0x20 || (b >= 0x09 && b <= 0x0D) || b == 0xA0;

bool _lettre(int b) => (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A);

/// `(^|[\s\]\)>])` : un opérateur ou un nombre peut commencer en [i].
bool _debut(Uint8List c, int i) {
  if (i == 0) return true;
  final b = c[i - 1];
  return _blanc(b) || b == 0x5D || b == 0x29 || b == 0x3E;
}

/// Mode de rendu invisible : `(^|[\s\]\)>])3\s+Tr(?![A-Za-z])`.
bool montreTexteInvisible(Uint8List c) {
  for (var i = 2; i + 1 < c.length; i++) {
    if (c[i] != 0x54 || c[i + 1] != 0x72) continue;
    if (i + 2 < c.length && _lettre(c[i + 2])) continue;
    var j = i - 1;
    while (j >= 0 && _blanc(c[j])) {
      j--;
    }
    if (j >= 0 && j < i - 1 && c[j] == 0x33 && _debut(c, j)) return true;
  }
  return false;
}

/// Affichage de texte : `(^|[\s\]\)>])(Tj|TJ)(?![A-Za-z])`.
bool montreTexte(Uint8List c) {
  for (var i = 0; i + 1 < c.length; i++) {
    if (c[i] != 0x54 || (c[i + 1] != 0x6A && c[i + 1] != 0x4A)) continue;
    if (i + 2 < c.length && _lettre(c[i + 2])) continue;
    if (_debut(c, i)) return true;
  }
  return false;
}

/// Noms dessinés : `/([^\s/<>\[\]()%]+)\s+Do(?![A-Za-z])`.
Iterable<String> nomsDessines(Uint8List c) sync* {
  final n = c.length;
  for (var i = 0; i < n; i++) {
    if (c[i] != 0x2F) continue;
    var fin = i + 1;
    while (fin < n && !_blanc(c[fin]) && !_delimiteur(c[fin])) {
      fin++;
    }
    var j = fin;
    while (j < n && _blanc(c[j])) {
      j++;
    }
    if (fin > i + 1 &&
        j > fin &&
        j + 1 < n &&
        c[j] == 0x44 &&
        c[j + 1] == 0x6F &&
        (j + 2 >= n || !_lettre(c[j + 2]))) {
      yield String.fromCharCodes(c, i + 1, fin);
    }
    i = j - 1;
  }
}

/// `[/<>\[\]()%]`
bool _delimiteur(int b) =>
    b == 0x2F ||
    b == 0x3C ||
    b == 0x3E ||
    b == 0x5B ||
    b == 0x5D ||
    b == 0x28 ||
    b == 0x29 ||
    b == 0x25;
