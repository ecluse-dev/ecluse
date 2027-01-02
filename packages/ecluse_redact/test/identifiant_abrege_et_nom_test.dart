// P2-1878 : même défaut que la sonde de #2576, sous les intitulés abrégés. Le
// patronyme d'une case « métier Nom numéro » reste appris par le dossier.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  test('le dossier apprend le patronyme de la case', () async {
    for (final intitule in const [
      'dossier_no', 'IPPNumber', 'pat_num', 'NumPat', 'ref_salarie', //
    ]) {
      for (final metier in const ['kiné', 'infirmière', 'éducateur']) {
        final dossier = Dossier();
        for (final piece in [
          '$intitule;statut\n$metier Zorvor 483920;actif',
          'Rappeler Zorvor.',
        ]) {
          final r = await Ecluse.redact(piece, dossier: dossier);
          expect(Ecluse.restore(r.maskedText, r.mapping), piece);
          expect(r.maskedText, isNot(contains('Zorvor')), reason: piece);
          expect(r.maskedText, isNot(contains('483920')), reason: piece);
        }
      }
    }
  });
}
