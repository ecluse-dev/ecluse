import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-469 : balayage, forme par forme, de ce que le contrôle de
/// `appliquerGeneralisationsDates` décide d'une écriture déformée du jeton
/// `[DATE_NAISSANCE_1]`, comparé à ce que `Ecluse.restore` en fait.
///
/// Pourquoi : le contrôle des occurrences passe par `Ecluse.restore` elle-même
/// (P2-461) pour ne jamais diverger d'elle. Ce test le vérifie sur un jeu de
/// formes engendré sans hasard (produit de cinq axes : ouvrante, libellé,
/// séparateur du numéro, numéro, fermante), au lieu de quelques exemples
/// choisis à la main.
///
/// Invariant (le défaut visé : une date de naissance restaurée en clair alors
/// que l'application croit le jeton généralisé) : une forme que la
/// restauration remplace par la date **doit** faire refuser la proposition et
/// l'application ; une forme qu'elle laisse en place **ne doit pas** les
/// bloquer, et la restauration du texte généralisé ne rend jamais la date.
/// Tout est synthétique ; aucune valeur n'est écrite dans un message.
const ReferenceDate _ref = (2026, 12, 8);
const _jeton = '[DATE_NAISSANCE_1]';
const _date = '12/03/1958';

const _ouvrantes = ['[', r'\[', '[ ', '[\n', '(', '【'];
const _libelles = [
  'DATE_NAISSANCE',
  'date_naissance',
  'Date_Naissance',
  'DATE NAISSANCE',
  r'DATE\_NAISSANCE',
  'DATE__NAISSANCE',
  'DATE _ NAISSANCE',
  'DATE-NAISSANCE',
  'DATENAISSANCE',
];
const _separateurs = ['_', ' ', r'\_', '__', ' _ ', '', '-', ' '];
const _numeros = ['1', '01', '10', '1.2', '١'];
const _fermantes = [']', ' ]', r'\]', '\n]', ' ]', ')'];

/// Les formes, dans un ordre fixe. Chaque forme est distincte.
List<String> _formes() => {
      for (final o in _ouvrantes)
        for (final l in _libelles)
          for (final s in _separateurs)
            for (final n in _numeros)
              for (final f in _fermantes) '$o${l}_PLACEHOLDER$s$n$f',
    }.map((f) => f.replaceFirst('_PLACEHOLDER', '')).toSet().toList();

final _table = TableDeCorrespondance.depuis({_jeton: _date});

/// Ce que la restauration fait de la forme : `true` si elle la remplace par la
/// date. Le texte porte la forme entre deux mots, sans autre jeton.
bool _restaureeParRestore(String forme) =>
    Ecluse.restore('vu $forme fin', _table).contains(_date);

RedactResult _avec(String texte) => RedactResult(
      maskedText: texte,
      mapping: _table,
      entities: const [],
    );

void main() {
  final formes = _formes();

  test('le jeu est assez large et couvre les deux familles', () {
    expect(formes.length, greaterThan(1000));
    final reconnues = formes.where(_restaureeParRestore).length;
    // Sans les deux familles, le test ne comparerait rien.
    expect(reconnues, greaterThan(20));
    expect(formes.length - reconnues, greaterThan(20));
    expect(_restaureeParRestore(_jeton), isTrue);
  });

  test('chaque forme : le contrôle suit la restauration', () {
    final base = _avec('née le $_jeton.');
    final proposition = proposerGeneralisationsDates(base, reference: _ref);
    expect(proposition.suggestions, hasLength(1));
    final choix = [ChoixDate(proposition.suggestions.single, PalierDate.annee)];

    // Défauts regroupés par numéro de forme : jamais le texte ni la valeur.
    final ecartsProposer = <int>[];
    final ecartsAppliquer = <int>[];
    final fuites = <int>[];
    final messagesAvecValeur = <int>[];

    for (var i = 0; i < formes.length; i++) {
      final forme = formes[i];
      final reconnue = _restaureeParRestore(forme);
      final texte = 'née le $_jeton et $forme.';
      final modifie = _avec(texte);

      // Proposer : une forme reconnue rend le jeton refusé (motif), une forme
      // ignorée laisse la proposition normale (une seule position exacte).
      final p = proposerGeneralisationsDates(modifie, reference: _ref);
      final refuse = p.refusees.any((r) => r.jeton == _jeton);
      final propose = p.suggestions.any((s) => s.jeton == _jeton);
      // Une forme qui contient le jeton exact (`\\[DATE_NAISSANCE_1]`) ajoute
      // une occurrence exacte : elle est proposée, jamais refusée.
      final contientExact = forme.contains(_jeton);
      final attenduRefus = reconnue && !contientExact;
      if (refuse != attenduRefus || propose == attenduRefus) {
        ecartsProposer.add(i);
      }

      // Appliquer la proposition faite sur le texte sain au texte modifié.
      try {
        final rendu =
            appliquerGeneralisationsDates(modifie, choix, reference: _ref);
        if (reconnue) {
          ecartsAppliquer.add(i);
        }
        // Dans tous les cas où l'application a abouti, la restauration du
        // texte rendu ne doit jamais rendre la date.
        if (Ecluse.restore(rendu.maskedText, _table).contains(_date)) {
          fuites.add(i);
        }
      } on GeneralisationException catch (e) {
        if (!reconnue) ecartsAppliquer.add(i);
        if (e.toString().contains(_date) ||
            e.message.contains(_date) ||
            e.message.contains(forme)) {
          messagesAvecValeur.add(i);
        }
      }
    }

    expect(ecartsProposer, isEmpty,
        reason: 'formes dont la proposition diverge de la restauration '
            '(numéros de forme)');
    expect(ecartsAppliquer, isEmpty,
        reason: "formes dont l'application diverge de la restauration "
            '(numéros de forme)');
    expect(fuites, isEmpty,
        reason: 'formes après lesquelles la restauration rend la date '
            '(numéros de forme)');
    expect(messagesAvecValeur, isEmpty,
        reason: 'messages qui citent la date ou la forme (numéros de forme)');
  });

  test('la forme exacte ajoutée après coup est refusée', () {
    final base = _avec('née le $_jeton.');
    final s =
        proposerGeneralisationsDates(base, reference: _ref).suggestions.single;
    expect(
      () => appliquerGeneralisationsDates(
          _avec('née le $_jeton et $_jeton.'), [ChoixDate(s, PalierDate.annee)],
          reference: _ref),
      throwsA(isA<GeneralisationException>()),
    );
  });
}
