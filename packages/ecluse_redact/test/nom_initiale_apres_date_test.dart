import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1247 : « 12/03 Quorvaux J. : » et « 08 h 00 Quorvaux J. : ». La date et
/// l'heure espacée ouvrent une ligne de transmission comme l'heure collée.
/// Noms inventés.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const tetes = [
    '12/03 ',
    '12/03/2026 ',
    '1/03/26 : ',
    '- 12/03 - ',
    '08 h 00 ',
    '08 h00 ',
    '8 h ',
    '8h5 ',
    '• 08 h 30 : ',
    '12/03 08 h 00 ',
    '12/03 08h00 ',
  ];

  test('nom et initiale derrière une date ou une heure espacée', () async {
    for (final tete in tetes) {
      for (final avant in ['', 'Secteur 2\n', 'Matin.\n']) {
        final t = '$avant${tete}Quorvaux J. : glycémie faite.';
        expect(await redige(t), isNot(contains('Quorvaux')), reason: t);
      }
    }
  });

  test('sans personne, rien n’est masqué', () async {
    for (final t in [
      '12/03 Vitamine C. : faite.',
      '08 h 00 Hépatite B. : contrôle prévu.',
      '12/03 Glycémie : faite.',
      '08 h 00 Pansement : à prévoir.',
      '12/03 Patient J. : à revoir.',
      '1/2 Dose B. : donnée.',
      '12/03 B.U. : négative.',
    ]) {
      expect(await redige(t), t);
    }
  });
}
