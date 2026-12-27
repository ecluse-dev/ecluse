/// P2-1502 : « ssh-ed25519 AAAA… » était lu comme le code postal 25519 suivi
/// d'une commune. Clés inventées (graine 1502).
library;

import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart' show EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _b64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

Future<int> _adresses(String texte) async => [
      for (final e in await Ecluse.detect(texte))
        if (e.type == EntityType.adresse) e,
    ].length;

void main() {
  test('200 clés publiques : aucune adresse', () async {
    final r = Random(1502);
    String a(int n) => List.generate(n, (_) => _b64[r.nextInt(64)]).join();
    const algorithmes = [
      'ssh-ed25519',
      'sk-ssh-ed25519@openssh.com',
      'ssh-ed25519-cert-v01@openssh.com',
      'Ed25519',
      'X25519',
      'curve25519',
    ];
    var lues = 0;
    for (var i = 0; i < 200; i++) {
      lues += await _adresses('${algorithmes[i % algorithmes.length]} '
          'AAAAC3NzaC1lZDI1NTE5AAAAI${a(43)} poste');
    }
    expect(lues, 0);
  });

  test('un code postal collé à une autre lettre reste masqué', () async {
    for (final texte in [
      'F25000 Besançon',
      'Courrier à F25519 Besançon.',
      '25519 Besançon',
      'BP ced 25000 Besançon',
      'Marie-Ed, 25519 Vuillecin',
    ]) {
      expect(await _adresses(texte), 1, reason: texte);
    }
  });
}
