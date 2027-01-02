// P2-1900 (règle D de P2-1846) : « affaire 24-0153 », « le dossier porte le
// 24-0153 », « dossier (24-0153) ». Numéros tirés au hasard (graine 1900),
// jamais d'un document réel.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _hasard = Random(1900);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

String _an() => '${20 + _hasard.nextInt(8)}';

/// Les cinq formes de la mesure, à parts égales.
String _numero(int i) => switch (i % 5) {
      0 => '${_an()}-${_chiffres(4)}',
      1 => '20${_an()}/${_chiffres(4)}',
      2 => '${_an()}.${_chiffres(5)}',
      3 => 'AB-${_an()}-${_chiffres(4)}',
      _ => '${1 + _hasard.nextInt(9)}${_chiffres(5)}',
    };

const _tournures = [
  'Dans l’affaire {n}, l’audience est reportée.',
  'L’AFFAIRE {n} reste ouverte.',
  'Affaire : {n}, à suivre.',
  'Affaire n° {n} du greffe.',
  'Le dossier porte le {n} depuis son ouverture.',
  'Le dossier porte le numéro {n}.',
  'Le dossier ({n}) reste incomplet.',
  'Son dossier MDPH ({n}) est en cours.',
];

Future<void> main() async {
  for (final tournure in _tournures) {
    test('$tournure : 0 en clair sur 200', () async {
      for (var i = 0; i < 200; i++) {
        final valeur = _numero(i);
        final texte = tournure.replaceAll('{n}', valeur);
        final resultat = await Ecluse.redact(texte);
        // La valeur n'est pas écrite dans l'échec : un indice suffit.
        expect(resultat.maskedText.contains(valeur), isFalse,
            reason: 'tirage $i');
        expect(Ecluse.restore(resultat.maskedText, resultat.mapping) == texte,
            isTrue,
            reason: 'tirage $i');
      }
    });
  }

  test('années, dates, montants, pages et chambres restent lisibles', () async {
    for (final texte in [
      'Le chiffre d’affaires 2024-2025 progresse.',
      'Un chiffre d’affaires 712345 € est voté.',
      'L’affaire 2025 est close.',
      'L’affaire (2024-2025) est close.',
      'Le dossier (2025) est clos.',
      'Le dossier (12/03/2026) est complet.',
      'Le dossier (03/2026) est complet.',
      'Le dossier (page 124) est à jour.',
      'Le dossier (chambre 214) est à jour.',
      'Le dossier (712345 €) est voté.',
      'Le dossier porte le 12/03/2026 en en-tête.',
      'Dans l’affaire 12-14 du mois, rien à signaler.',
      'Une affaire de 24-48 heures.',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
