/// P2-1033 : lecture des colonnes d'identifiant d'un tableau. Valeurs
/// synthétiques. La fonction n'est pas encore branchée dans `Ecluse.redact`
/// (voir la PR) : ces tests portent sur la lecture seule.
library;

import 'package:ecluse_redact/src/heuristics/tableau_csv.dart';
import 'package:test/test.dart';

List<String> _lues(String t) => [
      for (final c in cellulesDIdentifiants(t)) t.substring(c.start, c.end),
    ];

void main() {
  const libelles = [
    'Matricule',
    'Matricule salarié',
    'ID client',
    'ID Salarié',
    'customer_id',
    'employee_id',
    'user_id',
    'Identifiant',
    'user',
  ];

  test('colonnes d’identifiant lues avec les quatre séparateurs', () {
    for (final sep in [';', ',', '\t', '|']) {
      for (final libelle in libelles) {
        final t = '$libelle${sep}Service\nG4198U798${sep}Cardio\n'
            'EMP212968${sep}Gériatrie';
        expect(_lues(t), ['G4198U798', 'EMP212968'], reason: libelle);
      }
    }
  });

  test('« Login » et « Nom d’utilisateur » : une valeur sans chiffre compte',
      () {
    expect(_lues('Login;État\nqsvrlt;actif\nnon;clos'), ['qsvrlt']);
    expect(_lues('Nom d’utilisateur;État\nqsvrlt;actif'), ['qsvrlt']);
  });

  test('sans chiffre, une autre colonne ne donne rien', () {
    expect(_lues('Matricule;Service\nà créer;Cardio'), isEmpty);
  });

  test('« Référence produit », « Lot » et « username » ne sont pas lues', () {
    expect(_lues('Référence produit|Lot\nAB12345C|LOT-2026-01'), isEmpty);
    expect(_lues('username;Lot\nqsvrlt7;LOT-2026-01'), isEmpty);
  });

  test('une phrase à virgules n’est pas un tableau', () {
    expect(_lues('Matricule, badge et clés rendus\nRDV 14h, salle 2'), isEmpty);
  });

  test('un tableau ambigu ne lève pas ici', () {
    expect(_lues('Matricule;Service\nA12345;Cardio\nA12346;Cardio;x'), isEmpty);
  });
}
