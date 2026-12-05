import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-402 (décision 61, sonde sur #719) : un FINESS qui suit une date écrite
/// avec des espaces (« 08 05 1995 ») ou une année sur deux chiffres
/// (« 08.11.94 ») ne laisse plus aucun de ses chiffres en clair dans ce que
/// reçoit le LLM (`Ecluse.redact`). Textes et identifiants synthétiques.
///
/// Hors de ce test : le reste d'un vrai téléphone après une date
/// (« Vu le 05/01/1999⏎04 54 56 28 41 ») demande le détecteur de téléphone,
/// hors des fichiers prévus par la fiche (voir la PR).

Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  const familles = <String, String>{
    'espaces, ligne': 'Patient Jean DUPONT 08 05 1995\n40 352 056 2 noté.',
    'points, année sur 2 chiffres':
        'Patient Jean DUPONT 08.11.94 34 333 776 2 noté.',
    'tirets, année sur 2 chiffres':
        'Patient Jean DUPONT 08-11-94 34 333 776 2 noté.',
  };
  for (final f in familles.entries) {
    test('aucun chiffre du FINESS en clair : ${f.key}', () async {
      final m = await masque(f.value);
      expect(m.replaceAll(RegExp(r'\d{4}'), '').contains(RegExp(r'\d{3}')),
          isFalse,
          reason: m);
      expect(m, contains('[FINESS_1]'));
    });
  }

  test('voisins : noms, établissement et adresse restent masqués', () async {
    final m = await masque('Mme Hélène Garcia, Patient 08 05 1995\n'
        '40 352 056 2 Clinique Saint-Joseph, 25000 Besançon.');
    for (final v in ['Garcia', 'Hélène', '25000', '352', 'Saint-Joseph']) {
      expect(m, isNot(contains(v)), reason: m);
    }
  });

  test('restauration à l\'octet près', () async {
    for (final t in familles.values) {
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }
  });

  test('témoin : une date seule n\'est pas masquée en plus', () async {
    expect(await masque('Rendez-vous le 08 05 1995 pour 150 patients.'),
        'Rendez-vous le 08 05 1995 pour 150 patients.');
  });
}
