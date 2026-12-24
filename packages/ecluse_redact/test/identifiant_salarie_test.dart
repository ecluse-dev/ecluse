import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1050 : identifiant de salarié, de client ou d'utilisateur derrière les
/// autres formes de son libellé. Valeurs fabriquées, graine fixe.
void main() {
  final alea = Random(1050);
  String lettres(int n) =>
      List.generate(n, (_) => 'ABEFGHKLMQRSTUVZ'[alea.nextInt(16)]).join();
  String chiffres(int n) => List.generate(n, (_) => alea.nextInt(10)).join();
  String valeur(int i) => switch (i % 4) {
        0 => 'Ra-${chiffres(4)}',
        1 => 'EMP${chiffres(6)}',
        2 => '${lettres(1)}${chiffres(4)}${lettres(1)}${chiffres(3)}',
        _ => '${lettres(2)}_${chiffres(5)}',
      };

  const libelles = [
    'ID de l’employé', "ID de l'employé", 'ID de la salariée', //
    'ID du collaborateur', 'Identifiant de l’agent', 'ID d’utilisateur',
    'Identifiant du client', 'employee_id', 'Employé(e)-ID', 'Salarié-ID',
    'collaborateur_id', 'ID-collaborateur', 'IdCollaborateur', 'agent_id',
    'AgentID', 'utilisateur-id', 'client ID', 'Client-Id', 'staff_id',
    'StaffID', 'worker_id', 'ID employee', 'id_user', 'ID_customer',
    'Employee ID',
  ];

  for (final l in libelles) {
    test('$l : 0 en clair sur 50 valeurs', () async {
      var clairs = 0;
      for (var i = 0; i < 50; i++) {
        final v = valeur(i);
        final t = switch (i % 3) {
          0 => 'Dossier.\n$l : $v\nFin.',
          1 => 'trace $l=$v ok',
          _ => '{"$l": "$v", "actif": true}',
        };
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        if (r.maskedText.contains(v)) clairs++;
      }
      expect(clairs, 0);
    });
  }

  test('200 témoins : 5 % au plus', () async {
    final formes = <String Function(String)>[
      (v) => 'ID de l’article : $v',
      (v) => 'ID de transaction : $v',
      (v) => 'ID du produit : $v',
      (v) => 'Identifiant de la commande : $v',
      (v) => 'transaction_id=$v',
      (v) => 'Le client idéal commande $v ce mois.',
      (v) => 'L’agent a validé la fiche $v.',
      (v) => 'order_id: $v',
      (v) => 'Identifiant du lot : $v',
      (v) => 'ID de session : $v',
    ];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final t = formes[i % formes.length](valeur(i));
      if ((await Ecluse.redact(t)).maskedText != t) masques++;
    }
    expect(masques, lessThanOrEqualTo(10));
  });

  test('sans chiffre, la valeur reste lisible', () async {
    for (final t in const [
      'ID de l’employé : inconnu',
      'employee_id : null',
      'Client ID : à renseigner',
    ]) {
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
