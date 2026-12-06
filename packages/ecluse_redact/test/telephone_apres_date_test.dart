import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-404 (décision 62, partie bloquée de P2-402) : un vrai numéro de
/// téléphone qui suit une date n'en laisse plus aucun groupe en clair dans ce
/// que reçoit le LLM (`Ecluse.redact`). Avant : les séparateurs d'un numéro
/// admettent la barre et l'espace, la fenêtre commençait dans la date
/// (« 08/03/2006 03 ») et avalait le début du numéro ; seule cette fenêtre
/// était lue. Numéros synthétiques.

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  const numeros = ['04 54 56 28 41', '03 11 08 25 55'];
  const dates = ['05/01/1999', '08.03.2006', '08-03-2006', '08 03 2006'];
  const blancs = <String, String>{
    'retour': '\n',
    'espace': ' ',
    'insécable': ' ',
    'tabulation': '\t',
    'fine insécable': ' ',
    'retour Windows': '\r\n',
  };

  for (final n in numeros) {
    for (final d in dates) {
      for (final b in blancs.entries) {
        test('numéro entièrement masqué : $d + ${b.key} + $n', () async {
          final m = await masque('Vu le $d${b.value}$n 150 euros');
          for (final groupe in n.split(' ')) {
            expect(m.replaceFirst(d, '').contains(groupe), isFalse, reason: m);
          }
          expect(m, contains('[TELEPHONE_1]'));
        });
      }
    }
  }

  test('lecture ajoutée sans retirer la fenêtre actuelle', () {
    final e =
        const TelephoneDetector().detect('Vu le 08/03/2006 03 11 08 25 55');
    expect(e.map((x) => x.value), contains('08/03/2006 03'));
    expect(e.map((x) => x.value), contains('03 11 08 25 55'));
  });

  test('la date que la fenêtre masquait reste masquée (rien de moins)',
      () async {
    expect(await masque('Vu le 08/03/2006\u00a003 11 08 25 55, ok'),
        'Vu le [TELEPHONE_1], ok');
  });

  test('restauration à l\'octet près', () async {
    for (final t in [
      'Vu le 05/01/1999\n04 54 56 28 41 150 euros',
      'Vu le 08/03/2006 03 11 08 25 55, Jeanne Morel',
    ]) {
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('voisins : nom, établissement et adresse restent masqués', () async {
    final m =
        await masque('Mme Hélène Garcia, Clinique du Parc, vu le 08/03/2006 '
            '03 11 08 25 55, 25000 Besançon, Pierre Durand.');
    expect(m, isNot(contains('Garcia')));
    expect(m, isNot(contains('Durand')));
    expect(m, isNot(contains('Parc')));
    expect(m, isNot(contains('25000')));
    for (final morceau in ['03 11', '11 08', '08 25', '25 55']) {
      expect(m.contains(morceau), isFalse, reason: m);
    }
  });

  test('témoin : une date suivie d\'un nombre ordinaire n\'est pas masquée',
      () async {
    expect(await masque('Vu le 12/03/2024 150 patients.'),
        'Vu le 12/03/2024 150 patients.');
    expect(await masque('Vu le 12/03/2024\n15 patients.'),
        'Vu le 12/03/2024\n15 patients.');
  });

  test('témoin : un numéro sans date est lu comme avant', () async {
    expect(
        await masque('Tél. 03 11 08 25 55 noté.'), 'Tél. [TELEPHONE_1] noté.');
  });
}
