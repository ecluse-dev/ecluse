import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1235 : « Initiale. Nom » derrière un libellé de signature ou d'envoi.
/// Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('200 lignes, huit libellés, avec et sans particule : 0 en clair',
      () async {
    const debuts = ['Quor', 'Drou', 'Stel', 'Vaur', 'Bran'];
    const fins = ['vaux', 'vier', 'mont', 'elec', 'andin'];
    const libelles = [
      'Visa : ', 'Signature : ', 'Signature salarié : ', //
      'Signature du responsable : ', 'Signature de l’intéressé : ',
      'À : ', 'De : ', 'Visa: ',
    ];
    const particules = ['', 'du ', 'de ', 'Le ', 'd’'];
    var clair = 0;
    var n = 0;
    for (final d in debuts) {
      for (final f in fins) {
        for (final l in libelles) {
          final ligne = '${l}H. ${particules[n++ % 5]}$d$f';
          if ((await masque(ligne)).contains('$d$f')) clair++;
        }
      }
    }
    expect(n, 200);
    expect(clair, 0);
  });

  test('en capitales derrière le libellé', () async {
    expect(await masque('Le bon est visé.\nVisa : H. VAURELEC'),
        isNot(contains('VAURELEC')));
  });

  test('une liste avec particules', () async {
    final sortie = await masque('Présents : J. Le Gall, A. du Plessac');
    expect(sortie, isNot(contains('Gall')));
    expect(sortie, isNot(contains('Plessac')));
  });

  test('initiale composée et particule en capitales', () async {
    for (final texte in const [
      'De : M.-C. Vaurelec',
      'De : M.C. Vaurelec',
      'De : A. EL Vaurelec',
    ]) {
      expect(await masque(texte), isNot(contains('Vaurelec')), reason: texte);
    }
  });

  test('ce qui ne nomme personne reste inchangé', () async {
    for (final texte in const [
      'Visa : B.',
      'À : 14 h',
      'De : 8 h à 12 h',
      'Visa : A. Le reste suit.',
      'Article : L. 1110-4',
      'Visa : A. La directrice signe.',
      'De : L. 1110-4 du code',
      'Signé : J. Le Directeur',
    ]) {
      expect(await masque(texte), texte, reason: texte);
    }
  });
}
