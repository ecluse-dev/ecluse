// P2-1877 : intitulés d'exports anglais ou collés (« PatientID », « MRN »…).
// Les 20 numéros d'une colonne restaient tous en clair.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

const _intitules = [
  'PatientID', 'patient_id', 'patientId', 'resident_id', 'ResidentNo', //
  'employee_no', 'EmployeeNumber', 'emp_id', 'StaffID', 'MRN', 'badgeId',
];

Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  test('50 numéros par intitulé, aucun en clair', () async {
    final alea = Random(1877);
    for (final sep in const [';', ',', '\t']) {
      for (final intitule in _intitules) {
        final numeros = [
          for (var i = 0; i < 50; i++) '${100000 + alea.nextInt(900000)}',
        ];
        final masque = await _masque(
            '$intitule${sep}statut\n${numeros.map((n) => '$n${sep}actif').join('\n')}');
        expect(numeros.where(masque.contains), isEmpty,
            reason: '$intitule $sep');
        expect(masque.split('\n').first, '$intitule${sep}statut');
      }
    }
  });

  test('un numéro à lettres ou à tirets est masqué', () async {
    for (final n in const ['PT-48213', 'A48213', '2024-0153', '48 15 162']) {
      expect(await _masque('PatientID;statut\n$n;actif'), isNot(contains(n)),
          reason: n);
    }
  });

  test('une date, un horaire ou un lot reste lisible', () async {
    for (final intitule in _intitules) {
      final texte = '$intitule;statut\n12/03/2026;actif\n2026-03-12;actif\n'
          'lot 250;actif\n7h-14h;actif\n12;actif';
      expect(await _masque(texte), texte, reason: intitule);
    }
  });
}
