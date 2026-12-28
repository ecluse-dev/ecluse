import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1313 : le sas détecte avec un `Dossier` gardé par session, et numérote
/// toujours lui-même, par valeur écrite. Noms inventés.
void main() {
  late SasStore store;
  setUp(() => store = SasStore());

  Future<String> masque(String texte, [String id = 's']) async =>
      (await store.redact(id, texte)).text;

  String restaure(String texte) => store.existing('s')!.restore(texte).$1;

  test('un nom seul lu par son contexte est masqué aux messages suivants',
      () async {
    expect(await masque('J’ajoute que Zebesque a chuté.'),
        'J’ajoute que [NOM_1] a chuté.');
    expect(await masque('Il dit que Zebesque était là.'),
        'Il dit que [NOM_1] était là.');
    expect(await masque('Zebesque aussi va mieux.'), '[NOM_1] aussi va mieux.');
  });

  test('une session n’apprend rien à une autre', () async {
    await masque('J’ajoute que Zebesque a chuté.');
    expect(await masque('Zebesque aussi va mieux.', 'autre'),
        'Zebesque aussi va mieux.');
  });

  test('une mention ambiguë garde le même numéro d’un message à l’autre',
      () async {
    await masque('Mme Julie Quorvaux et M. Paul Quorvaux arrivent.');
    final premier = await masque('Quorvaux va mieux.');
    expect(premier, '[NOM_3] va mieux.');
    expect(await masque('Quorvaux va mieux.'), premier);
  });

  test('écriture nouvelle d’une personne connue : restauration exacte',
      () async {
    await masque('Mme Julie Quorvaux a appelé.');
    const suite = 'QUORVAUX rappelle. Julie Quorvaux aussi, julie quorvaux.';
    final sortie = await masque(suite);
    expect(sortie.toLowerCase(), isNot(contains('quorvaux')));
    expect(restaure(sortie), suite);
  });

  test('« un petit pain » est masqué après un nom appris, et se restaure',
      () async {
    // P2-1605, choix C du mainteneur : le mot homonyme est le coût accepté.
    await masque('J’ajoute que M. Petit a chuté.');
    const texte = 'Il mange un petit pain.';
    final sortie = await masque(texte);
    expect(sortie, isNot(contains('petit')));
    expect(restaure(sortie), texte);
  });

  test('un texte refusé n’apprend rien au dossier de la session', () async {
    await masque('Mme Julie Quorvaux est arrivée.');
    await expectLater(
        store.redact(
            's',
            'J’ajoute que Zebesque a chuté.\n\n'
                'Nom;Prénom\nQuorvel;Solène\nMalvaux;Tymea;UHR'),
        throwsA(isA<TableauAmbiguException>()));
    expect(
        await masque('Zebesque aussi va mieux.'), 'Zebesque aussi va mieux.');
  });

  test('une session effacée ne masque plus', () async {
    final session = store.sessionFor('s');
    await session.redact('Mme Julie Quorvaux est arrivée.');
    store.ferme('s');
    await expectLater(session.redact('Quorvaux va mieux.'),
        throwsA(isA<DossierFermeException>()));
    expect(await masque('Mme Julie Quorvaux est arrivée.'), isNotEmpty);
  });

  test('deux premiers messages simultanés : masqués et restaurables', () async {
    const a = 'Mme Julie Quorvaux est arrivée.';
    const b = 'M. Paul Stelmont est parti.';
    final sorties = await Future.wait([masque(a), masque(b)]);
    expect(restaure(sorties[0]), a);
    expect(restaure(sorties[1]), b);
    expect(sorties.join(), isNot(contains('Quorvaux')));
    expect(sorties.join(), isNot(contains('Stelmont')));
  });
}
