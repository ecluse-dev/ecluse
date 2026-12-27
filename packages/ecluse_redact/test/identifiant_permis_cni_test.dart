import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1433 : permis et CNI derrière leur étiquette. Numéros inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  const etiquettes = [
    'Permis',
    'PERMIS',
    'Permis de conduire',
    'CNI',
    'N° CNI',
    'Carte d’identité',
    'Carte nationale d’identité',
    'Pièce d’identité',
  ];
  const valeurs = [
    '123456789012',
    '1234 5678 9012',
    '1234\u00A05678\u00A09012',
    '1234-5678-9012',
    '1234.5678.9012',
    '12AB34567',
  ];

  String phrase(String e, String v, int i) => switch (i) {
        0 => '$e : $v',
        1 => '$e $v',
        2 => '$e n° $v',
        3 => 'Son $e est le $v.',
        _ => '$e est le $v',
      };

  test('aucun chiffre du numéro ne reste derrière son étiquette', () async {
    final fuites = <String>[];
    for (final e in etiquettes) {
      for (final v in valeurs) {
        for (var i = 0; i < 5; i++) {
          final sortie = await masque(phrase(e, v, i));
          if (RegExp(r'\d{4}|34567').hasMatch(sortie)) fuites.add(sortie);
        }
      }
    }
    expect(fuites, isEmpty);
  });

  test('le complément collé part avec le numéro', () async {
    expect(await masque('Permis : 123456789012-34'),
        isNot(contains(RegExp('34'))));
    expect(await masque('CNI est le 1234 5678 9012/07'),
        isNot(contains('07')));
  });

  test('le texte est restauré à l’identique', () async {
    const t = 'Permis : 1234 5678 9012, CNI est le 123456789012.';
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  test('témoins : un nombre après « permis » ou « CNI » reste', () async {
    const temoins = [
      'La réforme a permis 150000 visites.',
      'Cela nous a permis 1250000 économies.',
      'Ces fonds ont permis 300000 repas.',
      'Le budget voté a permis 2024 2025.',
      'Permis de visite accordé pour 12 jours.',
      'Permis de construire 125000 logements.',
      'Permis 12 points restants.',
      'Le permis : 12/03/2026',
      'Permis de conduire : 2024',
      'Permis 150 000 € de travaux.',
      'Permis 2024-2025',
      'CNI valable jusqu’au 12/03/2026.',
      'CNI demandée le 3 mai, 1500 dossiers en attente.',
      'CNI, 150000 habitants concernés.',
      'Permis, 250000 candidats par an.',
      'Il a été permis 100000 dérogations.',
    ];
    for (final t in temoins) {
      expect(await masque(t), t);
    }
  });
}
