import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

// Codes de carte et codes PIN derrière leur libellé (P2-1049, décision 281).
// Valeurs tirées d'une graine fixe : aucune n'est réelle.

const _cartes = [
  'CVV', 'cvv', 'Cvv', //
  'CVC', 'cvc', 'Cvc',
  'cryptogramme', 'Cryptogramme', 'CRYPTOGRAMME', 'cryptogramme visuel',
  'code de sécurité de la carte', 'Code de sécurité de la carte',
  'CODE DE SÉCURITÉ DE LA CARTE', 'code de securite de la carte',
  'credit_card_security_code', 'creditCardSecurityCode',
  'CREDIT_CARD_SECURITY_CODE', 'credit-card-security-code',
];

const _pins = [
  'code PIN', 'Code PIN', 'code pin', 'CODE PIN', 'PIN', //
  'account_pin', 'accountPin', 'ACCOUNT_PIN', 'account-pin',
];

/// Écritures d'un couple libellé / valeur.
final _ecritures = <String Function(String, String)>[
  (l, v) => 'Note : $l : $v, merci.',
  (l, v) => '$l=$v',
  (l, v) => '{"$l": "$v", "a": 1}',
  (l, v) => '{"$l": $v}',
  (l, v) => '<$l>$v</$l>',
  (l, v) => 'Le $l est $v.',
  (l, v) => '$l $v',
];

void main() {
  const detector = SecretDetector();

  Future<List<DetectedEntity>> detect(String text) =>
      detector.detect(NormalizedText.identity(text));

  Future<List<String>> enClair(
      List<String> libelles, List<int> longueurs) async {
    final manques = <String>[];
    for (final libelle in libelles) {
      for (final ecriture in _ecritures) {
        // Une balise n'a pas de blanc dans son nom.
        if (libelle.contains(' ') && ecriture('a b', '1').startsWith('<')) {
          continue;
        }
        final r = Random(42);
        for (var i = 0; i < 50; i++) {
          final n = longueurs[r.nextInt(longueurs.length)];
          final v = List.generate(n, (_) => r.nextInt(10)).join();
          final texte = ecriture(libelle, v);
          final debut = texte.indexOf(v);
          final couvert = (await detect(texte)).any((e) =>
              e.type == EntityType.secret &&
              e.start <= debut &&
              e.end >= debut + v.length);
          if (!couvert) manques.add(texte);
        }
      }
    }
    return manques;
  }

  group('SecretDetector — codes de carte et PIN', () {
    test('carte : 3 ou 4 chiffres, 0 en clair', () async {
      expect(await enClair(_cartes, [3, 4]), isEmpty);
    });

    test('PIN : jusqu\'à 8 chiffres, 0 en clair', () async {
      expect(await enClair(_pins, [3, 4, 5, 6, 8]), isEmpty);
    });

    test('positions exactes', () async {
      final e = (await detect('Cryptogramme : 764.')).single;
      expect((e.start, e.end, e.value), (15, 18, '764'));
    });

    test('rejets', () async {
      for (final texte in [
        'Code de sécurité : porte 3',
        'Code de sécurité de la porte : 4521',
        'Appliquer le protocole de sécurité 12.',
        'Protocole de sécurité : 1204',
        'Le pin de 1500 hectares.',
        'LE PIN 1024 EST MARQUÉ',
        'CVV : 12',
        'CVC : 180 €',
        'CVC 2024-03-12',
        'CVC 250 heures de fonctionnement',
        'Le cryptogramme 2,5 fois agrandi',
        'PIN 100 % conforme',
      ]) {
        expect(await detect(texte), isEmpty, reason: texte);
      }
    });
  });
}
