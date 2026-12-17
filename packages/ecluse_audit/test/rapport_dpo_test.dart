import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// Rapport DPO (P2-422, `agent/specs/P2-421.md` § 5, tests 2 à 11). Journaux
/// entièrement synthétiques : des comptes, des types, des versions.
final _t0 = DateTime.utc(2026, 11, 2, 8, 14);

List<AuditEntry> _journal({
  int redacts = 6,
  Map<String, int> counts = const {'nir': 2, 'iban': 1, 'nom': 3},
  int refus = 5,
  int secrets = 0,
  List<String> moteurs = const ['ecluse_core 0.1.0 [nir,iban]'],
}) {
  final es = <AuditEntry>[];
  void ajoute(AuditOp op, Map<String, int> c,
      {AuditReason? reason, String? engine}) {
    es.add(AuditChain.next(
      previous: es.isEmpty ? null : es.last,
      at: _t0.add(Duration(hours: es.length)),
      engine: engine ?? moteurs[es.length % moteurs.length],
      op: op,
      counts: c,
      reason: reason,
    ));
  }

  for (var i = 0; i < redacts; i++) {
    ajoute(AuditOp.redact, counts);
  }
  for (var i = 0; i < secrets; i++) {
    ajoute(AuditOp.secretsRefused, const {'secret': 1});
  }
  for (var i = 0; i < refus; i++) {
    ajoute(AuditOp.ingestRefused, const {}, reason: AuditReason.pdfImage);
  }
  return es;
}

const _tous = [
  'nir', 'rpps', 'iban', 'finess', 'secret', 'adeli', 'nom', 'dateNaissance',
  'adresse', 'telephone', 'email', 'etablissement', //
];

final _exports = <String, AuditExport>{
  'vide': AuditExporter.agrege(const []),
  'un seul type':
      AuditExporter.agrege(_journal(counts: {'nir': 9}, refus: 0, redacts: 8)),
  'tout masqué':
      AuditExporter.agrege(_journal(redacts: 2, counts: {'nir': 1}, refus: 1)),
  'chaîne rompue': AuditExporter.agrege([
    ..._journal(redacts: 6, refus: 0).take(3),
    ..._journal(redacts: 6, refus: 0).skip(4),
  ]),
  '12 types': AuditExporter.agrege(
      _journal(counts: {for (final t in _tous) t: 7}, redacts: 7, refus: 6)),
  'trois moteurs': AuditExporter.agrege(_journal(redacts: 9, moteurs: [
    'ecluse_core 0.1.0 [nir]',
    'ecluse_core 0.2.0 [nir,nom]',
    'ecluse_core 0.3.0 [nir,nom,adresse]',
  ])),
};

String _visible(String html) => html
    .replaceAll(RegExp(r'<style>.*?</style>', dotAll: true), '')
    .replaceAll(RegExp(r'<[^>]*>'), ' ');

