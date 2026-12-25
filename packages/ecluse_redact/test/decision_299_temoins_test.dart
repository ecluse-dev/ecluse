import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Témoins du pilote (décision 299) : états derrière « VEUVE », doses derrière
/// un identifiant.
void main() {
  test('« VEUVE » suivi d’un participe : rien n’est un nom', () async {
    for (final mot in [
      'RETRAITEE', 'RETRAITÉE', 'HOSPITALISEE', 'DECEDEE', 'APPAREILLEE', //
      'BISONTINE', 'DMLA', 'FLEURISTE', 'CARDIAQUE', 'FRANÇAISE',
    ]) {
      final texte = 'VEUVE $mot, VUE CE JOUR.';
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('« VEUVE LEE » reste masqué', () async {
    final r = await Ecluse.redact('VEUVE LEE, VUE CE JOUR.');
    expect(r.maskedText, isNot(contains('LEE')));
  });

  test('une dose jointe à un identifiant reste lisible', () async {
    final r = await Ecluse.redact('Matricule 46218, 15000 UI par jour.');
    expect(r.maskedText, endsWith(', 15000 UI par jour.'));
  });

  test('quantités et sigles joints à un identifiant (sonde de #1683)',
      () async {
    for (final fin in [
      'matricule 8821 ou 2500 UI par jour.', 'matricule 8821 et 1500 repas.',
      'matricule 882134 et 125000 k€.', 'matricule 882134, 125000 HT.', //
      'matricule CL-863940, CHU-100.', 'matricule CL-863940 et J-365.',
      'matricule CL-863940, COVID-2019.',
    ]) {
      final r = await Ecluse.redact('Le $fin');
      final suite = fin.substring(fin.indexOf(RegExp('(?: ou | et |, )')));
      expect(r.maskedText, endsWith(suite), reason: fin);
    }
    for (final deux in [
      'CL-863940 et MAT-75386',
      '882134 et 471902 Kervella'
    ]) {
      final r = await Ecluse.redact('Le matricule est $deux.');
      expect(r.maskedText, isNot(contains(RegExp('[0-9]{4}'))), reason: deux);
    }
  });
}
