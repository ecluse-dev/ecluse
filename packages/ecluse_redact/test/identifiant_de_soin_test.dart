import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1058 : identifiant derrière un libellé de soin ou du médico-social
/// (« ID patient », « resident_id »…). Valeurs fabriquées, graine fixe.
void main() {
  final alea = Random(1058);
  String lettres(int n) =>
      List.generate(n, (_) => 'ABEFGHKLMQRSTUVZ'[alea.nextInt(16)]).join();
  String chiffres(int n) => List.generate(n, (_) => alea.nextInt(10)).join();
  String valeur(int i) => switch (i % 4) {
        0 => 'X${chiffres(5)}',
        1 => 'PAT${chiffres(6)}',
        2 => '${lettres(2)}-${chiffres(4)}',
        _ => '${lettres(1)}${chiffres(3)}${lettres(1)}${chiffres(2)}',
      };

  const libelles = [
    'ID patient', 'ID résident', 'ID du bénéficiaire', 'ID client', //
    'ID de la patiente', 'ID de l’usager', 'ID assuré', 'ID de l’assurée',
    'ID adhérent', 'ID de la personne accompagnée', 'ID du séjour',
    'ID séjour', 'ID dossier patient', 'ID du dossier patient',
    'Identifiant patient', 'Identifiant du résident', 'Matricule résident',
    'patient_id', 'patientId', 'IdPatient', 'PatientID', 'ID-résident',
    'resident_id', 'beneficiaire_id', 'idBeneficiaire', 'assure_id',
    'adherent_id', 'sejour_id', 'id_sejour', 'dossier_patient_id',
    'personne_accompagnee_id', 'IdPersonneAccompagnee', 'ID PATIENT',
    'Id Résidente', 'Patient ID', 'Usager-ID',
  ];

  for (final l in libelles) {
    test('$l : 0 en clair sur 50 valeurs', () async {
      var clairs = 0;
      for (var i = 0; i < 50; i++) {
        final v = valeur(i);
        final t = switch (i % 6) {
          0 => 'Transmission.\n$l : $v\nFin.',
          1 => 'trace $l=$v ok',
          2 => '{"$l": "$v", "actif": true}',
          3 => 'Pour info, $l est $v.',
          4 => '$l n° $v, à classer.',
          _ => 'Noter $l $v au registre.',
        };
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        if (r.maskedText.contains(v)) clairs++;
      }
      expect(clairs, 0);
    });
  }

  test('« ID du séjour » suivi d’une date ou d’une heure : pas un identifiant',
      () async {
    for (final suite in const [
      '12/03/2026', '2026-03-12', '2026-03-12T14:30', '12/03', '12-03', //
      '1er mars', '14h30', '14:30', '9h', '3ème étage',
    ]) {
      for (final t in [
        'ID du séjour $suite',
        'ID patient : $suite',
        'ID séjour est $suite',
      ]) {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('[IDENTIFIANT')), reason: t);
      }
    }
  });

  test(
      '« ID patient » suivi d’un téléphone, d’un NIR ou d’un nom : le type '
      'de la donnée est gardé', () async {
    final tel = await Ecluse.redact('ID patient : 06 39 98 41 27');
    expect(tel.maskedText, 'ID patient : [TELEPHONE_1]');
    final nom = await Ecluse.redact('ID du séjour : Mme Vernuchot');
    expect(nom.maskedText, contains('[NOM_1]'));
    expect(nom.maskedText, isNot(contains('Vernuchot')));
    expect(nom.maskedText, isNot(contains('[IDENTIFIANT')));
  });

  test('200 témoins : 5 % au plus', () async {
    final formes = <String Function(int)>[
      (i) => 'ID patient à compléter avant le ${1 + i % 28} mars.',
      (i) => 'L’ID résident est obligatoire depuis 20${20 + i % 7}.',
      (i) => 'Le patient occupe la chambre ${100 + i}.',
      (i) => 'ID du séjour : en attente ($i jours).',
      (i) => 'La carte d’assuré est valable ${1 + i % 9} ans.',
      (i) => 'Identifiant patient inconnu, voir page ${1 + i}.',
      (i) => 'ID de la patientèle : RAS, $i appels.',
      (i) => 'Le bénéficiaire est âgé de ${60 + i % 30} ans.',
      (i) => 'ID adhérent non renseigné pour ${2 + i % 9} dossiers.',
      (i) => 'Séjour n° ${1 + i % 9} : bilan à ${8 + i % 10} h.',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final t = formes[i % formes.length](i);
      if ((await Ecluse.redact(t)).maskedText.contains('[IDENTIFIANT')) {
        masques++;
      }
    }
    // ignore: avoid_print
    print('témoins masqués : $masques / 200');
    expect(masques, lessThanOrEqualTo(10));
  });

  group('décision 284 : un libellé suivi d\'un autre libellé', () {
    for (final (texte, valeur) in const [
      ('ID patient : Matricule : 88213', '88213'),
      ('Dossier patient - login : jdubreuil', 'jdubreuil'),
      ('ID client est matricule 88213', '88213'),
      ('Identifiant interne est employee_id=E99120', 'E99120'),
      ('ID résident : ID client : X4471', 'X4471'),
    ]) {
      test(texte, () async {
        expect(
            (await Ecluse.redact(texte)).maskedText, isNot(contains(valeur)));
      });
    }
  });
}
