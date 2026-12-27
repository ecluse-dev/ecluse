import 'dart:convert';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-1460 : `glpat-`, `SG.` et jeton à trois parties nu. Toutes les valeurs
/// sont fabriquées avec une graine et assemblées à l'exécution.
void main() {
  const min = 'abcdefghijklmnopqrstuvwxyz';
  const alnum = '${min}ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  const url = '$alnum-_';
  final alea = Random(1460);
  String de(String a, int n) =>
      List.generate(n, (_) => a[alea.nextInt(a.length)]).join();
  String b64(String s) => base64Url.encode(utf8.encode(s)).replaceAll('=', '');
  String jwt([String entete = '{"alg":"HS256","typ":"JWT"}']) =>
      '${b64(entete)}.${b64('{"sub":"${de(alnum, 12)}","iat":1}')}.'
      '${de(url, 43)}';

  Future<List<DetectedEntity>> lire(String t) =>
      const SecretDetector().detect(NormalizedText.identity(t));

  final formes = <String, String Function()>{
    'GitLab': () => 'glpat-${de(url, 20)}',
    'GitLab, suffixe à points': () =>
        'glpat-${de(url, 27)}.01.${de('${min}0123456789', 9)}',
    'SendGrid': () => 'SG.${de(url, 22)}.${de(url, 43)}',
    'jeton à trois parties': jwt,
    'jeton à entête écrit avec des blancs': () => jwt('{ "alg": "RS256" }'),
    'jeton à entête sur plusieurs lignes': () => jwt('{\n"alg":"ES256"\n}'),
    'jeton sans signature': () => '${b64('{"alg":"none"}')}.'
        '${b64('{"sub":"${de(alnum, 8)}"}')}.',
  };

  for (final forme in formes.entries) {
    test('${forme.key} : 30 valeurs, masquées en entier', () async {
      for (var i = 0; i < 30; i++) {
        final valeur = forme.value();
        for (final texte in [
          'Le journal affiche $valeur puis une erreur.',
          'TOKEN=$valeur\n',
          'Jeton : $valeur',
        ]) {
          final trouve = await lire(texte);
          expect(trouve, hasLength(1), reason: '${forme.key} $i');
          expect(trouve.single.value, valeur, reason: '${forme.key} $i');
          expect(trouve.single.start, texte.indexOf(valeur));
        }
      }
    });
  }

  test('le point final de la phrase reste hors du jeton', () async {
    for (final valeur in [jwt(), 'glpat-${de(url, 20)}']) {
      final trouve = await lire('Voici le jeton $valeur.');
      expect(trouve.single.value, valeur);
    }
  });

  test('ce qui ne se décode pas en objets JSON reste lisible', () async {
    final entete = b64('{"alg":"HS256"}');
    for (final texte in [
      // Deux parties, ou une seule.
      '$entete.${b64('{"n":1}')}',
      entete,
      // Première ou deuxième partie qui n'est pas un objet JSON.
      '${b64('[1,2]')}.${b64('{"n":1}')}.${de(url, 20)}',
      '$entete.${b64('[1,2]')}.${de(url, 20)}',
      '$entete.ey${de(alnum, 30)}.${de(url, 20)}',
      'eyJ${de(alnum, 20)}.eyJ${de(alnum, 30)}.${de(url, 30)}',
      'ewok.eyes.${de(min, 8)}',
      'fr.exemple.soins.DossierService',
      // Préfixes cités seuls ou trop courts.
      'le préfixe glpat- désigne un jeton',
      'glpat-${de(url, 19)}',
      'fichier.glpat-notes.txt',
      'SG.Martin.identifiant',
      'SG.${de(url, 22)}.${de(url, 42)}',
      'MSG.${de(url, 22)}.${de(url, 43)}',
    ]) {
      expect(await lire('Voir $texte ici.'), isEmpty, reason: texte);
    }
  });

  test('coût linéaire sur de longues suites à points et tirets', () async {
    for (final motif in ['ey.', 'a-ey', 'eyJ9.', 'glpat-', 'SG.']) {
      final texte = motif * 40000;
      final chrono = Stopwatch()..start();
      await lire(texte);
      expect(chrono.elapsedMilliseconds, lessThan(3000), reason: motif);
    }
  });
}
