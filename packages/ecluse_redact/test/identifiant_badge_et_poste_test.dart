import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1240 (relevé dans `agent/specs/P2-1220.md`) : badge et poste interne
/// derrière leur libellé. Valeurs tirées avec une graine, toutes inventées.
void main() {
  final alea = Random(1240);
  String chiffres(int n) =>
      List.generate(n, (i) => i == 0 ? 1 + alea.nextInt(9) : alea.nextInt(10))
          .join();

  // (phrase avec `%`, valeur) : dix formes, dix valeurs chacune.
  final formes = <(String, String Function())>[
    ('Badge : %', () => chiffres(4)),
    ('Badge % désactivé ce matin.', () => chiffres(5)),
    ('badge n° %', () => 'B-${chiffres(4)}'),
    ('N° de badge : %', () => chiffres(3)),
    ('| Badge | % |', () => 'AB${chiffres(4)}'),
    ('Poste : %', () => chiffres(4)),
    ('Poste interne % pour le service.', () => chiffres(4)),
    ('Joignable au poste %.', () => chiffres(4)),
    ('poste n° %', () => chiffres(3)),
    ('Poste téléphonique : %', () => chiffres(5)),
  ];

  test('0 valeur en clair sur 100', () async {
    final clairs = <String>[];
    var total = 0;
    for (final (phrase, tire) in formes) {
      for (var i = 0; i < 10; i++) {
        final valeur = tire();
        final texte = phrase.replaceFirst('%', valeur);
        final r = await Ecluse.redact(texte);
        total++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        if (r.maskedText.contains(valeur)) clairs.add(texte);
      }
    }
    expect(total, 100);
    expect(clairs, isEmpty, reason: '${clairs.length} / $total');
  });

  test('témoins : textes inchangés', () async {
    for (final texte in [
      'Passer au poste de soins.',
      'Prise de poste à 8 h.',
      'Poste à 8 h 30, puis relève.',
      'Poste 8h-16h.',
      'Poste : 35 h par semaine.',
      'Poste : infirmière de nuit.',
      'Fiche de poste 2026 à signer.',
      'Poste à 100 % dès mars.',
      'Le poste 2 est libre.',
      'Envoi par la poste, 2500 exemplaires.',
      'Poste : 2 100 € bruts.',
      'Le badge est perdu depuis 3 jours.',
      'Badge : à refaire.',
      'Remettre 250 badges à l’accueil.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
