import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// P2-1244 : l'empreinte exportée est bien SHA-256 (vecteurs publiés par le
/// NIST, FIPS 180-2).
void main() {
  test('vecteurs connus : vide et « abc »', () {
    expect(empreinteSha256(const []),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
    expect(empreinteSha256(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });
}
