import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// P2-423 (décision 72) : les champs libres et numériques du journal sont
/// bornés dans **toutes** les sorties (`toTexte()`, `toJson()`, `markdown()`,
/// `texte()` de l'AIPD, `RapportDpo.html()`). Chaque cas reprend un tableau de
/// la sonde de la PR #756 (deux passages). Les noms sont inventés, les NIR et
/// l'IBAN ont leur clé calculée : aucune donnée réelle.
const _nir = '292079905607894';
const _nir2 = '185057511234529';
const _iban = 'FR7620041010050500013402606';

/// Ce qui ne doit apparaître dans aucune sortie ni aucun message d'erreur.
const _valeurs = [
  'QUERCY', 'Quercy', 'Corentin', 'Vautrin', 'Odile', 'Fargeaud', 'Nadège',
  _nir, _nir2, _iban, '1850', '5751', '1234', '2920', '7990', '5607',
  '185057511234535', //
];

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

/// Six entrées : au-delà du seuil de 5, donc horodatage complet.
List<AuditEntry> _six({
  String engine = 'ecluse_redact 0.2.0 [nir,iban]',
  Map<String, int> counts = const {'nir': 1},
  String ts = '2026-11-02T08:14:00Z',
}) =>
    [
      _forge(engine: engine, counts: counts, ts: ts),
      for (var i = 1; i < 6; i++) _forge(ts: '2026-11-02T08:1$i:00Z'),
    ];

/// Les cinq sorties d'un même export.
Map<String, String> _sorties(Iterable<AuditEntry> es) {
  final x = AuditExporter.agrege(es);
  return {
    'toTexte': x.toTexte(),
    'toJson': jsonEncode(x.toJson()),
    'markdown': AipdRendu.markdown(x),
    'texte': AipdRendu.texte(x),
    'html': RapportDpo.html(x),
  };
}

void _aucuneValeur(Map<String, String> sorties, {String cas = ''}) {
  for (final MapEntry(:key, :value) in sorties.entries) {
    for (final v in _valeurs) {
      expect(value.contains(v), isFalse, reason: '$cas : « $v » dans $key');
    }
  }
}

/// Aucune valeur dans le message ni dans le `toString` d'une erreur.
void _erreurSansValeur(Object erreur, {String cas = ''}) {
  final texte = erreur.toString();
  for (final v in _valeurs) {
    expect(texte.contains(v), isFalse, reason: '$cas : « $v » dans $texte');
  }
}

Object? _attrape(void Function() f) {
  try {
    f();
  } catch (e) {
    return e;
  }
  return null;
}

