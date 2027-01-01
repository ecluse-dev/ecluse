import 'package:ecluse_demo/src/sas_server.dart';
import 'package:test/test.dart';

/// P2-1564 (`agent/specs/P2-1537.md`) : d'un message à l'autre, le sas suit le
/// numéro que son dossier donne à une même personne. Noms inventés.
void main() {
  Future<String> masque(SasSession s, String texte) async {
    final r = await s.redact(texte);
    expect(s.restore(r.text).$1, texte, reason: 'restauration exacte');
    return r.text;
  }

  test('une personne garde son numéro, chaque écriture son jeton', () async {
    final s = SasSession();
    expect(
        await masque(s, 'Mme Julie Zorbel est venue.'), '[NOM_1] est venue.');
    expect(await masque(s, 'Julie Zorbel repart.'), '[NOM_1.2] repart.');
    expect(await masque(s, 'ZORBEL Julie dort.'), '[NOM_1.3] dort.');
    expect(await masque(s, 'julie zorbel mange.'), '[NOM_1.4] mange.');
    expect(await masque(s, 'Mme Julie Zorbel dort.'), '[NOM_1] dort.');
  });

  test('la civilité peut venir après', () async {
    final s = SasSession();
    expect(await masque(s, 'Julie Zorbel est venue.'), '[NOM_1] est venue.');
    expect(await masque(s, 'Mme Julie Zorbel repart.'), '[NOM_1.2] repart.');
  });

  test('autre civilité et mention partielle : numéro neuf', () async {
    final s = SasSession();
    await masque(s, 'Mme Julie Zorbel est venue.');
    expect(await masque(s, 'M. Julie Zorbel est venu.'), '[NOM_2] est venu.');
    expect(await masque(s, 'Mme Zorbel repart.'), '[NOM_3] repart.');
  });

  test('deux homonymes de patronyme restent distincts', () async {
    final s = SasSession();
    expect(await masque(s, 'Paul Quorvaux est venu.'), '[NOM_1] est venu.');
    expect(
        await masque(s, 'Mme Lise Quorvaux est venue.'), '[NOM_2] est venue.');
    expect(await masque(s, 'Quorvaux va mieux.'), '[NOM_3] va mieux.');
    expect(await masque(s, 'Quorvaux dort.'), '[NOM_3] dort.');
    expect(await masque(s, 'QUORVAUX sort.'), '[NOM_4] sort.');
  });

  // Les deux messages ouvrent chacun un dossier ; un seul est gardé. Les
  // numéros de l'autre ne doivent rattacher personne à personne.
  test('deux premiers messages simultanés ne mélangent pas les numéros',
      () async {
    final s = SasSession();
    final textes = ['Mme Julie Zorbel est venue.', 'Paul Quorvaux est venu.'];
    final rendus = await Future.wait([for (final t in textes) s.redact(t)]);
    for (var i = 0; i < textes.length; i++) {
      expect(s.restore(rendus[i].text).$1, textes[i]);
    }
    for (final (texte, attendu) in [
      ('PAUL QUORVAUX repart.', rendus[1].text),
      ('JULIE ZORBEL repart.', rendus[0].text),
    ]) {
      final numero = RegExp(r'NOM_\d+').firstMatch(attendu)![0]!;
      final rendu = await masque(s, texte);
      final obtenu = RegExp(r'NOM_\d+').firstMatch(rendu)![0]!;
      // Au pire un numéro neuf (dossier non gardé), jamais celui de l'autre.
      final autres = {
        for (final r in rendus) RegExp(r'NOM_\d+').firstMatch(r.text)![0]!
      }..remove(numero);
      expect(autres, isNot(contains(obtenu)), reason: texte);
    }
  });

  test('une session rouverte par le magasin ne reprend aucun lien', () async {
    final store = SasStore();
    await store.redact('s', 'Mme Julie Zorbel est venue.');
    store.ferme('s');
    expect((await store.redact('s', 'Julie Zorbel repart.')).text,
        '[NOM_2] repart.');
    expect((await store.redact('s', 'Mme Julie Zorbel dort.')).text,
        '[NOM_2.2] dort.');
  });
}
