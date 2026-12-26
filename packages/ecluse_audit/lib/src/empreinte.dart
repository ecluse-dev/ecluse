import 'package:crypto/crypto.dart';

/// Empreinte SHA-256 d'[octets], en 64 chiffres hexadécimaux (P2-1244).
///
/// Exportée ici parce que `crypto` n'est approuvé que pour ce paquet
/// (`DECISIONS.md`, « Audit ») : un autre paquet qui doit lier des pièces
/// entre elles passe par cette fonction au lieu d'ajouter la dépendance ou de
/// récrire SHA-256. Une empreinte n'est pas une signature : elle ne dit pas
/// qui a écrit les octets.
String empreinteSha256(List<int> octets) => sha256.convert(octets).toString();
