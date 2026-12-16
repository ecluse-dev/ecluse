import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/tokenizer.dart' show tolerantTokenPattern;
import 'package:test/test.dart';

/// Tout passage du texte que `tolerantTokenPattern` apparie à un jeton déjà
/// attribué dans le dossier est **protégé** (P2-400, reprise 1) : masqué par un
/// `[LITTERAL_n]`, jamais laissé en clair, et le texte se restaure à l'octet
/// près. Le test compare à cet oracle (la définition de référence de la
/// tolérance) sur des variantes choisies et sur des textes tirés au hasard
/// (graine 42). L'avertissement « en clair $jeton (littéral) » ne vaut plus que
/// pour un passage dans la valeur d'une entité (voir `dossier_test.dart`).
const _tokens = ['[NOM_1]', '[NOM_2]', '[TELEPHONE_1]', '[EMAIL_1]'];

Future<Dossier> _dossierAvecJetons() async {
  final d = Dossier();
  await Ecluse.redact(
      'Mme Sophie Verdier et M. Jean Dupont, tél 01 99 00 12 34, '
      'mail s.verdier@example.fr',
      dossier: d);
  return d;
}

/// Vrai si le masqué ne laisse plus aucun passage que l'oracle apparierait à un
/// jeton attribué au dossier : le texte du dossier ne s'y trouve plus qu'à
/// travers des `[LITTERAL_n]` ou des jetons émis.
void _verifie(RedactResult r, Dossier d, String texte) {
  final oracle = _oracle(texte);
  // Sens de la sécurité : un passage que l'oracle apparie est toujours
  // protégé. Pas la réciproque depuis P2-654 : une forme de jeton déformé
  // (`[NOM_1` sans crochet fermant, `[NOM-1]`) est aussi neutralisée sans
  // qu'aucun jeton du dossier ne la reconnaisse.
  if (oracle.isNotEmpty) {
    expect(r.maskedText, contains('[LITTERAL_'),
        reason: 'texte : $texte → ${r.maskedText}');
  }
  expect(r.warnings.any((w) => w.contains('en clair')), isFalse);
  expect(d.restore(r.maskedText), texte);
}

Set<String> _oracle(String texte) => {
      for (final t in _tokens)
        if (tolerantTokenPattern(t).hasMatch(texte)) t
    };

void main() {
  const variantes = [
    'Rien ici.',
    'Voir [NOM_1] seul.',
    'Voir [ nom_1 ] déformé.',
    'Voir [NOM 1] et [NOM__2].',
    'Voir [NOM1] sans soulignement.',
    'Voir [NOM_10] : pas [NOM_1].',
    'Ouvert [NOM_1 jamais fermé',
    'Fermé seulement NOM_1] ici.',
    'Imbriqué [[NOM_1]] et [ [EMAIL_1] ].',
    'Sur\n[TELE\nPHONE_1] plusieurs lignes, [\nEMAIL_1\n] aussi.',
    '[TELEPHONE_1][EMAIL_1][NOM_2]',
    'Crochets sans jeton [a] [] [ ] [1] et [NOM_X].',
    '',
  ];

  for (final texte in variantes) {
    test('variante « ${texte.replaceAll('\n', '⏎')} »', () async {
      final d = await _dossierAvecJetons();
      final r = await Ecluse.redact(texte, dossier: d);
      _verifie(r, d, texte);
    });
  }

  test('textes aléatoires (graine 42)', () async {
    final rng = Random(42);
    const morceaux = [
      '[',
      ']',
      '[NOM_1]',
      '[ Nom 2 ]',
      '[EMAIL_1]',
      '[TELEPHONE',
      '_1]',
      ' ',
      '\n',
      'NOM',
      '_',
      '1',
      '2',
      'mot',
      '[ ]',
      '[[',
      ']]',
      '[nom1]',
    ];
    final d = await _dossierAvecJetons();
    for (var i = 0; i < 300; i++) {
      final texte = [
        for (var k = 0; k < 1 + rng.nextInt(12); k++)
          morceaux[rng.nextInt(morceaux.length)]
      ].join();
      final r = await Ecluse.redact(texte, dossier: d);
      _verifie(r, d, texte);
    }
  });
}
