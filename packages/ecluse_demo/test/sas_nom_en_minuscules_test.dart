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

  group('un nom qui est aussi un mot', () {
    const pieges = 'Il ne faut pas la lever. Il mange un petit pain blanc. '
        'Le petit dort encore.';

    for (final nom in ['Petit', 'Blanc', 'Lever']) {
      test('$nom : les phrases ordinaires restent intactes dans le sas',
          () async {
        final sas = SasSession();
        await sas.redact('Mme Julie $nom est arrivée.');
        expect((await sas.redact(pieges)).text, pieges);
      });
    }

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
