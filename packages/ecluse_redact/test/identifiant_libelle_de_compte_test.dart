import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Identifiant de client, de salarié ou d'utilisateur derrière son libellé
/// (P2-1013), lettres comprises. Valeurs fabriquées.
void main() {
  Future<String> masque(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText;
  }

  String valeur(int i) => switch (i % 4) {
        0 => 'G${4000 + i}U${700 + i % 200}',
        1 => 'EMP${212000 + i}',
        2 => 'cl-${1000 + i}-zk',
        _ => 'x${i + 10}b',
      };

  const libelles = [
    'ID client', 'Id salarié', 'ID utilisateur', 'ID_client', 'customer_id', //
    'employee_id', 'user_id', 'customerId', 'matricule', 'Matricule salarié',
    'identifiant', 'Identifiant utilisateur', 'login', 'nom d’utilisateur',
    "Nom d'utilisateur", 'user',
  ];

  final formes = <String, String Function(String, String)>{
    'deux-points': (l, v) => 'Dossier.\n$l : $v\nFin.',
    'clé=valeur': (l, v) => 'trace $l=$v ok',
    'JSON': (l, v) => '{"$l": "$v", "actif": true}',
  };

  for (final l in libelles) {
    test('$l : masqué', () async {
      for (var i = 0; i < 200; i++) {
        final v = valeur(i);
        final forme = formes.values.elementAt(i % formes.length);
        expect(await masque(forme(l, v)), isNot(contains(v)), reason: 'cas $i');
      }
    });
  }

  for (final l in ['ID client', 'matricule', 'identifiant', 'login']) {
    test('$l sans séparateur : masqué', () async {
      for (var i = 0; i < 200; i++) {
        final v = valeur(i);
        expect(await masque('Voir $l $v ce soir.'), isNot(contains(v)),
            reason: 'cas $i');
      }
    });
  }

  test('XML, attribut et tableau HTML', () async {
    for (final t in const [
      '<customer_id>G4198U798</customer_id>',
      '<login>zkorvel</login>',
      '<user login="zkorvel"/>',
      '<tr><td>Matricule</td><td>EMP212968</td></tr>',
      'matricule n° EMP212968',
      "Nom d'utilisateur : zkorvel.",
    ]) {
      final r = await masque(t);
      expect(r, isNot(contains('zkorvel')), reason: t);
      expect(r, isNot(contains('G4198U798')), reason: t);
      expect(r, isNot(contains('EMP212968')), reason: t);
    }
  });

  group('restent lisibles', () {
    for (final t in const [
      'Identifiant oublié, à réinitialiser.',
      'Login impossible depuis ce matin.',
      'Login : impossible depuis ce matin.',
      'Identifiant : à renseigner.',
      'Matricule : voir la fiche.',
      'La user story 1204 est prête.',
      'ID client : 12/03/2025',
      'Référence produit : G4198U798.',
      'Numéro de lot : EMP212968.',
      'Le matricule 7 est absent.',
    ]) {
      test(t, () async => expect(await masque(t), t));
    }
  });

  // Une valeur qui ne recouvre que le début d'une adresse IPv6 (P2-1012)
  // ne doit pas en laisser la fin en clair.
  test('valeur à cheval sur une IPv6 : rien ne reste en clair', () async {
    const t = 'login : zkorvel@2001:db8::1 puis fin';
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('db8')));
    expect(r.maskedText, isNot(contains('zkorvel')));
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}
