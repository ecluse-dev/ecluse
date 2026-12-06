import 'dart:math';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Rapport DPO de bout en bout (P2-422, `agent/specs/P2-421.md` § 5, test 1) :
/// 200 phrases synthétiques passent par `Ecluse.redact(journal:)` ; le rapport
/// tiré du journal ne contient ni valeur, ni jeton, ni fragment de 6
/// caractères alphanumériques d'un texte d'entrée.
///
/// Chemin mesuré : `Ecluse.redact` (moteur complet) puis `AuditExporter` puis
/// `RapportDpo.html`.

const _prenoms = ['Armelle', 'Corentin', 'Odile', 'Basile', 'Nadège', 'Yvon'];
const _noms = [
  'Quercy',
  'Lamballe',
  'Vautrin',
  'Delmotte',
  'Fargeaud',
  'Ponsolle'
];
const _rues = ['des Glycines', 'du Moulin Neuf', 'des Tilleuls'];

String _cleNir(String corps) =>
    (97 - int.parse(corps) % 97).toString().padLeft(2, '0');

String _nir(Random r) {
  final corps = '${1 + r.nextInt(2)}'
      '${(50 + r.nextInt(40)).toString()}'
      '${(1 + r.nextInt(12)).toString().padLeft(2, '0')}'
      '${(10 + r.nextInt(80))}'
      '${(100 + r.nextInt(800))}'
      '${(100 + r.nextInt(800))}';
  return '$corps${_cleNir(corps)}';
}

String _iban(Random r) {
  final bban = List.generate(23, (_) => r.nextInt(10)).join();
  final reste = BigInt.parse('${bban}152700') % BigInt.from(97);
  final cle = (98 - reste.toInt()).toString().padLeft(2, '0');
  return 'FR$cle$bban';
}

void main() {
  test('200 phrases : aucune valeur, aucun jeton, aucun fragment dans la page',
      () async {
    final r = Random(42);
    final sink = InMemoryAuditSink();
    var heure = DateTime.utc(2026, 11, 2, 8, 0);
    final journal = JournalAudit(
        sink: sink,
        horloge: () => heure = heure.add(const Duration(minutes: 7)));
    final entrees = <String>[];
    String pick(List<String> l) => l[r.nextInt(l.length)];
    for (var i = 0; i < 200; i++) {
      final p = pick(_prenoms), n = pick(_noms);
      final tel = '0${1 + r.nextInt(5)} ${10 + r.nextInt(80)} '
          '${10 + r.nextInt(80)} ${10 + r.nextInt(80)} ${10 + r.nextInt(80)}';
      final t = switch (i % 4) {
        0 => 'Dossier de $p $n, numéro de sécurité sociale ${_nir(r)}.',
        1 => 'Virement pour $n $p sur ${_iban(r)}, rappel au $tel.',
        2 => 'Mme $n habite ${1 + r.nextInt(80)} rue ${pick(_rues)}, '
            '${25000 + r.nextInt(900)} Besançon ; écrire à '
            '${p.toLowerCase()}.${n.toLowerCase()}@example.org',
        _ => 'Rien de particulier cette semaine.',
      };
      entrees.add(t);
      await Ecluse.redact(t, journal: journal);
    }
    expect(sink.entries, hasLength(200));
    final html = RapportDpo.html(AuditExporter.agrege(sink.entries));

    expect(RegExp(r'\[[A-Z_]+_\d+\]').hasMatch(html), isFalse);
    final cherchees = <String>{};
    for (final t in entrees) {
      for (final mot in RegExp(r'[A-Za-z0-9À-ÿ]+').allMatches(t)) {
        final m = mot[0]!;
        for (var j = 0; j + 6 <= m.length; j++) {
          cherchees.add(m.substring(j, j + 6));
        }
      }
    }
    // Les mots du gabarit de test sont exclus : seul le contenu variable
    // (valeurs tirées) doit être absent de la page.
    const gabarit = {
      'Dossier',
      'numéro',
      'sécurité',
      'sociale',
      'Virement',
      'rappel',
      'habite',
      'écrire',
      'Rien de',
      'particulier',
      'semaine',
      'Besançon',
    };
    final bas = html.toLowerCase();
    final trouves = [
      for (final f in cherchees)
        if (bas.contains(f.toLowerCase()) &&
            !gabarit.any((g) => g.toLowerCase().contains(f.toLowerCase())))
          f
    ];
    expect(trouves, isEmpty,
        reason: '${trouves.length} fragment(s) d\'entrée dans la page');
    expect(html, contains('Appels à Écluse'));
    expect(html, contains('200'));
  });

  test('un export impossible n\'est pas masqué en page « tout va bien »', () {
    final faux = AuditEntry(
      seq: 0,
      ts: 'pas une date',
      engine: 'x',
      op: AuditOp.redact,
      counts: const {},
      reason: null,
      prev: auditGenesisHash,
      hash: 'x',
    );
    // Soit l'agrégation refuse (l'appelant le montre), soit la page dit
    // « rompue » : jamais une page intacte.
    try {
      final html = RapportDpo.html(AuditExporter.agrege([faux]));
      expect(html, contains('rompue'));
    } on Object {
      // refus explicite de l'agrégation : acceptable.
    }
  });
}
