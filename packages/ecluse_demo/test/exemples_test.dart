import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:test/test.dart';

/// Chaque document d'exemple est contrôlé avant d'être montré (spec P2-417
/// § 4) : valeurs sensibles absentes du texte masqué, avertissements
/// attendus, comptes par type figés, restauration exacte, et effet de
/// `prenomsInsee` **mesuré** avec et sans (chemin : `Ecluse.redact`).
final class _Echo implements LlmClient {
  @override
  Future<String> complete(String maskedText, {required String instruction}) =>
      Future.value(maskedText);
}

Map<String, int> _comptes(List<DetectedEntity> es) {
  final c = <String, int>{};
  for (final e in es) {
    c[e.type.name] = (c[e.type.name] ?? 0) + 1;
  }
  return c;
}

void main() {
  late EcluseReference ref;

  setUpAll(() async {
    ref = EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
    await ref.preload();
    await ref.rareDiseases.load();
    await ref.firstNameFrequencies.load();
  });

  Future<RedactResult> masque(DemoSample s, {required bool insee}) =>
      Ecluse.redact(s.text,
          dossier: Dossier(regle: RegleNoms.inclusion),
          riskReference: ref,
          maladiesRares: ref.rareDiseases,
          prenomsInsee: insee
              ? PrenomsInsee(ref.firstNameFrequencies)
              : PrenomsInsee.desactive);

  test('trois documents, titres distincts et consignes non vides', () {
    expect(exemplesMedicoSocial, hasLength(3));
    expect({for (final s in exemplesMedicoSocial) s.title}, hasLength(3));
    for (final s in exemplesMedicoSocial) {
      expect(s.instruction, isNotEmpty);
    }
  });

  test('aucun nom de structure ni d\'établissement réel (règle 2)', () {
    for (final s in exemplesMedicoSocial) {
      expect(s.text, isNot(matches(RegExp(r'ADAPEI|APF|ESAT [A-Z]|Foyer'))));
    }
  });

  group('compte rendu d\'atelier', () {
    const valeurs = [
      'Souleymane',
      'Keita',
      'Maëlys',
      'Quéré',
      'Anouar',
      'Benali',
      'Lambert',
    ];

    test('avec prenomsInsee : tout est masqué, 8 noms', () async {
      final r = await masque(compteRenduAtelierSample, insee: true);
      for (final v in valeurs) {
        expect(r.maskedText, isNot(contains(v)), reason: v);
      }
      expect(_comptes(r.entities), {'nom': 8});
      expect(r.warnings, isEmpty);
    });

    // P2-575 : « Maëlys Quéré et Anouar Benali » : le nom qui suit « et » un nom
    // masqué l'est à son tour. P2-1835 : la liste d'en-tête lit aussi le nom
    // composé « Souleymane Keita » ; il n'est pas appris (liste), sa reprise
    // dans le corps reste en clair.
    test('sans prenomsInsee : un nom reste en clair (effet mesuré)', () async {
      final r = await masque(compteRenduAtelierSample, insee: false);
      expect(_comptes(r.entities), {'nom': 6});
      expect(r.maskedText, contains('Présents : [NOM_1], [NOM_2] et [NOM_3].'));
      expect(r.maskedText, contains('Souleymane Keita a assuré'));
      // La reprise « Anouar Benali a demandé » reste en clair comme sur `main`
      // (effet mesuré, hors de P2-575).
      expect(r.maskedText, isNot(contains('Quéré')));
      expect(r.maskedText, isNot(contains('Lambert')));
    });
  });

  group('note de transmission', () {
    test('masqué : nom, date, maladie rare, téléphone ; effet INSEE nul',
        () async {
      for (final insee in [false, true]) {
        final r = await masque(noteTransmissionSample, insee: insee);
        for (final v in [
          'Rosalie',
          'Perrot',
          '14 mars 1958',
          'Rett',
          '06 12 34 56 78',
          'Garnier',
        ]) {
          expect(r.maskedText, isNot(contains(v)), reason: '$v insee=$insee');
        }
        expect(_comptes(r.entities),
            {'nom': 2, 'dateNaissance': 1, 'maladieRare': 1, 'telephone': 1});
        expect(r.warnings, isEmpty);
      }
    });

    test('le nom attesté par la seule tournure est « à vérifier »', () async {
      final p = await Apercu.propose(noteTransmissionSample.text,
          dossier: Dossier(regle: RegleNoms.inclusion));
      expect([for (final i in p.aVerifier) p.entites[i].valeur], ['Garnier']);
    });
  });

  group('courrier à une famille', () {
    test('NIR à clé valide, adresse et noms masqués ; effet INSEE nul',
        () async {
      for (final insee in [false, true]) {
        final r = await masque(courrierFamilleSample, insee: insee);
        for (final v in [
          'Quéré',
          'Maëlys',
          '056 123',
          '31 rue des Lilas',
          '56100',
          'Lorient',
          'Lambert',
        ]) {
          expect(r.maskedText, isNot(contains(v)), reason: '$v insee=$insee');
        }
        expect(_comptes(r.entities), {'nom': 3, 'adresse': 1, 'nir': 1});
        expect(r.warnings, isEmpty);
      }
    });

    test('le NIR est structurel : non refusable dans l\'aperçu', () async {
      final p = await Apercu.propose(courrierFamilleSample.text,
          dossier: Dossier(regle: RegleNoms.inclusion));
      final nir = p.entites.firstWhere((e) => e.type == EntityType.nir);
      expect(nir.tier, DetectorTier.structural);
    });
  });

  group('trajet complet par le service de démo', () {
    for (final s in exemplesMedicoSocial) {
      test('${s.title} : restauration exacte, aucun jeton non restauré',
          () async {
        final r = await RedactService(_Echo(), reference: ref)
            .process(s.text, instruction: s.instruction);
        expect(r.restoredText, s.text);
        expect(r.nonRestaures, isEmpty);
        expect(r.warnings, isEmpty);
      });
    }
  });
}
