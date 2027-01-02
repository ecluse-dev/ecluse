// P2-1879 : références de justice écrites sans « n° » (« Contrat de séjour
// (CS-2022-3381) », « Minute : 2022/3381 et RC 23/0451 »). Numéros tirés au
// hasard (graine 1879), jamais d'un document réel.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

final _hasard = Random(1879);

String _chiffres(int n) =>
    [for (var i = 0; i < n; i++) _hasard.nextInt(10)].join();

String _annee() => '20${20 + _hasard.nextInt(8)}';

final Map<String, (String Function(String), String Function())> _formes = {
  'contrat de séjour entre parenthèses': (
    (v) => 'Le contrat de séjour ($v) a été signé.',
    () => 'CS-${_annee()}-${_chiffres(4)}',
  ),
  'évènement indésirable entre parenthèses': (
    (v) => 'Évènement indésirable ($v) déclaré ce matin.',
    () => 'EI-${_annee()}-${_chiffres(3)}',
  ),
  'minute et deux-points': (
    (v) => 'Minute : $v, classée.',
    () => '${_annee()}/${_chiffres(4)}',
  ),
  'RC sans libellé long': (
    (v) => 'Voir RC $v au greffe.',
    () => '${_chiffres(2)}/${_chiffres(4)}',
  ),
  'minute puis RC': (
    (v) => 'Minute : 2022/3381 et RC $v',
    () => '${_chiffres(2)}/${_chiffres(4)}',
  ),
};

Future<void> main() async {
  for (final MapEntry(key: nom, value: (phrase, tirage)) in _formes.entries) {
    test('$nom : 0 en clair sur 50', () async {
      for (var i = 0; i < 50; i++) {
        final valeur = tirage();
        final texte = phrase(valeur);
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

  test('titres, montants, durées et plages restent lisibles', () async {
    for (final texte in [
      'Contrat de séjour : 180 jours',
      'Contrat de séjour : 1250 €',
      'Contrat de séjour (180 jours)',
      'Contrat de séjour (1250 €)',
      'Contrat de séjour (2025-2026)',
      'Contrat de séjour (2025)',
      'Contrat de séjour (12/03/2026)',
      'Évènement indésirable (2 chutes)',
      'Fréquence par minute : 120-140',
      'Tension à la dernière minute : 120/80',
      'Durée par minute : 150 battements',
      'Saison, dernière minute : 2025-2026',
      'La RC 123 456 789 figure au registre.',
      'Assurance RC 2025/2026',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
