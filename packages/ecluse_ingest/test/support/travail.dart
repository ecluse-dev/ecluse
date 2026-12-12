import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ecluse_ingest/src/ingest_result.dart';
import 'package:ecluse_ingest/src/pdf/pdf_graphics_source.dart';
import 'package:ecluse_ingest/src/pdf/pdf_guard.dart';
import 'package:test/test.dart';

/// Gardes de coût PDF jugées sans horloge murale (P2-603, décision 127).
///
/// Pourquoi : les tests de coût d'`ecluse_ingest` exigeaient une lecture ou
/// un refus « en moins de 1 s », mesuré à l'horloge murale. Ces seuils
/// échouaient au hasard en CI sans régression (1,03 à 1,34 s pour
/// `pdf_reexecutions_test`, 1,01 à 1,12 s pour
/// `pdf_formulaires_redessines_test`), jusqu'à bloquer des PR de
/// documentation. Ce qu'ils gardaient ne dépend pas de la charge :
///
/// - l'issue (motif de refus ou texte lu) ;
/// - le moment du refus : la page refusée n'est **pas** remise à
///   `pdf_graphics`, dont l'exécution coûtait les secondes que les seuils
///   voulaient éviter ([Releve.pagesExtraites]), et aucune page ne l'est
///   avant le jugement de la marche ([Releve.avantJugement], réserve M1 de
///   la sonde de #988) ;
/// - le travail de la marche : chaque relevé en octets reste sous le plafond
///   décodé d'une page, une fois par page jugée ; la règle Type3 n'examine
///   pas plus de procédures que la mesure n'en parcourt (critère de la
///   décision 100).
///
/// Le budget de lexèmes exécutés (P2-503, P2-564) et le budget
/// d'exécutions de formulaires (P2-502) ne sont pas relus ici : une page
/// qui les dépasse est refusée avec son motif, que le test vérifie déjà.
///
/// Non couvert, comme dans `pdf_reexecutions_test.dart` : un passage de
/// lexique de plus sur des octets déjà comptés (mutant M2 de la sonde de
/// #988) ne change aucun relevé ; l'ancien seuil à l'horloge ne le voyait
/// pas non plus.
final class Releve {
  Releve._(List<Object> m, this.maxParPage)
      : verdict = m[0] as String,
        pagesExtraites = m[1] as int,
        avantJugement = m[2] as int,
        mesures = m[3] as int,
        decodesRegle = m[4] as int,
        relus = m[5] as int,
        tries = m[6] as int,
        type3Parcourues = m[7] as int,
        type3Examinees = m[8] as int,
        executionsFormulaires = m[9] as int;

  /// Code de refus, `'texte:<texte lu>'`, ou `'délai dépassé'`.
  final String verdict;

  /// Plafond décodé d'une page passé à la source.
  final int maxParPage;

  /// [PdfMeasureWork.pagesExtracted].
  final int pagesExtraites;

  /// [PdfMeasureWork.pagesExtractedBeforeJudgment].
  final int avantJugement;

  /// [PdfMeasureWork.measuredBytes].
  final int mesures;

  /// [PdfMeasureWork.ruleDecodedBytes].
  final int decodesRegle;

  /// [PdfMeasureWork.scannedBytes].
  final int relus;

  /// [PdfMeasureWork.prefilteredBytes].
  final int tries;

  /// [PdfMeasureWork.type3ProcsWalked].
  final int type3Parcourues;

  /// [PdfMeasureWork.type3ProcsJudged].
  final int type3Examinees;

  /// [PdfMeasureWork.formExecutions].
  final int executionsFormulaires;

  @override
  String toString() => 'verdict $verdict, pages extraites $pagesExtraites '
      '(avant jugement $avantJugement), octets mesurés $mesures, décodés par '
      'la règle $decodesRegle, relus $relus, triés $tries, Type3 '
      '$type3Examinees/$type3Parcourues, formulaires $executionsFormulaires';
}

