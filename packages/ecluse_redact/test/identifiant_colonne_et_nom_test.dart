// P2-1877, sonde de #2576 : une case « métier Nom numéro » d'une colonne
// d'identifiant était avalée entière, le dossier n'apprenait plus le patronyme
// et la pièce suivante le laissait partir.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _apres(List<String> pieces) async {
  final dossier = Dossier();
  var dernier = '';
  for (final piece in pieces) {
    final r = await Ecluse.redact(piece, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), piece);
    dernier = r.maskedText;
  }
  return dernier;
}

void main() {
  const intitules = [
    'PatientID', 'resident_id', 'ResidentNo', 'employee_no', 'emp_id', //
    'StaffID', 'MRN', 'badgeId', 'Badge', 'Matricule',
  ];
  const metiers = [
    'infirmière', 'kiné', 'éducateur', 'aide-soignant', 'psychologue', //
    'assistante sociale', 'médecin', 'ergothérapeute', 'secrétaire',
    'résident',
  ];

  test('le patronyme de la case est appris par le dossier', () async {
    for (final intitule in intitules) {
      for (final metier in metiers) {
        for (final sep in const [';', '\t']) {
          final piece =
              '$intitule${sep}statut\n$metier Zorvor 483920${sep}actif';
          expect(await _apres([piece, 'Rappeler Zorvor.']),
              isNot(contains('Zorvor')),
              reason: piece);
        }
      }
    }
  });

  test('capitales, numéro devant le nom, nom déjà vu', () async {
    for (final cellule in const [
      'infirmière ZORVOR 483920',
      '483920 infirmière Zorvor',
    ]) {
      expect(
          (await _apres(
                  ['PatientID;statut\n$cellule;actif', 'Rappeler Zorvor.']))
              .toLowerCase(),
          isNot(contains('zorvor')),
          reason: cellule);
    }
    expect(
        await _apres([
          'Zorvor est passé.',
          'PatientID;statut\nkiné Zorvor 483920;actif',
          'Rappeler Zorvor.',
        ]),
        isNot(contains('Zorvor')));
  });

  test('le numéro reste masqué', () async {
    for (final intitule in intitules) {
      final masque =
          await _apres(['$intitule;statut\nkiné Zorvor 483920;actif']);
      expect(masque, isNot(contains('483920')), reason: intitule);
      expect(masque, isNot(contains('Zorvor')), reason: intitule);
    }
  });
}
