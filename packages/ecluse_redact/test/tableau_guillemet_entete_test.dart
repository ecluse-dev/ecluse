import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-984 : un guillemet seul dans l'en-tête (« Taille (") », « Nom " »)
/// faisait ignorer tout le tableau, noms en clair, sans refus. Données
/// synthétiques. Les cellules voisines sont des lettres : un chiffre en fin de
/// ligne suivi d'un chiffre en tête de la suivante est un autre défaut.
const _noms = ['Quorvel', 'Malvaux', 'Destrac', 'Guimard'];

const _entetes = {
  'pouce entre parenthèses': ['Nom', 'Taille (")'],
  'guillemet après « Nom »': ['Nom "', 'Poste'],
  'guillemet avant la colonne « Nom »': ['Taille (")', 'Nom'],
  'cellule faite d\'un guillemet': ['Nom', '"', 'Poste'],
  'deux guillemets isolés': ['A (")', 'Nom', 'B (")'],
  'pouce en fin d\'en-tête': ['Nom', 'Poste', 'Ecran 24"'],
};

void main() {
  for (final sep in [';', '\t', '|', ',']) {
    final nom = sep == '\t' ? 'tabulation' : sep;
    group('séparateur $nom', () {
      for (final e in _entetes.entries) {
        test(e.key, () async {
          String ligne(String n) => [
                for (final c in e.value) c.contains('Nom') ? n : 'ras',
              ].join(sep);
          final texte = [e.value.join(sep), ..._noms.map(ligne)].join('\n');
          final r = await Ecluse.redact(texte);
          for (final n in _noms) {
            expect(r.maskedText, isNot(contains(n)), reason: r.maskedText);
          }
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    });
  }

  test('en-tête à guillemet et ligne de largeur différente : refus', () {
    expect(() => Ecluse.redact('Nom;Taille (")\nQuorvel;ras\nMalvaux;ras;vu'),
        throwsA(isA<TableauAmbiguException>()));
  });

  test('prose à guillemet sans colonne de nom : inchangée', () async {
    const texte = 'Écran 24" livré ; câble à prévoir\nRAS';
    expect((await Ecluse.redact(texte)).maskedText, texte);
  });
}
