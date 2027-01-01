import 'dart:convert';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-1461 : `*_PASS=` et `Authorization: Basic`. Valeurs fabriquées avec une
/// graine, assemblées à l'exécution.
void main() {
  const min = 'abcdefghijklmnopqrstuvwxyz';
  const maj = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  const chiffres = '0123456789';
  final alea = Random(1461);
  String de(String a, int n) =>
      List.generate(n, (_) => a[alea.nextInt(a.length)]).join();
  String mdp() => '${de(maj, 1)}${de(min, 5)}${de('!#%*+?', 1)}'
      '${de(chiffres, 3)}${de(min, 3)}';
  String b64(String s) => base64.encode(utf8.encode(s));

  Future<List<DetectedEntity>> lire(String t) =>
      const SecretDetector().detect(NormalizedText.identity(t));

  final formes = <String, (String, String) Function()>{
    '.env DB_PASS=': () {
      final s = mdp();
      return ('DB_HOST=localhost\nDB_PASS=$s\nDB_PORT=5432', s);
    },
    'export SMTP_PASS entre guillemets': () {
      final s = mdp();
      return ('export SMTP_PASS="$s"', s);
    },
    'YAML db_pass:': () {
      final s = mdp();
      return ('base:\n  db_pass: $s\n', s);
    },
    'Authorization: Basic': () {
      final s = b64('appli:${mdp()}');
      return ('Authorization: Basic $s', s);
    },
    'curl -H, mot de passe à accents': () {
      final s = b64('éloïse:${de(min, 9)}');
      return ('curl -H "Authorization: Basic $s" https://exemple.invalid', s);
    },
    'Proxy-Authorization dans un JSON': () {
      final s = b64('appli:${mdp()}');
      return ('{"Proxy-Authorization": "Basic $s"}', s);
    },
  };

  for (final forme in formes.entries) {
    test('${forme.key} : 20 valeurs, masquées en entier', () async {
      for (var i = 0; i < 20; i++) {
        final (texte, secret) = forme.value();
        final trouve = await lire(texte);
        expect(trouve, hasLength(1), reason: '${forme.key} $i');
        expect(trouve.single.value, secret, reason: '${forme.key} $i');
      }
    });
  }

  test('« pass » seul et ce qui n’est pas un secret restent lisibles',
      () async {
    for (final texte in [
      'Le pass sanitaire : valable jusqu’en mars.',
      'Pass : 12',
      'PASS=12 sur 14 contrôles',
      'Forfait pass Navigo : mensuel',
      'bypass_mode=manuel',
      'boarding_pass: imprimé',
      'render_pass: shadow',
      'two_pass = true',
      'DB_PASS=\${DB_PASS}',
      'DB_PASS=\nDB_PORT=5432',
      'Authorization: Basic authentication',
      'Authorization: Basic <identifiants>',
      'Authorization: Basic ${b64('sansdeuxpoints')}',
      'Basic ${b64('appli:hors en-tête')}',
    ]) {
      expect(await lire(texte), isEmpty, reason: texte);
    }
  });

  test('coût linéaire', () async {
    for (final motif in [
      'a_pass',
      'Authorization: Basic ',
      'authorization="basic ',
    ]) {
      final chrono = Stopwatch()..start();
      await lire(motif * 20000);
      expect(chrono.elapsedMilliseconds, lessThan(3000), reason: motif);
    }
  });
}
