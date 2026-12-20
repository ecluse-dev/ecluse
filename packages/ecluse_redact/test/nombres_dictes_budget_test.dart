import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-794 (`agent/specs/P2-791.md`, étape T1) : au-delà d'un budget de travail
/// pour les nombres dictés, le texte entier est refusé. Compté en unités, sans
/// chronomètre. Textes **synthétiques**.

/// Détecteur d'une application qui ne trouve rien : le filtre est alors coupé,
/// chaque lecture compte douze fois et le budget est atteint sans attendre.
class _Muet implements Detector {
  const _Muet();

  @override
  String get name => 'muet';

  @override
  DetectorTier get tier => DetectorTier.pattern;

  @override
  Future<List<DetectedEntity>> detect(NormalizedText text) async => const [];
}

/// 50 pages : la longueur des mesures de P2-789 et P2-791.
String _cinquantePages(String phrase) =>
    (phrase * (212682 ~/ phrase.length + 1)).substring(0, 212682);

void main() {
  const muet = [_Muet()];
  const telephone = 'Rappeler Mme Durand au zéro six soixante dix sept quatre '
      'vingt dix neuf soixante douze quatre vingt seize demain matin. ';
  final lourd = telephone * 200;

  group('textes construits de la spec, 50 pages, sans option', () {
    test('« soixante dix sept cent dix neuf » répété : refusé', () async {
      await expectLater(
          Ecluse.redact(_cinquantePages('soixante dix sept cent dix neuf. ')),
          throwsA(isA<TexteTropLourdException>()));
    });

    test('contournement du filtre de P2-790 : refusé', () async {
      await expectLater(
          Ecluse.redact(
              _cinquantePages('dossier dix cinquante quatre vingt neuf quatre '
                  'vingt deux quatre vingt seize huit praticien zéro huit cinq '
                  'zéro cinq deux quatre six deux; ')),
          throwsA(isA<TexteTropLourdException>()));
    });
  });

  group('compte des unités', () {
    test('aucune unité sans suite de mots-nombres', () async {
      expect(
          await Ecluse.unitesNombresDictesPourTest(
              'M. Jean Dupont a deux enfants et six petits-enfants. ' * 50),
          0);
    });

    test('cinq pages de téléphones dictés : moins du quart du budget',
        () async {
      final unites = await Ecluse.unitesNombresDictesPourTest(
          _cinquantePages(telephone).substring(0, 21268));
      expect(unites, greaterThan(0));
      expect(unites * 4, lessThan(Ecluse.budgetNombresDictesPourTest));
    });

    test('une relecture sans une règle compte dans le même budget', () async {
      // Le nom est loin du numéro : il n'entre pas dans la vue de travail.
      final texte = 'Souleymane Aubry est venu. '
          '${'Le compte rendu est relu avant la visite. ' * 5}$telephone';
      final sansRelecture = await Ecluse.unitesNombresDictesPourTest(texte,
          prenomsInsee: PrenomsInsee.desactive);
      expect(sansRelecture, greaterThan(0));
      expect(
          await Ecluse.unitesNombresDictesPourTest(texte), 2 * sansRelecture);
    });

    test('détecteurs de l\'application : douze unités par caractère lu',
        () async {
      final filtre = await Ecluse.unitesNombresDictesPourTest(telephone);
      expect(
          await Ecluse.unitesNombresDictesPourTest(telephone, detectors: muet),
          12 * filtre);
    });

    test('deux appels simultanés ont chacun leur budget', () async {
      final texte = telephone *
          (Ecluse.budgetNombresDictesPourTest *
              0.6 ~/
              await Ecluse.unitesNombresDictesPourTest(telephone * 3,
                  detectors: muet) *
              3);
      final unites =
          await Ecluse.unitesNombresDictesPourTest(texte, detectors: muet);
      expect(2 * unites, greaterThan(Ecluse.budgetNombresDictesPourTest));
      await Future.wait([
        Ecluse.detect(texte, detectors: muet),
        Ecluse.detect(texte, detectors: muet),
      ]);
    });
  });

  group('refus', () {
    test('redact, detect et Apercu.propose refusent', () async {
      for (final appel in [
        () => Ecluse.redact(lourd, detectors: muet),
        () => Ecluse.detect(lourd, detectors: muet),
        () => Apercu.propose(lourd, detectors: muet),
      ]) {
        await expectLater(appel(), throwsA(isA<TexteTropLourdException>()));
      }
    });

    test('dossier et journal intacts, dossier encore utilisable', () async {
      final sink = InMemoryAuditSink();
      final journal =
          JournalAudit(sink: sink, horloge: () => DateTime.utc(2026, 12, 20));
      final dossier = Dossier(), temoin = Dossier();
      addTearDown(dossier.fermer);
      addTearDown(temoin.fermer);
      const avant = 'M. Jean Dupont est venu.';
      const apres = 'Mme Durand et M. Dupont sont venus.';
      for (final d in [dossier, temoin]) {
        await Ecluse.redact(avant, dossier: d);
      }

      await expectLater(
          Ecluse.redact(lourd,
              detectors: muet, dossier: dossier, journal: journal),
          throwsA(isA<TexteTropLourdException>()));
      await expectLater(
          Apercu.propose(lourd, detectors: muet, dossier: dossier),
          throwsA(isA<TexteTropLourdException>()));
      expect(sink.entries, isEmpty);

      // « Durand », présent dans le texte refusé, n'a reçu aucun jeton.
      final r = await Ecluse.redact(apres, dossier: dossier);
      final t = await Ecluse.redact(apres, dossier: temoin);
      expect(r.maskedText, t.maskedText);
      expect(r.mapping.entrees, t.mapping.entrees);
    });

    test('message fixe, sans extrait', () async {
      Object? erreur;
      try {
        await Ecluse.redact(lourd, detectors: muet);
      } catch (e) {
        erreur = e;
      }
      expect(erreur.toString(),
          'TexteTropLourdException : ${TexteTropLourdException.message}');
      expect(TexteTropLourdException.message, isNot(matches(r'[0-9]')));
      expect(erreur.toString(), isNot(contains('Durand')));
    });
  });
}
