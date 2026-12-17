import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// Décision 71 : le rapport DPO ne recopie que ce qui a une forme connue.
/// Chaque cas reprend le tableau de la sonde de la PR #756. Les noms sont
/// inventés et les clés (NIR, IBAN) calculées : aucune donnée réelle.
const _nir = '292079905607894';
const _iban = 'FR7620041010050500013402606';
const _valeurs = [
  'QUERCY', 'Quercy', 'Corentin', 'Vautrin', 'Odile', 'Fargeaud', 'Nadège',
  _nir, '185057511234529', _iban, '[NOM_1]', //
];

/// Entrée forgée (comme un journal relu par `AuditEntry.fromJson`) : la
/// chaîne n'est pas recalculée, seul le rapport est mis à l'épreuve.
AuditEntry _forge({
  String ts = '2026-11-02T08:14:00Z',
  String engine = 'ecluse_redact 0.2.0 [nir,iban]',
  Map<String, int> counts = const {'nir': 1},
}) =>
    AuditEntry(
      seq: 0,
      ts: ts,
      engine: engine,
      op: AuditOp.redact,
      counts: counts,
      reason: null,
      prev: auditGenesisHash,
      hash: 'x',
    );

/// Six entrées (au-delà du seuil de 5 : l'horodatage complet est affiché),
/// la première portant [ts].
List<AuditEntry> _six(String ts) => [
      _forge(ts: ts),
      for (var i = 1; i < 6; i++) _forge(ts: '2026-11-02T08:1$i:00Z'),
    ];

String _page(Iterable<AuditEntry> es) =>
    RapportDpo.html(AuditExporter.agrege(es));

void _aucuneValeur(String html) {
  for (final v in _valeurs) {
    expect(html.contains(v), isFalse, reason: 'valeur affichée');
  }
}

