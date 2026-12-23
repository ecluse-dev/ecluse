import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// Un nom écrit derrière un libellé de mot de passe doit rester établi dans le
// dossier (P2-1006, complément) : sinon le patronyme seul repart en clair dans
// les pièces suivantes. Noms inventés.

const _libelles = [
  'Mot de passe', 'mdp', 'password', 'pwd', 'Passphrase', 'code PIN', 'PIN', //
  'code wifi', 'clé wifi', 'digicode', 'code d’accès', 'CVV',
];

void main() {
  test('dossier : le patronyme reste masqué dans la pièce suivante', () async {
    const noms = [
      ('Marie', 'Durand'),
      ('Marie', 'Lefèvre'),
      ('Paul', 'Martin'),
      ('Julie', 'Moreau'),
    ];
    final formes = <String Function(String, String)>[
      (p, n) => '$p $n',
      (p, n) => '$n $p',
      (p, n) => '${n.toUpperCase()} $p',
      (p, n) => '$p $n, chambre 12',
      (p, n) => 'Mme $n',
      (p, n) => 'M. $n',
      (p, n) => '« $p $n »',
      (p, n) => '${p.toLowerCase()} ${n.toLowerCase()}',
      (p, n) => '$p et Luc $n',
    ];
    var clair = 0, total = 0;
    for (final libelle in _libelles) {
      for (final forme in formes) {
        for (final (prenom, nom) in noms) {
          final dossier = Dossier();
          await Ecluse.redact('$libelle : ${forme(prenom, nom)}',
              dossier: dossier);
          final suite =
              await Ecluse.redact('$nom rappellera demain.', dossier: dossier);
          total++;
          if (suite.maskedText.contains(nom)) clair++;
        }
      }
    }
    // ignore: avoid_print
    print('patronymes en clair après un libellé : $clair / $total');
    expect(clair, 0);
  });
}
