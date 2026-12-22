import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/name_detector.dart';
import 'package:test/test.dart';

/// « Nom : Marchetti » seul sur sa ligne, sans « Prénom : » (P2-899). Données
/// synthétiques.
void main() {
  const masques = {
    'Nom : Marchetti\nService : gériatrie': 'Marchetti',
    'Nom : Quenelle': 'Quenelle',
    'Patronyme : Quenelle': 'Quenelle',
    'PATRONYME : QUENELLE\nService : gériatrie': 'QUENELLE',
    'Nom de famille : Quenelle': 'Quenelle',
    'Nom : QUENELLE\nChambre 12, régime sans sel.': 'QUENELLE',
    '- Nom : Quenelle': 'Quenelle',
    '2) Nom : Quenelle;': 'Quenelle',
    '**Nom :** Quenelle': 'Quenelle',
    'Nom: Quenelle\r\nAdmis hier.': 'Quenelle',
    'Nom : Le Quenelle': 'Quenelle',
    'Nom : Van der Quenelle': 'Quenelle',
    'Nom : Quenelle Zorglub': 'Zorglub',
    'Nom : Quenelle, 82 ans': 'Quenelle',
    'Nom : Quenelle (chambre 3)': 'Quenelle',
    'Nom : Quenelle - gériatrie': 'Quenelle',
    'Nom : Quenelle né le 03/04/1950': 'Quenelle',
    'Nom : Quenelle.': 'Quenelle',
  };
  for (final MapEntry(key: texte, value: reste) in masques.entries) {
    test('masqué : ${texte.replaceAll('\n', '\\n')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(reste)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  const intacts = [
    'Nom : ',
    'Nom :\nQuenelle',
    'Patronyme :\nService : gériatrie',
    'Nom : voir ci-dessous',
    'Nom : Voir ci-dessous',
    'Nom : Aspirine',
    'Nom : Paracétamol',
    'Nom : Gériatrie',
    'Nom : Comptabilité',
    'Nom : Cardiologie',
    'Nom : Lingerie',
    'Nom : Service Social',
    'Nom : Planning.xlsx',
    'Nom : Export_2026',
    'Nom : Lundi',
    'Nom : Inconnu',
    'Fiche produit\nNom : Zorglub',
    'Médicament\nNom : Zorglub',
    'nom: Quenelle',
    'Surnom : Quenelle',
    'Le nom : Quenelle n\'est pas lu au milieu d\'une ligne',
  ];
  for (final texte in intacts) {
    test('intact : ${texte.replaceAll('\n', '\\n')}', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  test('un établissement derrière « Nom : » reste un établissement', () async {
    final r = await Ecluse.redact('Nom : Foyer Les Tilleuls');
    expect(r.maskedText, 'Nom : [ETABLISSEMENT_1]');
  });

  test('la liste des choses nommées ne contient aucun nom de l\'INSEE', () {
    String plie(String m) {
      var s = m.toLowerCase();
      const avec = 'àâäéèêëîïôöùûüÿç';
      const sans = 'aaaeeeeiioouuuyc';
      for (var i = 0; i < avec.length; i++) {
        s = s.replaceAll(avec[i], sans[i]);
      }
      return s;
    }

    final insee = <String>{};
    for (final f in [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz'
    ]) {
      final octets = File('../ecluse_reference/assets/$f').readAsBytesSync();
      for (final l
          in const LineSplitter().convert(utf8.decode(gzip.decode(octets)))) {
        if (l.isEmpty || l.startsWith('#')) continue;
        insee.add(plie(l.split('\t').first));
      }
    }
    expect(insee.length, greaterThan(100000));
    // « Prénom » et « Demande » : noms rares, laissés en clair (des tests
    // antérieurs exigent que ces libellés restent lisibles).
    final fautifs = NameDetector.chosesNommeesPourTest
        .difference({'prenom', 'demande'}).intersection(insee);
    expect(fautifs, isEmpty);
  });

  test('le nom établi est masqué dans la suite du texte', () async {
    final r = await Ecluse.redact('Nom : Quenelle\nHier, Quenelle a appelé.');
    expect(r.maskedText, isNot(contains('Quenelle')), reason: r.maskedText);
  });
}
