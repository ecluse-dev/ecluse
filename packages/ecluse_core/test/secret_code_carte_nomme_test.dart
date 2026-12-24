import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// Code d'une personne nommée (P2-1071, décision 288) : une précision par
// « de », « du » ou « pour » entre le libellé et « : » ou « = ».
// Personnes inventées, valeurs tirées d'une graine fixe.

const _cartes = [
  'CVV', 'cvv', 'CVV2', 'cvv2', 'CVC', 'CVC2', 'cryptogramme', //
  'Cryptogramme visuel', 'code de sécurité de la carte',
  'credit_card_security_code',
];

const _longs = [
  'code PIN', 'Code PIN', 'CODE PIN', 'PIN', 'accountPin', //
  'PIN code', 'pin code', 'Pin Code', 'pin_code', 'pinCode',
  'security code', 'Security Code', 'SECURITY CODE', 'security_code',
  'securityCode',
];

const _precisions = [
  '',
  ' de Mme Quorvaux',
  ' de M. Zavrillec',
  ' de Monsieur Paul Brelard',
  " d'Odile Drouvier",
  ' d’Odile Drouvier',
  ' du Dr Verdellet',
  ' pour Odile',
  ' de Mme Le Goff',
  " de M. N'Diaye",
  ' de Jean-Pierre Van Der Arnvaux',
  ' DE MME QUORVAUX ODILE',
  ' de la carte de Paul',
  ' de Mme O. Quorvaux',
];

void main() {
  const detector = SecretDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  Future<List<String>> manques(
      List<String> libelles, List<int> longueurs) async {
    final restes = <String>[];
    final r = Random(42);
    for (final libelle in libelles) {
      for (final precision in _precisions) {
        for (var i = 0; i < 50; i++) {
          final n = longueurs[r.nextInt(longueurs.length)];
          final v = List.generate(n, (_) => r.nextInt(10)).join();
          final signe = i.isEven ? ' : ' : ' = ';
          final texte = '$libelle$precision$signe$v.';
          final debut = texte.length - v.length - 1;
          final trouves = await detect(texte);
          // Le code, et lui seul : le nom reste au détecteur de noms.
          if (trouves.length != 1 ||
              trouves.single.type != EntityType.secret ||
              trouves.single.start != debut ||
              trouves.single.end != debut + v.length) {
            restes.add(texte);
          }
        }
      }
    }
    return restes;
  }

  group('SecretDetector — code d’une personne nommée', () {
    test('carte : 3 ou 4 chiffres, 0 en clair', () async {
      expect(await manques(_cartes, [3, 4]), isEmpty);
    });

    test('PIN et « security code » : jusqu\'à 8 chiffres, 0 en clair',
        () async {
      expect(await manques(_longs, [3, 4, 5, 6, 8]), isEmpty);
    });

    test('rejets', () async {
      for (final texte in [
        // Cinq mots : ce n'est plus un nom.
        'Code PIN de la porte du fond gauche : 1234',
        // Une phrase finie ne se traverse pas.
        'Demander le code PIN de Paul. Salle : 1204',
        'Code PIN de la salle 3 : 1204',
        'Code PIN pour 2027 : 1204',
        'CVV de Mme Quorvaux : 12',
        'PIN pour le stock : 250 jours',
        'CVC de la chaudière : 2024-03-12',
        'Le pin de Marie : 1500',
        'Code de sécurité de la porte : 4521',
      ]) {
        expect(await detect(texte), isEmpty, reason: texte);
      }
    });
  });
}