void main() {
  group('aucun appel externe, liste blanche', () {
    const balises = {
      'html', 'head', 'meta', 'title', 'style', 'body', 'header', 'main', //
      'section', 'h1', 'h2', 'p', 'ul', 'li', 'table', 'thead', 'tbody', 'tr',
      'th', 'td', 'strong', 'em', 'footer',
    };
    const attributs = {
      'lang',
      'charset',
      'name',
      'content',
      'scope',
      'class',
      'http-equiv'
    };
    for (final e in _exports.entries) {
      test(e.key, () {
        final html = RapportDpo.html(e.value);
        final bas = html.toLowerCase();
        for (final interdit in [
          'http:', 'https:', '//', 'src=', 'href=', '<script', '<link',
          '<img', '<iframe', '<form', '@import', 'url(', //
        ]) {
          expect(bas.contains(interdit), isFalse, reason: interdit);
        }
        expect(RegExp(r'\son[a-z]+=').hasMatch(bas), isFalse);
        expect(bas.contains('style="'), isFalse);
        for (final m in RegExp(r'<([a-zA-Z0-9]+)((?:\s+[^>]*)?)>').allMatches(
            html.replaceAll(RegExp(r'<style>.*?</style>', dotAll: true),
                '<style></style>'))) {
          expect(balises, contains(m[1]), reason: 'balise ${m[1]}');
          for (final a in RegExp(r'([a-zA-Z-]+)=').allMatches(m[2]!)) {
            expect(attributs, contains(a[1]), reason: 'attribut ${a[1]}');
          }
        }
        expect(
            html,
            contains('<meta http-equiv="Content-Security-Policy" '
                'content="default-src \'none\'; style-src \'unsafe-inline\'">'));
        expect(html, startsWith('<!doctype html>'));
        expect(html, contains('<html lang="fr">'));
        expect(html, contains('<meta charset="utf-8">'));
      });
    }
  });

  test('type et moteur hostiles : jamais affichés, ni échappés ni bruts', () {
    // Entrée fabriquée à la main : `AuditChain` refuse déjà ces formes, mais un
    // journal importé n'est pas validé (`LIMITES.md` § 8). Depuis la décision
    // 71 le rapport n'affiche que des types connus et un moteur de forme
    // stricte : le contenu hostile n'apparaît d'aucune façon.
    final export = AuditExporter.agrege([
      AuditEntry(
        seq: 0,
        ts: '2026-11-02T08:14:00Z',
        engine: 'a&b\'c',
        op: AuditOp.redact,
        counts: const {'<script>alert(1)</script>': 2},
        reason: null,
        prev: auditGenesisHash,
        hash: 'x',
      ),
    ]);
    final html = RapportDpo.html(export);
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('alert(')));
    expect(html, isNot(contains('a&amp;b')));
    expect(html, isNot(contains('a&b')));
    expect(html, contains('type non reconnu (1)'));
    expect(html, contains('moteur non standard'));
  });

  test('pas de nombre dérivé : tous les entiers viennent de l\'export', () {
    for (final e in _exports.entries) {
      final x = e.value;
      var t = RapportDpo.html(x);
      t = t
          .replaceAll(RegExp(r'<style>.*?</style>', dotAll: true), '')
          .replaceAll(RegExp(r'<h2>.*?</h2>'), '')
          .replaceAll(RegExp(r'<title>.*?</title>'), '');
      t = t
          .replaceAll(RegExp(r'<[^>]*>'), ' ')
          .replaceAll(RegExp(r'&#?\w+;'), ' ');
      for (final d in [x.premiere, x.derniere]) {
        if (d != null) t = t.replaceAll(d, ' ');
      }
      for (final m in x.moteurs) {
        t = t.replaceAll(m.depuis, ' ');
      }
      // Moteur affiché : version et nombre de détecteurs lus dans `engine`
      // (jamais un compte d'entrées : aucun recoupement possible, décision 71).
      t = t.replaceAll(
          RegExp(r'ecluse_\w+ \d+\.\d+\.\d+, \d+ détecteurs?'), ' ');
      final permis = <String>{
        '${x.seuil}',
        '$versionTextesDpo',
        '${x.changementsDeMoteur}',
        for (final v in [
          ...x.parOperation.values,
          ...x.entites.values,
          ...x.refus.values,
        ])
          '$v',
        for (final m in x.moteurs) '${m.rang}',
        if (x.moteurs.length > RapportDpo.moteursAffiches)
          '${x.moteurs.length - RapportDpo.moteursAffiches}',
        if (x.operations is int) '${x.operations}',
        if (x.verification case AuditBroken(:final index)) '$index',
        '0',
      };
      for (final m in RegExp(r'\d+').allMatches(t)) {
        expect(permis, contains(m[0]), reason: '${e.key} : ${m[0]}');
      }
      expect(t.contains('%'), isFalse);
    }
  });

  test('compte masqué : « moins de N » repris, jamais recalculé', () {
    final x = AuditExporter.agrege(
        _journal(counts: {'nir': 1, 'iban': 7}, redacts: 1, refus: 0));
    final html = RapportDpo.html(x);
    final cases =
        RegExp(r'<td>([^<]*)</td>').allMatches(html).map((m) => m[1]).toList();
    expect(cases, contains('moins de 5'));
    expect(cases, contains('7'));
    // 1 + 7 = 8 : le total des types ne doit jamais apparaître.
    expect(cases, isNot(contains('8')));
  });

  test('recoupement : « non communiqué » repris tel quel', () {
    final x = AuditExporter.agrege(_journal(redacts: 9, refus: 4));
    expect(x.operations, nonCommunique);
    final html = RapportDpo.html(x);
    expect(html, contains(nonCommunique));
  });

  group('cases jamais omises', () {
    for (final e in _exports.entries) {
      test(e.key, () {
        final html = RapportDpo.html(e.value);
        for (var i = 1; i <= 8; i++) {
          expect(html, contains('<h2>$i. '), reason: 'section $i');
        }
        expect(html, contains('Avertissements du moteur : non journalisés'));
        expect(html, contains('Appels à Écluse'));
        expect(html, contains('« secrets_refused »'));
        expect(html, contains('« ingest_refused »'));
        for (final s in [
          'Chaîne du journal', 'Changements de moteur', 'Période au jour',
          'Envois refusés pour secret :', //
        ]) {
          expect(html, contains(s));
        }
      });
    }
    test('journal vide : « aucune donnée sur la période »', () {
      final html = RapportDpo.html(_exports['vide']!);
      expect(
          RegExp(mentionAucuneDonnee).allMatches(html).length, greaterThan(3));
      expect(html, contains('<td>0</td>'));
    });
    test('journal sans secrets : « aucun »', () {
      expect(RapportDpo.html(_exports['tout masqué']!),
          contains('Envois refusés pour secret : aucun'));
    });
  });

  test('mentions et limites : toutes présentes, dans l\'ordre', () {
    final x = _exports['12 types']!;
    final html = RapportDpo.html(x);
    String e(String s) => s
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
    for (final liste in [mentionsAudit, limitesAipd]) {
      var depuis = 0;
      for (final m in liste) {
        final i = html.indexOf(e(m), depuis);
        expect(i, greaterThanOrEqualTo(0), reason: m);
        depuis = i;
      }
    }
    expect(html, contains('réduit le risque'));
  });

  test('vocabulaire interdit hors phrases de limites', () {
    final x = _exports['12 types']!;
    var t = _visible(RapportDpo.html(x)).replaceAll('&#39;', "'");
    // Exceptions explicites : phrases de limites ou de mentions qui nient.
    for (final p in [...mentionsAudit, ...limitesAipd]) {
      t = t.replaceAll(p, ' ');
    }
    for (final mot in [
      'anonymis',
      'conforme',
      'garanti',
      'sécurisé',
      'certifié',
      'zéro fuite'
    ]) {
      expect(t.toLowerCase().contains(mot), isFalse, reason: mot);
    }
    expect(RegExp(r'\[[A-Z_]+_\d').hasMatch(t), isFalse, reason: 'aucun jeton');
  });

  test('déterminisme et test d\'or', () {
    final a = RapportDpo.html(_exports['12 types']!);
    final b = RapportDpo.html(AuditExporter.agrege(
        _journal(counts: {for (final t in _tous) t: 7}, redacts: 7, refus: 6)));
    expect(a, b);
    final or = File('test/golden/rapport_dpo.html').readAsStringSync();
    expect(a, or);
    expect(or, contains('Textes types : version $versionTextesDpo.'));
  });

  test('chaîne rompue : avertissement en tête, sections 4 et 6', () {
    final html = RapportDpo.html(_exports['chaîne rompue']!);
    final tete = html.indexOf('rompue à l\'entrée');
    expect(tete, greaterThan(0));
    expect(tete, lessThan(html.indexOf('<main>')));
    expect('rompue à l\'entrée'.allMatches(html).length, 3);
  });

  test('taille : moins de 40 ko pour 12 types et 6 refus', () {
    expect(RapportDpo.html(_exports['12 types']!).length, lessThan(40 * 1024));
  });

  test('au plus 20 moteurs, puis « et N autres »', () {
    final x = AuditExporter.agrege(_journal(redacts: 25, refus: 0, moteurs: [
      for (var i = 0; i < 25; i++) 'ecluse_core 0.1.$i [nir]',
    ]));
    final html = RapportDpo.html(x);
    expect(html, contains('<li>et 5 autres</li>'));
    expect(html, isNot(contains('0.1.24')));
  });

  test('module sans console, avec un seul refus à motif fixe', () {
    final src = File('lib/src/rapport_dpo.dart').readAsStringSync();
    expect(src.contains('print('), isFalse);
    expect(src.contains('stdout'), isFalse);
    // Seuls refus admis : des FormatException au motif fixe (décision 71) :
    // l'horodatage illisible de `html`, puis, depuis P2-641, ceux de
    // `htmlLisible` (horodatage illisible, nombre de jetons négatif).
    final throws = RegExp(r'throw [^;]*;', dotAll: true)
        .allMatches(src)
        .map((m) => m[0]!.replaceAll(RegExp(r'\s+'), ' '))
        .toList();
    expect(throws, hasLength(3));
    for (final t in throws) {
      expect(t, startsWith("throw const FormatException( '"));
      expect(t, isNot(contains(r'$')));
    }
    expect(src.contains('dart:io'), isFalse);
  });

  test('imprimable : @page, @media print, pas de couleur porteuse de sens', () {
    final html = RapportDpo.html(_exports['vide']!);
    expect(html, contains('@page { size: A4; margin: 15mm }'));
    expect(html, contains('@media print'));
    expect(
        RegExp(r'color:\s*#(?!000|fff)', caseSensitive: false).hasMatch(html),
        isFalse);
    expect(html, contains('⚠ Ce rapport'));
  });
}
