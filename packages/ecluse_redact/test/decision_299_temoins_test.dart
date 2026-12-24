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
}
