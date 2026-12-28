import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// P2-1581 : un fil préparé d'avance sert une seule requête. Noms inventés.
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText,
          {required String instruction}) async =>
      maskedText;
}

void main() {
  late RedactService service;

  setUp(() => service = RedactService(_Echo(),
      reference: EcluseReference(
          fileAssets(assetsDir: '../ecluse_reference/assets'))));
  tearDown(() => service.arrete());

  test('deux requêtes ne partagent ni fil ni dossier', () async {
    await service.reservePrete();
    final premier = service.reserve!;
    final a = await service.process('Vu M. Zorbanec.', instruction: 'Résume.');
    // Le fil de la première requête est mort avec elle, et sa table avec lui.
    expect(premier.estFerme, isTrue);

    await service.reservePrete();
    final second = service.reserve!;
    expect(second, isNot(same(premier)));
    final b = await service.process('Vu M. Quivoudic.', instruction: 'Résume.');
    expect(second.estFerme, isTrue);

    // Un dossier partagé donnerait [NOM_2] à la seconde personne.
    expect(a.maskedText, contains('[NOM_1]'));
    expect(b.maskedText, contains('[NOM_1]'));
    expect(b.restoredText, contains('Quivoudic'));
    expect(b.restoredText, isNot(contains('Zorbanec')));
  });

  test('sans référence, aucun fil n\'est gardé', () async {
    final sans = RedactService(_Echo());
    await sans.reservePrete();
    expect(sans.reserve, isNull);
  });

  test('sans réserve prête, la requête ouvre son fil comme avant', () async {
    final r = await service.process('Vu M. Zorbanec.', instruction: 'Résume.');
    expect(r.maskedText, contains('[NOM_1]'));
  });

  test('le fil de l\'aperçu reste le sien jusqu\'à l\'envoi', () async {
    await service.reservePrete();
    final fil = service.reserve!;
    final apercu =
        await service.propose('Vu M. Zorbanec.', instruction: 'Résume.');
    expect(fil.estFerme, isFalse);
    await service.reservePrete();
    expect(service.reserve, isNot(same(fil)));
    final r = await service.processApercu(
        apercu.apercuId, const DecisionApercu(),
        text: 'Vu M. Zorbanec.', instruction: 'Résume.');
    expect(r.restoredText, contains('Zorbanec'));
    expect(fil.estFerme, isTrue);
  });

  // Un fil préparé garde les tables telles qu'elles étaient à sa préparation.
  for (final apresReserve in [false, true]) {
    test(
        'tables chargées après la création du service'
        '${apresReserve ? ', réserve déjà prête' : ''} : la requête les voit',
        () async {
      final reference =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      final tardif = RedactService(_Echo(), reference: reference);
      addTearDown(tardif.arrete);
      if (apresReserve) await tardif.reservePrete();
      await reference.preload();
      await reference.rareDiseases.load();
      await reference.firstNameFrequencies.load();

      final r = await tardif.process(
          'Son frère est porteur d’une drépanocytose.',
          instruction: 'Résume.');
      expect(r.maskedText, isNot(contains('drépanocytose')));
    });
  }
}