void main() {
  group('engine : forme stricte dans toutes les sorties', () {
    const cas = [
      'Corentin QUERCY $_nir2',
      'ecluse_redact 0.2.0 [NOM_1] Quercy',
      'Odile Vautrin',
      // Chiffres d'un NIR découpés en « version » et en nombre de détecteurs
      // (deuxième passage de la sonde).
      'ecluse_redact 1850.5751.1234 [529 detecteurs]',
      'ecluse_core 2920.7990.5607 [nir]',
      'ecluse_redact 0.2.0 [185057511234529 detecteurs]',
      'ecluse_redact 0.2.0 [5291 detecteurs]',
      'ecluse_redact 0.2.0 [0 detecteurs]',
      'ecluse_redact 0.2.0 [nir] Odile',
    ];
    for (final engine in cas) {
      test('moteur non standard : ${engine.replaceAll(_nir2, 'N')}', () {
        final s = _sorties(_six(engine: engine));
        _aucuneValeur(s, cas: engine);
        for (final k in ['toTexte', 'markdown', 'texte', 'html']) {
          expect(s[k], contains('moteur non standard'), reason: k);
        }
      });
    }

    test('nom de détecteur d\'application : jamais affiché', () {
      final s = _sorties([
        _forge(engine: 'ecluse_redact 0.2.0 [nir,liste-Vautrin.Odile]'),
        _forge(engine: 'ecluse_redact 0.2.0 [$_nir2]'),
      ]);
      _aucuneValeur(s);
      for (final k in ['toTexte', 'markdown', 'texte']) {
        expect(s[k], contains('ecluse_redact 0.2.0 [2 detecteurs]'), reason: k);
        expect(s[k], contains('ecluse_redact 0.2.0 [1 detecteurs]'), reason: k);
      }
    });

    test('deux moteurs distincts : le changement de moteur reste compté', () {
      final x = AuditExporter.agrege([
        _forge(engine: 'ecluse_redact 0.2.0 [nir,liste-Vautrin.Odile]'),
        _forge(engine: 'ecluse_redact 0.2.0 [nir,rpps]'),
      ]);
      expect(x.changementsDeMoteur, 1);
    });
  });

  group('counts : types connus seulement', () {
    test('clé libre, NIR en clé : une mention sans nom ni quantité', () {
      final s = _sorties(_six(counts: {
        'Odile Vautrin': 3,
        _nir: 7,
        'nir': 1,
      }));
      _aucuneValeur(s);
      expect(s['html'], contains('type non reconnu (2)'));
      expect(s['toTexte'], isNot(contains('Vautrin')));
      expect(s['toTexte'], contains('types non reconnus : 2'));
      expect(s['markdown'], contains('types non reconnus : 2'));
      expect((jsonDecode(s['toJson']!) as Map)['types_non_reconnus'], 2);
    });

    test('sans type inconnu : ni mention ni clé JSON', () {
      final s = _sorties(_six());
      expect(s['toTexte'], isNot(contains('non reconnu')));
      expect(s['html'], isNot(contains('non reconnu')));
      expect(jsonDecode(s['toJson']!) as Map,
          isNot(contains('types_non_reconnus')));
    });
  });

  group('ts : relu comme date, sinon refus à motif fixe', () {
    const mauvais = [
      '2026-11-02 Nadège Fargeaud $_iban',
      '2026-11-02T10:00:00Z Vautrin',
      '2026-11-03 Vautrin',
      '2026-11-03 Odile Vautrin',
      'Odile',
      '',
      '2026-13-02T08:14:00Z',
      '2026-02-30T08:14:00Z',
      '2026-11-02T25:14:00Z',
      '2026-11-02T08:14:00Z\nVautrin',
      '2026-11-02', // jour seul : ce n'est pas ce que le journal écrit
    ];
    for (final ts in mauvais) {
      final nom = ts.replaceAll(_iban, 'I').replaceAll('\n', '⏎');
      test('première entrée : "$nom"', () {
        final e = _attrape(() => _sorties(_six(ts: ts)));
        expect(e, isA<FormatException>());
        _erreurSansValeur(e!, cas: nom);
        expect(e.toString(), contains('horodatage'));
      });
      test('au milieu de la chaîne : "$nom"', () {
        final es = _six();
        es[3] = _forge(ts: ts);
        final e = _attrape(() => _sorties(es));
        expect(e, isA<FormatException>());
        _erreurSansValeur(e!, cas: nom);
      });
      test('mode « au jour » (2 entrées) : "$nom"', () {
        final e = _attrape(() => _sorties([_forge(), _forge(ts: ts)]));
        expect(e, isA<FormatException>());
        _erreurSansValeur(e!, cas: nom);
      });
    }

    test('ts correct : période affichée', () {
      expect(_sorties(_six())['html'], contains('2026-11-02T08:14:00Z'));
    });
  });

  group('comptes : borne haute à l\'écriture et à la relecture', () {
    test('constante publique', () {
      expect(AuditChain.compteMaximal, 1000000);
    });

    test('à la borne : admis ; au-dessus : refus sans la valeur', () {
      final ok = AuditChain.next(
          at: DateTime.utc(2026, 11, 2),
          engine: 'ecluse_redact 0.2.0 [nir]',
          op: AuditOp.redact,
          counts: {'nir': AuditChain.compteMaximal});
      expect(ok.counts['nir'], AuditChain.compteMaximal);
      for (final n in [AuditChain.compteMaximal + 1, 185057511234529]) {
        final e = _attrape(() => AuditChain.next(
            at: DateTime.utc(2026, 11, 2),
            engine: 'ecluse_redact 0.2.0 [nir]',
            op: AuditOp.redact,
            counts: {'nir': n}));
        expect(e, isA<ArgumentError>());
        _erreurSansValeur(e!);
        expect(e.toString().contains('$n'), isFalse);
      }
    });

    test('API officielle : un NIR passé comme compte de secrets', () async {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(
          sink: sink, horloge: () => DateTime.utc(2026, 11, 3, 21, 30));
      Object? e;
      try {
        await j.enregistrerRefusSecrets(
            moteur: 'ecluse_redact 0.2.0 [nir,rpps]', nombre: 292079905607894);
      } catch (err) {
        e = err;
      }
      expect(e, isA<ArgumentError>());
      _erreurSansValeur(e!);
      expect(sink.entries, isEmpty);
    });

    test('API officielle : un NIR passé comme compte de masquage', () async {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(
          sink: sink, horloge: () => DateTime.utc(2026, 11, 3, 21, 30));
      Object? e;
      try {
        await j.enregistrerMasquage(
            moteur: 'ecluse_redact 0.2.0 [nir]',
            comptes: {'nir': 185057511234529});
      } catch (err) {
        e = err;
      }
      expect(e, isA<ArgumentError>());
      _erreurSansValeur(e!);
      expect(sink.entries, isEmpty);
    });

    test('relecture : fromJson refuse un compte au-dessus de la borne', () {
      final bon = AuditChain.next(
          at: DateTime.utc(2026, 11, 2),
          engine: 'ecluse_redact 0.2.0 [nir]',
          op: AuditOp.redact,
          counts: {'nir': 1});
      final json = bon.toJson();
      final forge = {
        ...json,
        'counts': {'nir': 185057511234529},
      };
      final e = _attrape(() => AuditEntry.fromJson(forge));
      expect(e, isA<FormatException>());
      _erreurSansValeur(e!);
      // À la borne : relu.
      final limite = {
        ...json,
        'counts': {'nir': AuditChain.compteMaximal},
      };
      expect(
          AuditEntry.fromJson(limite).counts['nir'], AuditChain.compteMaximal);
    });

    test('relecture : compte négatif refusé sans la valeur', () {
      final bon = AuditChain.next(
          at: DateTime.utc(2026, 11, 2),
          engine: 'ecluse_redact 0.2.0 [nir]',
          op: AuditOp.redact,
          counts: {'nir': 1});
      final e = _attrape(() => AuditEntry.fromJson({
            ...bon.toJson(),
            'counts': {'nir': -292079905607894},
          }));
      expect(e, isA<FormatException>());
      _erreurSansValeur(e!);
    });
  });

  group('messages d\'erreur : jamais de valeur', () {
    test('AuditChain.next : engine, type inconnu, compte, reason', () {
      final at = DateTime.utc(2026, 11, 2);
      final erreurs = <Object?>[
        _attrape(() => AuditChain.next(
            at: at, engine: 'Corentin QUERCY $_nir2 é', op: AuditOp.redact)),
        _attrape(() => AuditChain.next(
            at: at,
            engine: 'ecluse_redact 0.2.0 [nir]',
            op: AuditOp.redact,
            counts: {'Odile Vautrin': 1})),
        _attrape(() => AuditChain.next(
            at: at,
            engine: 'ecluse_redact 0.2.0 [nir]',
            op: AuditOp.redact,
            counts: {'nir': -292079905607894})),
        _attrape(() => AuditChain.next(
            at: at,
            engine: 'ecluse_redact 0.2.0 [nir]',
            op: AuditOp.secretsRefused,
            counts: {'nir': 185057511234529})),
      ];
      for (final (i, e) in erreurs.indexed) {
        expect(e, isA<ArgumentError>(), reason: 'cas $i');
        _erreurSansValeur(e!, cas: 'cas $i');
      }
    });

    test('AuditEntry.fromJson : champ inconnu, clé de compte', () {
      final bon = AuditChain.next(
          at: DateTime.utc(2026, 11, 2),
          engine: 'ecluse_redact 0.2.0 [nir]',
          op: AuditOp.redact,
          counts: {'nir': 1});
      final e1 = _attrape(
          () => AuditEntry.fromJson({...bon.toJson(), 'Odile Vautrin': 1}));
      final e2 = _attrape(() => AuditEntry.fromJson({
            ...bon.toJson(),
            'counts': {'Odile Vautrin': 'x'},
          }));
      expect(e1, isA<FormatException>());
      expect(e2, isA<FormatException>());
      _erreurSansValeur(e1!);
      _erreurSansValeur(e2!);
    });
  });

  group('API officielle : chaîne valide, sorties propres', () {
    // P2-651 : le moteur libre est refusé à l'écriture (il n'atteint plus le
    // journal) ; seules les entrées valides s'écrivent, la chaîne reste intacte.
    test('moteur libre écrit par l\'application : refusé', () async {
      final sink = InMemoryAuditSink();
      final j = JournalAudit(
          sink: sink, horloge: () => DateTime.utc(2026, 11, 3, 21, 30));
      for (final moteur in [
        'Corentin QUERCY 185057511234529',
        'Odile Vautrin',
        'ecluse_redact 0.2.0 [nir,liste-Vautrin.Odile]',
      ]) {
        await expectLater(
            j.enregistrerRefusIngestion(
                moteur: moteur, motif: AuditReason.other),
            throwsArgumentError);
      }
      expect(sink.entries, isEmpty);
      for (var i = 0; i < 3; i++) {
        await j.enregistrerMasquage(
            moteur: 'ecluse_redact 0.2.0 [nir]', comptes: {'nir': 1});
      }
      expect(AuditVerifier.verify(sink.entries), isA<AuditIntact>());
      _aucuneValeur(_sorties(sink.entries));
    });
  });

  test('journal normal : sorties inchangées (version et détecteurs connus)',
      () {
    final es = [
      for (var i = 0; i < 6; i++)
        AuditChain.next(
            at: DateTime.utc(2026, 11, 2, 8, i),
            engine: 'ecluse_redact 0.2.0 [nir,rpps,iban,nom_minuscules]',
            op: AuditOp.redact,
            counts: {'nir': 7, 'nom': 12}),
    ];
    final s = _sorties(es);
    expect(s['toTexte'],
        contains('1. ecluse_redact 0.2.0 [nir,rpps,iban,nom_minuscules] '));
    expect(s['html'], contains('ecluse_redact 0.2.0, 4 détecteurs'));
  });
}
