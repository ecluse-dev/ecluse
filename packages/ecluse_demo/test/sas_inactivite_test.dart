import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:test/test.dart';

/// P2-647 (décision 141, option A de la spec P2-643) : la table de
/// correspondance d'une session du sas ne survit ni à 60 minutes d'inactivité
/// ni à la fermeture de la session. Horloge virtuelle : aucun test n'attend.
void main() {
  late DateTime maintenant;
  late SasStore store;

  setUp(() {
    maintenant = DateTime.utc(2026, 12, 16, 12);
    store = SasStore(maintenant: () => maintenant);
  });

  Future<String> masque(String id, String texte) async =>
      (await store.sessionFor(id).redact(texte)).text;

  test('une session active a sa table ; restauration exacte', () async {
    expect(await masque('s1', 'M. Jean Dupont est présent.'),
        '[NOM_1] est présent.');
    final (restaure, non) = store.existing('s1')!.restore('Bonjour [NOM_1].');
    expect(restaure, 'Bonjour M. Jean Dupont.');
    expect(non, isEmpty);
  });

  test('inactive depuis 60 min : plus de session, plus de table', () async {
    await masque('s1', 'M. Jean Dupont est présent.');
    final ancienne = store.existing('s1')!;

    maintenant = maintenant.add(const Duration(minutes: 59, seconds: 59));
    expect(store.existing('s1'), isNotNull, reason: 'pas encore 60 min');

    // `existing` ne prolonge pas la vie de la session : seule une requête le
    // fait. 59 min 59 s après la dernière utilisation, il reste 1 s.
    maintenant = maintenant.add(const Duration(seconds: 1));
    expect(store.existing('s1'), isNull);

    // La table de l'objet oublié est vidée, pas seulement déréférencée.
    final (restaure, non) = ancienne.restore('Bonjour [NOM_1].');
    expect(restaure, 'Bonjour [NOM_1].');
    expect(non.map((j) => '${j.type}_${j.numero}'), ['NOM_1']);
  });

  test('chaque utilisation repousse l\'expiration', () async {
    await masque('s1', 'M. Jean Dupont est présent.');
    maintenant = maintenant.add(const Duration(minutes: 40));
    store.existing('s1')!.restore('[NOM_1]'); // restauration = utilisation
    maintenant = maintenant.add(const Duration(minutes: 40));
    expect(store.existing('s1'), isNotNull,
        reason: '40 min depuis la dernière');
    maintenant = maintenant.add(const Duration(minutes: 20));
    expect(store.existing('s1'), isNull);
  });

  test(
      'après expiration, la même session repart avec une table vide mais '
      'continue sa numérotation (jeton 1 jamais réattribué)', () async {
    await masque('s1', 'M. Jean Dupont est présent.');
    maintenant = maintenant.add(const Duration(minutes: 61));
    // Un nouveau prompt crée une session neuve : Alice reçoit [NOM_2], et
    // l'ancienne table n'est plus là pour restaurer Jean. Un [NOM_1] encore
    // cité par Claude reste tel quel et signalé, jamais restauré en Alice.
    expect(await masque('s1', 'Mme Alice Martin part.'), '[NOM_2] part.');
    final (restaure, non) = store.existing('s1')!.restore('[NOM_1] [NOM_2]');
    expect(restaure, '[NOM_1] Mme Alice Martin');
    expect(non.map((j) => '${j.type}_${j.numero}'), ['NOM_1']);
  });

  test('une session expirée est purgée dès qu\'une autre est demandée',
      () async {
    await masque('vieille', 'M. Jean Dupont est présent.');
    final vieille = store.existing('vieille')!;
    maintenant = maintenant.add(const Duration(minutes: 61));
    await masque('autre', 'Mme Alice Martin part.');
    final (restaure, _) = vieille.restore('[NOM_1]');
    expect(restaure, '[NOM_1]', reason: 'table de la vieille session vidée');
  });

  test('session fermée : vidée tout de suite, sans attendre 60 min', () async {
    await masque('s1', 'M. Jean Dupont est présent.');
    final session = store.existing('s1')!;
    expect(store.ferme('s1'), isTrue);
    expect(store.existing('s1'), isNull);
    final (restaure, _) = session.restore('[NOM_1]');
    expect(restaure, '[NOM_1]');
    expect(store.ferme('s1'), isFalse, reason: 'déjà fermée : sans effet');
    expect(store.ferme('inconnue'), isFalse);
  });

  test('éviction (plus de maxSessions) : la table évincée est vidée', () async {
    final petit = SasStore(maxSessions: 1, maintenant: () => maintenant);
    await petit.sessionFor('a').redact('M. Jean Dupont est présent.');
    final a = petit.existing('a')!;
    petit.sessionFor('b');
    expect(petit.existing('a'), isNull);
    expect(a.restore('[NOM_1]').$1, '[NOM_1]');
  });

  test('durée d\'inactivité réglable ; valeur nulle ou négative refusée', () {
    final court = SasStore(
        inactivite: const Duration(minutes: 5), maintenant: () => maintenant);
    court.sessionFor('s1');
    maintenant = maintenant.add(const Duration(minutes: 5));
    expect(court.existing('s1'), isNull);
    expect(() => SasStore(inactivite: Duration.zero), throwsArgumentError);
    expect(() => SasStore(inactivite: const Duration(minutes: -1)),
        throwsArgumentError);
  });

  test('le message d\'erreur ne contient aucune valeur', () {
    try {
      SasStore(inactivite: Duration.zero);
    } on ArgumentError catch (e) {
      expect(e.toString(), isNot(contains('Dupont')));
    }
  });
}
