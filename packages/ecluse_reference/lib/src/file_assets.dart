import 'dart:io';

import 'asset_bytes.dart';

/// Implémentation d'[AssetBytes] qui lit les assets sur le disque.
///
/// Pour tests, CLI et serveur — pas d'app Flutter. [assetsDir] est résolu
/// relativement au répertoire courant, qui doit être la racine du package
/// (c'est le cas par défaut avec `dart test` et `melos exec`).
///
/// Un asset absent ou illisible lève une [FileSystemException] au message
/// fixe qui nomme la clé d'asset, jamais le chemin (P2-681) : le dossier
/// passé par l'application peut porter un nom de personne (dossier
/// utilisateur, nom de projet), et l'exception du SDK le recopiait en entier
/// jusque sur la console. La clé, elle, est une constante du paquet. Le type
/// reste [FileSystemException] pour qu'un appelant qui l'attrape déjà
/// continue de l'attraper ; l'[OSError] d'origine n'est pas reprise.
AssetBytes fileAssets({String assetsDir = 'assets'}) {
  return (String key) async {
    try {
      return await File('$assetsDir/$key').readAsBytes();
    } on FileSystemException {
      throw FileSystemException(
          'Asset de référence absent ou illisible : $key');
    }
  };
}
