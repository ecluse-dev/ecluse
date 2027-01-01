import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1769 : le dossier apprend le nom présenté par « mme », « mr » ou « dr »,
/// comme le même texte le reprend déjà. Noms inventés par syllabes.
void main() {
  Future<String> suite(String presentation, String ensuite) async {
    final dossier = Dossier();
    await Ecluse.redact(presentation, dossier: dossier);
    final r = await Ecluse.redact(ensuite, dossier: dossier);
    expect(dossier.restore(r.maskedText), ensuite);
    dossier.fermer();
    // Une mention partielle reçoit un nouveau jeton (N1) : le numéro
    // n'importe pas ici.
    return r.maskedText.replaceAll(RegExp(r'NOM_\d+'), 'NOM');
  }

  test('le nom reste masqué dans la pièce suivante', () async {
    for (final civilite in ['mme', 'mr', 'dr', 'dr.']) {
      for (final (texte, attendu) in [
        ('Zelgofat dort mal.', '[NOM] dort mal.'),
        ('Le repas de Zelgofat est prêt.', 'Le repas de [NOM] est prêt.'),
        (
          'Zelgofat dort mal. Appeler la fille de Zelgofat.',
          '[NOM] dort mal. Appeler la fille de [NOM].'
        ),
      ]) {
        expect(await suite('Vu avec $civilite Zelgofat.', texte), attendu,
            reason: civilite);
      }
    }
  });

  test('le second mot lu comme nom est appris aussi', () async {
    expect(await suite('Vu avec mme Zelgofat Quorvaux.', 'Quorvaux rappelle.'),
        '[NOM] rappelle.');
  });

  test('repris avec sa capitale seulement', () async {
    expect(await suite('Vu avec mme Zelgofat.', 'un zelgofat posé là.'),
        'un zelgofat posé là.');
  });

  test('rien n’est appris derrière « pr » ni d’un mot écarté', () async {
    for (final (presentation, texte) in [
      ('rdv pr Doliprane demain.', 'Doliprane donné.'),
      ('Appeler mme Coordinateur avant midi.', 'Coordinateur absent.'),
      ('Vu le dr de Garde.', 'Garde de nuit.'),
    ]) {
      expect(await suite(presentation, texte), texte);
    }
  });

  test('« dr » apprend derrière un mot qui annonce une personne', () async {
    for (final avant in [
      'Vu par ', 'Vu avec ', 'Écrire au ', 'Avis du ', 'Vu le ', //
      'Voir ', 'Appeler ', '', 'Bien. ', 'Notes :\n- ',
    ]) {
      for (final civilite in ['dr', 'dr.', 'DR']) {
        expect(await suite('$avant$civilite Zelgofat.', 'Zelgofat rappelle.'),
            '[NOM] rappelle.',
            reason: '$avant$civilite');
      }
    }
  });

  // Sonde : « dr » pour « droit », « DR » pour « direction régionale ».
  test('« dr » et « DR » ailleurs n’apprennent rien', () async {
    for (final mot in [
      'Genou', 'Appui', 'Varus', 'Hallux', 'Méniscectomie', //
    ]) {
      expect(await suite('Douleur genou dr $mot depuis lundi.', '$mot gonflé.'),
          '$mot gonflé.');
    }
    for (final region in ['Occitanie', 'Normandie', 'Bourgogne']) {
      expect(
          await suite(
              'Courrier de la DR $region reçu.', 'Départ pour $region demain.'),
          'Départ pour $region demain.');
    }
  });
}
