/// En-têtes anglais d'un export (P2-1356) : « Full Name », « Patient Name »,
/// « Employee »… désignent des personnes. Un patronyme seul, que rien d'autre
/// ne reconnaît, partait en clair sous ces colonnes. Données inventées.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String texte) async =>
    (await Ecluse.redact(texte)).maskedText;

void main() {
  const entetes = [
    'Full Name', 'FullName', 'full_name', 'Patient Name', 'PATIENT NAME', //
    'Resident Name', 'Client Name', 'Customer Name', 'Employee Name',
    'Employee', 'Staff Name', 'Contact Name', 'Tenant Name', 'Guardian Name',
    'Beneficiary Name', 'Legal Name', 'Maiden Name',
  ];

  group('un patronyme seul sous la colonne est masqué', () {
    for (final entete in entetes) {
      for (final sep in [';', ',', '\t', '|']) {
        test('$entete (séparateur ${sep.codeUnitAt(0)})', () async {
          final sortie = await _masque(
              '$entete${sep}Ward${sep}Status\nQuorvaux${sep}B2${sep}ok\n'
              'Brelard${sep}B3${sep}ok');
          expect(sortie, isNot(contains('Quorvaux')));
          expect(sortie, isNot(contains('Brelard')));
          expect(sortie, contains('B2${sep}ok'));
        });
      }
    }
  });

  test('le nom de la colonne est repris dans la prose qui suit', () async {
    final sortie = await _masque('Full Name;Ward\nQuorvaux;B2\n\n'
        'Call Quorvaux tomorrow.');
    expect(sortie, isNot(contains('Quorvaux')));
  });

  group('témoins : les autres « Name » ne désignent personne', () {
    for (final entete in [
      'Product Name', 'File Name', 'Job Number', 'Project Name', //
      'Device Name', 'Company Name', 'Ward Name', 'Job Title',
    ]) {
      test(entete, () async {
        final sortie =
            await _masque('$entete;Quantity\nQuorvaux;12\nBrelard;3');
        expect(sortie, contains('\nQuorvaux;12\nBrelard;3'));
      });
    }
  });

  test('une réponse ou un numéro sous « Employee » reste lisible', () async {
    final sortie =
        await _masque('Employee;Ward\nyes;B2\n1037;B3\nEmployee 3;B4');
    expect(sortie, contains('1037;B3'));
    expect(sortie, contains('Employee 3;B4'));
  });

  test('une ligne irrégulière sous « Full Name » est refusée', () async {
    expect(
      () => Ecluse.redact('Full Name;Ward;Status\nQuorvaux;B2\nBrelard;B3;ok'),
      throwsA(isA<TableauAmbiguException>()),
    );
  });
}
