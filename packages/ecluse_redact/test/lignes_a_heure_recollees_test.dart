import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1223 : la vue de détection recolle une fin de ligne placée entre un
/// chiffre (ou « . », « - », « / ») et un chiffre. Devant une heure ou un numéro
/// de ligne, la ligne suivante n'est plus lue en tête de ligne et le nom partait
/// en clair. Noms fabriqués.
void main() {
  const syllabes = ['quor', 'vau', 'zel', 'mar', 'tig', 'ouan', 'bre', 'dak'];
  String nom(int i) {
    final s =
        syllabes[i % 8] + syllabes[(i ~/ 8) % 8] + syllabes[(i ~/ 64) % 8];
    return s[0].toUpperCase() + s.substring(1);
  }

  final noms = [for (var i = 0; i < 40; i++) nom(i * 11 + 3)];
  const avants = ['Matin.', 'Secteur 2', 'Relève -'];

  Future<void> aucunEnClair(String Function(String) texte) async {
    final clairs = <String>[];
    for (final n in noms) {
      final t = texte(n);
      final masque = (await Ecluse.redact(t)).maskedText.toLowerCase();
      if (masque.contains(n.toLowerCase())) clairs.add(t);
    }
    expect(clairs.length, 0);
  }

  // Formes de `agent/specs/P2-1209.md` : la ligne qui porte le nom s'ouvre par
  // une heure ou un numéro.
  const lignes = {
    'T1 heure, nom et initiale': '08h00 {n} J. : pansement fait.',
    'T13 numéro à trois chiffres': '212 : {n} douche faite.',
    'T14 liste numérotée, Nom :': '1. Nom : {n}',
    'T16 puce horaire': '8h {n} J. - repas pris.',
  };
  for (final e in lignes.entries) {
    for (final avant in avants) {
      test('${e.key}, après « $avant »', () async {
        await aucunEnClair((n) => '$avant\n${e.value.replaceAll('{n}', n)}');
        await aucunEnClair((n) => '$avant\r\n${e.value.replaceAll('{n}', n)}');
      });
    }
  }

  // Le nom finit sa ligne, la suivante s'ouvre par une heure.
  const queues = {
    'Q1 Nom :': 'Nom : {n}.',
    'Q9 salutation, initiale finale': 'Cordialement,\n{n} J.',
  };
  for (final e in queues.entries) {
    test('${e.key}, suivi d’une heure', () async {
      await aucunEnClair(
          (n) => '${e.value.replaceAll('{n}', n)}\n08h00 glycémie faite.');
    });
  }

  test('Q1 Nom :, suivi d’une heure écrite « 08 h 00 »', () async {
    await aucunEnClair((n) => 'Nom : $n.\n08 h 00 glycémie faite.');
  });

  // Un identifiant coupé dont le dernier groupe ressemble à un numéro de ligne
  // (fin de phrase, parenthèse) ou à une heure reste masqué en entier.
  const coupes = {
    'NIR, clé en fin de phrase': ('NIR 1 85 05 78 006 084', '91. Vu ce jour.'),
    'NIR, clé devant parenthèse': ('(NIR 1 85 05 78 006 084', '91) à jour.'),
    'téléphone, dernier groupe': ('Joindre au 06 12 34 56', '78. Merci.'),
    'téléphone, devant deux-points': ('Joindre au 06 12 34 56', '78: le soir.'),
  };
  for (final e in coupes.entries) {
    test('${e.key} reste masqué', () async {
      final (debut, suite) = e.value;
      final entier = await Ecluse.redact('$debut $suite');
      final coupe = await Ecluse.redact('$debut\n$suite');
      final dernier = suite.substring(0, 2);
      expect(entier.maskedText, isNot(contains(dernier)));
      expect(coupe.maskedText, isNot(contains(dernier)));
    });
  }
}
