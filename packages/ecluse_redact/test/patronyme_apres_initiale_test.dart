import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-999 : « Prénom I. Nom » laissait le patronyme en clair, même derrière une
/// civilité. Tous les noms sont inventés.
void main() {
  const prenoms = ['David', 'Solène', 'Claire', 'Paul', 'Marie', 'Julie'];
  const debuts = ['Qu', 'Vr', 'Kel', 'Dr', 'Str', 'Br', 'Tr', 'Z'];
  const fins = ['ovaux', 'abrun', 'elin', 'orach', 'ivant', 'uquet', 'ozyk'];
  const lettres = 'BCDEFGHJKLMNPRSTV';
  const contextes = [
    '{}.',
    '{} est venu.',
    '{} ce matin.',
    'Compte rendu de {}.',
    '{}, 80 ans.',
    'Vu {} à 10 h.',
    '{} de retour au service.',
    '{} a appelé.',
  ];

  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  for (final initiales in [1, 2]) {
    for (final point in [true, false]) {
      for (final civilite in [true, false]) {
        for (final capitales in [false, true]) {
          test(
              '200 noms : $initiales initiale(s), point $point, civilité '
              '$civilite, capitales $capitales', () async {
            final r = Random(999);
            var enClair = 0;
            for (var i = 0; i < 200; i++) {
              final nom = debuts[r.nextInt(debuts.length)] +
                  fins[r.nextInt(fins.length)];
              final ini = [
                for (var k = 0; k < initiales; k++)
                  '${lettres[r.nextInt(lettres.length)]}${point ? '.' : ''}'
              ].join(' ');
              var mention = '${prenoms[i % prenoms.length]} $ini $nom';
              if (capitales) mention = mention.toUpperCase();
              if (civilite) mention = '${capitales ? 'MME' : 'Mme'} $mention';
              final sortie = await masque(
                  contextes[i % contextes.length].replaceFirst('{}', mention));
              if (sortie.toLowerCase().contains(nom.toLowerCase())) enClair++;
            }
            expect(enClair, 0);
          });
        }
      }
    }
  }

  test('le patronyme est appris par le dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Mme Solène K. Quorvaux est là.', dossier: dossier);
    final suite =
        await Ecluse.redact('Rappeler Quorvaux demain.', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Quorvaux')));
  });

  test('et vaut pour les autres mentions du même texte', () async {
    expect(await masque('Vu David B. Kelbrun ce matin. Kelbrun repart.'),
        isNot(contains('Kelbrun')));
  });

  // Coût connu : un nom commun suivi d'un homographe de verbe (« Prochaine
  // visite ») est encore lu comme un nom.
  test('témoins : une phrase qui suit une initiale reste lisible', () async {
    const suites = [
      'Rendez-vous lundi.',
      'Il repart lundi.',
      'Traitement inchangé.',
      'Demain matin.',
      'Toilette faite.',
      'Douleur au genou.',
      'Appétit conservé.',
      'Sortie prévue.',
      'Surveillance : normale.',
      'Elle va bien.',
      'Pas de douleur.',
    ];
    for (final suite in suites) {
      for (final avant in ['Vu Claire L. ', 'Vu Mme Claire L. ']) {
        expect(await masque('$avant$suite'), endsWith(suite), reason: avant);
      }
    }
  });

  test('« A » sans point en capitales reste un verbe', () async {
    expect(await masque('SOPHIE A REFUSÉ LE SOIN.'), contains('REFUSÉ'));
    expect(await masque('MME ELOÏSE KELBRUN À RÉÉVALUER PAR LE MÉDECIN.'),
        contains('RÉÉVALUER PAR'));
  });

  test('rien ne se lit à travers les cellules d’un tableau', () async {
    final sortie = await masque('Patient\tPatient\nSolène Nguyen\tL. Nguyen');
    expect(sortie, isNot(contains('Nguyen')));
    expect(sortie, isNot(contains('Solène')));
  });

  test('un numéro de voie collé n’est pas pris dans le nom', () async {
    expect(await masque('Vu Paul B. Kelbrun-3 rue des Lilas.'),
        isNot(contains('Lilas')));
  });
}