/// Exécute [ingestPdf] sur [pdf] dans un isolat, avec une horloge à
/// l'arrêt : l'issue ne dépend pas de la charge de la machine (le plafond
/// de durée du garde est testé à part, horloge injectée, dans
/// `pdf_guard_test.dart`). [delai] n'est qu'un filet contre un blocage :
/// l'isolat est tué au-delà, et le verdict vaut `'délai dépassé'`.
Future<Releve> ingestionComptee(Uint8List pdf,
    {int maxPerPage = 32 * 1024 * 1024,
    Duration delai = const Duration(seconds: 60)}) async {
  final port = ReceivePort();
  final isolat = await Isolate.spawn((List<Object> m) {
    final w = PdfMeasureWork();
    final r = ingestPdf(m[0] as Uint8List,
        source: PdfGraphicsTextSource(
            work: w,
            maxDecodedBytesPerPage: m[2] as int,
            maxDecodedBytesTotal: 4 * (m[2] as int)),
        clock: _HorlogeArretee());
    (m[1] as SendPort).send(<Object>[
      switch (r) {
        IngestRefused(:final code) => code ?? 'refus sans motif',
        IngestedText(:final text) => 'texte:$text',
      },
      w.pagesExtracted,
      w.pagesExtractedBeforeJudgment,
      w.measuredBytes,
      w.ruleDecodedBytes,
      w.scannedBytes,
      w.prefilteredBytes,
      w.type3ProcsWalked,
      w.type3ProcsJudged,
      w.formExecutions,
    ]);
  }, [pdf, port.sendPort, maxPerPage]);
  try {
    final m = await port.first.timeout(delai) as List;
    return Releve._(m.cast<Object>(), maxPerPage);
  } on TimeoutException {
    return Releve._(['délai dépassé', -1, -1, 0, 0, 0, 0, 0, 0, 0], maxPerPage);
  } finally {
    isolat.kill(priority: Isolate.immediate);
    port.close();
  }
}

/// Vérifie le travail relevé par [ingestionComptee] (voir [Releve]).
///
/// [pagesExtraites] : pages remises à la bibliothèque. Par défaut, 0 pour
/// un refus (la marche refuse la première page) et 1 pour un document lu
/// (une page) ; le test donne le compte d'un document de plusieurs pages.
void expectTravailBorne(Releve r, {int? pagesExtraites}) {
  expect(r.verdict, isNot('délai dépassé'));
  pagesExtraites ??= r.verdict.startsWith('texte:') ? 1 : 0;
  expect(r.avantJugement, 0,
      reason: 'page exécutée par la bibliothèque avant la marche : $r');
  expect(r.pagesExtraites, pagesExtraites, reason: '$r');
  // Une page jugée ne décode pas plus que le plafond d'une page ; la page
  // refusée, la dernière, non plus.
  final plafond = r.maxParPage * (r.pagesExtraites + 1);
  expect(r.mesures, lessThanOrEqualTo(plafond), reason: '$r');
  expect(r.decodesRegle, lessThanOrEqualTo(plafond), reason: '$r');
  expect(r.relus, lessThanOrEqualTo(plafond), reason: '$r');
  expect(r.tries, lessThanOrEqualTo(plafond), reason: '$r');
  expect(r.type3Examinees, lessThanOrEqualTo(r.type3Parcourues), reason: '$r');
}

/// Horloge dont le temps écoulé reste nul.
final class _HorlogeArretee implements Stopwatch {
  @override
  Duration get elapsed => Duration.zero;
  @override
  int get elapsedMicroseconds => 0;
  @override
  int get elapsedMilliseconds => 0;
  @override
  int get elapsedTicks => 0;
  @override
  int get frequency => 1000000;
  @override
  bool get isRunning => true;
  @override
  void reset() {}
  @override
  void start() {}
  @override
  void stop() {}
}
