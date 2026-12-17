import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-674 (famille F7 de P2-660) : un code postal seul sur sa ligne, sous une
/// ligne qui finit par un nom ou un établissement, est masqué même quand rien
/// ne le suit (ou qu'une ligne de prose le suit). Textes synthétiques ; chemin
/// mesuré : `Ecluse.redact`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  final sous = <String>[
    'Mme Durand\n25290',
    'Mme Durand\n\n25290',
    'Hugo Roux\n25290',
    'EHPAD Les Tilleuls\n25290',
    'Adresse :\nHugo Roux\n25290',
    'MME DURAND\n25290',
    'Hugo Roux\n25290\nMerci de confirmer le rendez-vous.',
    'EHPAD Les Tilleuls\r\n25290\r\n',
    'Mme Durand\n25290\nTél : 03 81 44 55 66',
    'Hugo Roux\n25290\npaul@example.org',
  ];
  for (final texte in sous) {
    test('masqué : ${texte.replaceAll('\n', '⏎').replaceAll('\r', '␍')}',
        () async {
      final r = await masque(texte);
      expect(r.maskedText, isNot(contains('25290')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('code postal masqué en type adresse', () async {
    final r = await masque('Mme Durand\n25290');
    expect(r.entities.where((e) => e.type == EntityType.adresse), hasLength(1));
  });

  group('inchangé : pas de nom ni d\'établissement sur la ligne d\'avant', () {
    for (final texte in [
      'Score final :\n25290',
      'Total\n25290',
      'Quantité commandée\n25290\nPièces.',
      '25290',
      'Mme Durand\n12345\nBon', // existant : masqué comme avant ou non, mesuré
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
    test('un code postal sans département n\'est pas masqué', () async {
      final r = await masque('Mme Durand\n00000');
      expect(r.maskedText, contains('00000'));
    });
  });
}
