import 'dart:io';

import 'package:test/test.dart';

/// P2-1177 : la table compilée des patronymes est celle de l'asset de l'Insee.
void main() {
  test('le fichier généré correspond à l\'asset', () async {
    var racine = Directory.current;
    while (!File('${racine.path}/tools/generer_patronymes_frequents.dart')
        .existsSync()) {
      expect(racine.parent.path, isNot(racine.path),
          reason: 'racine du dépôt introuvable');
      racine = racine.parent;
    }
    final resultat = await Process.run(
      Platform.resolvedExecutable,
      ['tools/generer_patronymes_frequents.dart', '--verifier'],
      workingDirectory: racine.path,
    );
    expect(resultat.exitCode, 0, reason: '${resultat.stderr}');
  });
}
