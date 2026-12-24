import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-1079 : des libellés longs ou cités laissaient la valeur en clair.
/// Valeurs fabriquées avec une graine, jamais de vraies clés.
void main() {
  const alnum =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  final alea = Random(1079);
  String de(int n) =>
      List.generate(n, (_) => alnum[alea.nextInt(alnum.length)]).join();

  Future<List<DetectedEntity>> lire(String t) =>
      const SecretDetector().detect(NormalizedText.identity(t));

  const libelles = [
    'API Key utilisée : ',
    '« API Key » désigne ',
    'mot de passe de connexion : ',
    'la clé de chiffrement est la suivante : ',
    'Clé de chiffrement : ',
  ];
  for (final libelle in libelles) {
    test('« $libelle » : 50 valeurs, aucune en clair', () async {
      for (var i = 0; i < 50; i++) {
        final valeur = '${de(10)}7q${de(8)}';
        final trouve = await lire('$libelle$valeur');
        expect(trouve.map((e) => e.value), [valeur], reason: 'cas $i');
      }
    });
  }

  test('témoins : phrases sans valeur, hachages, références', () async {
    final temoins = <String Function()>[
      () => 'La clé de chiffrement est stockée dans le coffre.',
      () => 'La clé de chiffrement de la base est renouvelée chaque année.',
      () => '« API Key » désigne une chaîne fournie par l’éditeur.',
      () => 'API Key utilisée par le service de facturation.',
      () => 'Le mot de passe de connexion sera envoyé demain.',
      () => 'Commit ${de(40)} poussé sur la branche.',
      () => 'Référence ${de(12)} du bon de commande.',
      () => 'Fichier rapport_${de(8)}.pdf joint.',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      if ((await lire(temoins[i % temoins.length]())).isNotEmpty) masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });
}
