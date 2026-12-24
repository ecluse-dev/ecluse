import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-992 : depuis P2-978, « À LA DEMANDE DE LORET ÉPOUSE MARC » masquait la
/// préposition « DE » avec le nom. Derrière un mot qui appelle un complément
/// (« DEMANDE DE », « DOSSIER DE », « FILLE DE »), « DE » reste lisible ; le
/// patronyme et le prénom restent masqués. Noms fabriqués.
void main() {
  const noms = [
    'LORET', 'QUORVEL', 'MALVAUX', 'DESTRAC', 'GUIMARD', //
    'PERROT', 'VASSEUR', 'AUBRENAY', 'TESSONNIER', 'KERVADEC',
  ];
  const prenoms = ['MARC', 'PIERRE', 'HÉLÈNE', 'Jérôme'];
  const etiquettes = ['ÉPOUSE', 'ALLERGIES', 'PATIENTE', 'NOM'];
  const appels = [
    'À LA DEMANDE', 'LE DOSSIER', 'FILLE', 'Fille', 'FILS', 'COURRIER', //
    'EN PRÉSENCE', 'À LA\u00A0DEMANDE',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('« DE » reste lisible, le patronyme et le prénom masqués', () async {
    final fautes = <String>[];
    for (final appel in appels) {
      for (final nom in noms) {
        for (final prenom in prenoms) {
          for (final etiquette in etiquettes) {
            final sortie =
                await masque('Vu : $appel DE $nom $etiquette $prenom.');
            if (!sortie.contains('$appel DE [NOM_') ||
                sortie.contains(nom) ||
                sortie.contains(prenom)) {
              fautes.add(sortie);
            }
          }
        }
      }
    }
    expect(fautes, isEmpty, reason: '${fautes.length} fautes');
  });

  // Une civilité, un prénom, une étiquette de personne, un début de ligne ou
  // un mot quelconque : « DE » est la particule, masquée avec le nom.
  for (final avant in [
    'Mme ', 'M. ', 'Vu Tymea ', 'Vu ', 'PATIENT ', 'NOM ', '', //
    'DEMANDE\n', 'DEMANDE : ', 'DEMANDE, ',
  ]) {
    test('particule masquée derrière « ${avant.trim()} »', () async {
      for (final nom in noms) {
        final sortie = await masque('${avant}DE $nom ALLERGIES PIERRE.');
        expect(sortie, isNot(contains('DE [NOM_')));
        expect(sortie, isNot(contains(nom)));
      }
    });
  }

  test('« DE LA » n’est pas rogné', () async {
    final sortie = await masque('DEMANDE DE LA DESTRAC ALLERGIES PIERRE.');
    expect(sortie, isNot(contains('DE LA')));
  });
}
