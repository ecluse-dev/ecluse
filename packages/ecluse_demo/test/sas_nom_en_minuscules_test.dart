import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1279 : un nom déjà masqué, récrit tout en minuscules, partait en clair
/// dans un même texte et dans la session du sas. Noms inventés.
void main() {
  const annonce = 'Mme Julie Quorvaux a refusé le repas.';
  const reprise = 'quorvaux va mieux, prévenir quorvaux.';

  test('même texte : la reprise en minuscules est masquée et se restaure',
      () async {
    const texte = '$annonce relance : $reprise';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('quorvaux')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('session du sas : le message suivant ne laisse rien passer', () async {
    final sas = SasSession();
    await sas.redact(annonce);
    final masque = (await sas.redact(reprise)).text;
    expect(masque, isNot(contains('quorvaux')));
    expect(sas.restore(masque).$1, reprise);
  });

  group('un nom qui est aussi un mot (P2-1605, choix C du mainteneur)', () {
    // Aucun verbe de personne connu, ou un déterminant devant : ces formes
    // partaient en clair avant P2-1605. Le mot ordinaire homonyme est masqué
    // aussi, c'est le coût accepté (décision 375), et il se restaure.
    const phrases = [
      'On a prévenu petit ce matin.',
      'La chambre de petit est prête.',
      'Il mange un petit pain blanc.',
    ];

    for (final phrase in phrases) {
      test('masqué et restauré à l’identique : $phrase', () async {
        final sas = SasSession();
        await sas.redact('Mme Julie Petit est arrivée.');
        final masque = (await sas.redact(phrase)).text;
        expect(masque, isNot(contains('petit')));
        expect(masque, contains('[NOM_'));
        expect(sas.restore(masque).$1, phrase);
      });
    }

    test('sans personne de ce nom dans la session, le mot reste lisible',
        () async {
      final sas = SasSession();
      await sas.redact('Mme Julie Quorvaux est arrivée.');
      const texte = 'Il mange un petit pain blanc.';
      expect((await sas.redact(texte)).text, texte);
    });

    test('repris devant un verbe de personne ou derrière une civilité',
        () async {
      final sas = SasSession();
      await sas.redact('Mme Julie Petit est arrivée.');
      expect(
          (await sas.redact('petit va mieux.')).text, isNot(contains('petit')));
      expect((await sas.redact('vu mme petit hier.')).text,
          isNot(contains('petit')));
    });
  });

  group('un sigle clinique homonyme d’un patronyme', () {
    for (final sigle in ['eva', 'ide', 'gir']) {
      test('« $sigle » en minuscules reste lisible', () async {
        final sas = SasSession();
        final nom = '${sigle[0].toUpperCase()}${sigle.substring(1)}';
        await sas.redact('M. Paul $nom est venu.');
        final texte = 'Noter $sigle ce matin.';
        expect((await sas.redact(texte)).text, texte);
      });
    }
  });

  test('un nom appris ne prend ni un morceau de mot ni un mot composé',
      () async {
    final sas = SasSession();
    await sas.redact(annonce);
    const texte = 'Les quorvauxiennes et le quorvaux-bis.';
    expect((await sas.redact(texte)).text, texte);
  });

  test('la liste de l’application rattrape les minuscules (P2-1606)', () async {
    final dossier = Dossier(patronymesConnus: PatronymesConnus(['Quorvaux']));
    final r = await Ecluse.redact(reprise, dossier: dossier);
    expect(r.maskedText, isNot(contains('quorvaux')));
    dossier.fermer();
    expect(() => dossier.ajouterNomsDejaMasques(PatronymesConnus(['Quorvaux'])),
        throwsA(isA<DossierFermeException>()));
  });
}