void main() {
  group('engine', () {
    test('forme stricte : version et nombre de détecteurs seulement', () {
      final html = _page([_forge()]);
      expect(html, contains('ecluse_redact 0.2.0, 2 détecteurs'));
      expect(html, isNot(contains('[nir,iban]')));
    });

    test('nom de détecteur d\'application : jamais affiché', () {
      final html = _page([
        _forge(engine: 'ecluse_redact 0.2.0 [nir,liste-Vautrin.Odile]'),
        _forge(engine: 'ecluse_redact 0.2.0 [185057511234529]'),
      ]);
      _aucuneValeur(html);
      expect(html, contains('ecluse_redact 0.2.0, 2 détecteurs'));
      expect(html, contains('ecluse_redact 0.2.0, 1 détecteur '));
    });

    test('nombre de détecteurs seul (au-delà de 200 caractères)', () {
      final html =
          _page([_forge(engine: 'ecluse_redact 0.2.0 [57 detecteurs]')]);
      expect(html, contains('ecluse_redact 0.2.0, 57 détecteurs'));
    });

    for (final engine in [
      'Corentin QUERCY 185057511234529',
      'ecluse_redact 0.2.0 [NOM_1] Quercy',
      'Odile Vautrin',
      'ecluse_redact $_nir [nir]',
      'ecluse_redact 0.2.0 [nir] Odile',
      'ecluse_redact 0.2 [nir]',
      'xecluse_redact 0.2.0 [nir]',
      'ecluse_redact 0.2.0 [nir,]',
    ]) {
      test(
          'moteur non standard sans le contenu : $engine'.replaceAll(_nir, 'N'),
          () {
        final html = _page([_forge(engine: engine)]);
        _aucuneValeur(html);
        expect(html, contains('1. moteur non standard'));
        expect(html, isNot(contains('ecluse_redact $_nir')));
      });
    }
  });

  group('counts', () {
    test('types inconnus : une ligne, sans clé ni quantité', () {
      final html = _page([
        _forge(counts: {'Odile Vautrin': 3, _nir: 7, 'nir': 1}),
      ]);
      _aucuneValeur(html);
      expect(html, contains('type non reconnu (2)'));
      expect(html, contains('<td>nir</td>'));
      // ni 3 ni 7 : leur somme ou leur valeur ne passent pas non plus.
      expect(html, isNot(contains('<td>3</td>')));
      expect(html, isNot(contains('<td>7</td>')));
    });

    test('sans type inconnu : aucune ligne « non reconnu »', () {
      expect(_page([_forge()]), isNot(contains('non reconnu')));
    });
  });

  group('ts', () {
    for (final ts in [
      '2026-11-02 Nadège Fargeaud $_iban',
      'Odile',
      '',
      '2026-13-02T08:14:00Z',
      '2026-02-30T08:14:00Z',
      '2026-11-02T25:14:00Z',
      '2026-11-02T08:14:00Z Corentin QUERCY',
      'Odile Vautrin 2026-11-02',
    ]) {
      test('refus explicite sans le texte : "$ts"'.replaceAll(_iban, 'I'), () {
        Object? erreur;
        try {
          _page(_six(ts));
        } catch (e) {
          erreur = e;
        }
        expect(erreur, isA<FormatException>(),
            reason: 'ni RangeError ni page produite');
        final message = (erreur! as FormatException).toString();
        _aucuneValeur(message);
        expect(message, contains('horodatage'));
        expect(message.contains(ts) && ts.length > 3, isFalse);
      });
    }

    test('ts correct : période affichée', () {
      expect(_page(_six('2026-11-02T08:14:00Z')),
          contains('2026-11-02T08:14:00Z'));
    });

    // P2-423 (point 4) : ces deux cas étaient acceptés en silence (seul le jour,
    // ou seules la première et la dernière entrée étaient lus). Ils sont
    // désormais refusés à motif fixe, comme les autres.
    test('moins de 5 entrées : horodatage mal formé refusé', () {
      expect(() => _page([_forge(ts: '2026-11-02 Nadège Fargeaud $_iban')]),
          throwsA(isA<FormatException>()));
    });

    test('ts d\'une entrée du milieu : refusé', () {
      final es = [
        for (var i = 0; i < 6; i++)
          _forge(
              ts: i == 3
                  ? 'Odile Vautrin 2026-11-02'
                  : '2026-11-02T08:1$i:00Z'),
      ];
      expect(() => _page(es), throwsA(isA<FormatException>()));
    });
  });

  group('API officielle', () {
    test('enregistrerRefusIngestion(moteur:) avec un nom et un NIR', () async {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(
          sink: sink, horloge: () => DateTime.utc(2026, 11, 3, 21, 30));
      for (final moteur in [
        'Corentin QUERCY 185057511234529',
        'Odile Vautrin'
      ]) {
        try {
          await j.enregistrerRefusIngestion(
              moteur: moteur, motif: AuditReason.other);
        } on ArgumentError {
          // refusé à l'écriture : rien à afficher non plus
        }
      }
      // P2-651 : un nom d'application inconnu est refusé à l'écriture aussi.
      await expectLater(
          j.enregistrerRefusIngestion(
              moteur: 'ecluse_redact 0.2.0 [Vautrin.Odile]',
              motif: AuditReason.other),
          throwsArgumentError);
      await j.enregistrerRefusIngestion(
          moteur: 'ecluse_redact 0.2.0 [nir]', motif: AuditReason.other);
      final html = _page(sink.entries);
      _aucuneValeur(html);
      expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
      expect(html, contains('ecluse_redact 0.2.0, 1 détecteur'));
    });
  });

  group('journal vide', () {
    test('jamais « intacte » : intégrité non vérifiable', () {
      final html = RapportDpo.html(AuditExporter.agrege(const []));
      expect(html.toLowerCase().contains('intacte'), isFalse);
      expect(html, contains('intégrité non vérifiable sans entrée'));
    });

    test('journal non vide et intact : « intacte » conservé', () {
      final es = <AuditEntry>[];
      for (var i = 0; i < 6; i++) {
        es.add(AuditChain.next(
            previous: es.isEmpty ? null : es.last,
            at: DateTime.utc(2026, 11, 2, 8, i),
            engine: 'ecluse_redact 0.2.0 [nir]',
            op: AuditOp.redact,
            counts: const {'nir': 1}));
      }
      expect(_page(es), contains('Chaîne : intacte'));
    });
  });

  test('AuditExporter : ts court → FormatException, pas RangeError', () {
    expect(() => AuditExporter.agrege([_forge(ts: 'Odile')]),
        throwsA(isA<FormatException>()));
  });
}
