import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1016 : une adresse étrangère ne prend jamais le premier nombre d'une date
/// ou d'une heure, que l'option `etendu` écarterait alors en entier.
void main() {
  const dates = [
    '12 mars 2026', '12 Mars 2026', '1er avril 2026', '2026-03-12', //
    '12/03/2026', '12.03.2026', '14h30', '14 h 30', '14:30',
  ];
  const devants = [
    'demeurant Maudlaan ',
    'Adresse : Quorvaux ',
    'Courrier au Ringstigen ',
    'Envoyé Via Roma, ',
    'Adresse : 75 Grangatan ',
    'Adresse : 12 Baker Street, ',
  ];

  test('dates et heures restent masquées en entier', () async {
    final perdues = <String>[];
    for (final devant in devants) {
      for (final date in dates) {
        final texte = '$devant$date au service.';
        final r = await Ecluse.redact(texte,
            etendu: {FamilleEtendue.dates, FamilleEtendue.heures});
        final temoin = await Ecluse.redact('Reçu le $date au service.',
            etendu: {FamilleEtendue.dates, FamilleEtendue.heures});
        // Seulement les formes que l'option masque quand elles sont seules.
        if (temoin.maskedText.contains(date)) continue;
        // « mars », « h30 », « /2026 » : la queue de la date.
        final queue = date.substring(date.length - 3);
        if (r.maskedText.contains(queue)) {
          perdues.add('$texte → ${r.maskedText}');
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
    expect(perdues, isEmpty, reason: perdues.take(6).join(' | '));
  });
}
