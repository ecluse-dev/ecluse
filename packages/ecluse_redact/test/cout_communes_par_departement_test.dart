import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût de la table des communes par département (P2-386).
///
/// La table est une constante du programme (aucun chargement) ; la chaîne
/// d'un département n'est découpée qu'à la première lecture. Deux gardes :
/// la première lecture de chacun des départements reste brève, et le coût
/// reste linéaire quand le texte compte beaucoup de codes postaux seuls (la
/// ligne de commune est comparée à un ensemble, jamais parcourue).
void main() {
  const detecteur = AdresseDetector();

  test('première lecture de chaque département : moins de 2 s en tout', () {
    final depart = Stopwatch()..start();
    final deps = [
      for (var d = 1; d <= 95; d++) d.toString().padLeft(2, '0'),
      '971',
      '972',
      '973',
      '974',
      '976',
    ];
    for (final d in deps) {
      // Une commune inventée : jamais trouvée, la table du département est lue.
      final cp = d.length == 2 ? '${d}000' : '${d}00';
      detecteur.detect('Hugo Roux\n$cp\nZzzzville');
    }
    depart.stop();
    expect(depart.elapsedMilliseconds, lessThan(2000));
  });

  for (final (nom, motif) in [
    (
      'code postal seul puis commune du département',
      'Hugo Roux\n25290\nMontfaucon'
    ),
    ('commune hors table', 'Hugo Roux\n25290\nZzzzville'),
    ('code postal après un chiffre', 'BP 62\n25290\nMontfaucon'),
  ]) {
    test('coût linéaire : $nom', () async {
      await expectCroissanceLineaire((k) async {
        detecteur.detect(List.filled(k, motif).join('\n'));
      }, n: 1250, raison: nom);
    });
  }
}
