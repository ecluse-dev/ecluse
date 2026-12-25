import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1134 : une parenthèse entre le libellé et sa valeur. Valeurs fabriquées.

void main() {
  for (final libelle in [
    "N° demandeur d'emploi",
    'Numéro CAF',
    'N° de mutuelle',
    'Numéro de salarié',
    'Matricule',
    'ID patient',
    'Numéro de dossier',
    'N° de contrat',
    "Numéro d'allocataire",
  ]) {
    test('200 valeurs derrière « $libelle (…) » : 0 en clair', () async {
      final alea = Random(1134);
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final v = '${10000000 + alea.nextInt(89999999)}';
        final precision = [
          ' (à rappeler) : ',
          ' (ancien) : ',
          ' (voir page 12) : ',
          ' du foyer (à jour) est le ',
        ][i % 4];
        final r = await Ecluse.redact('$libelle$precision$v.');
        if (r.maskedText.contains(v)) clair++;
      }
      expect(clair, 0);
    });
  }

  test('la précision entre parenthèses reste lisible', () async {
    final r = await Ecluse.redact("N° demandeur d'emploi (voir page 12) : "
        '48151623.');
    expect(r.maskedText, contains('(voir page 12)'));
    expect(r.maskedText, isNot(contains('48151623')));
  });

  test('témoins : rien de masqué', () async {
    for (final t in [
      'Le numéro de contrat (voir page 12) sera communiqué plus tard.',
      'N° de mutuelle (voir page 123456) à compléter.',
      'Numéro de dossier (ouvert le 12/03/2026) : 14/04/2026.',
      'N° de dossier (effectif) : 12000 personnes.',
      'N° de compte (solde) : 125000 € au 31 décembre.',
      'Matricule (à demander).\nRéunion : 2026.',
      'Matricule (voir badge), poste : 4512',
      'N° de contrat (voir annexe), montant : 125000',
      'N° client (pro), réf produit : ART-55821',
      "Matricule (année d'attribution) : 2024",
      'Numéro de salarié (effectif total) : 12000',
      'N° de contrat (montant annuel) : 125000',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t);
    }
  });
}
