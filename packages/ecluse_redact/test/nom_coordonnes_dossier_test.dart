import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-716 : derrière « dossier de », « à la demande de » ou « entretien avec »,
/// deux noms coordonnés par « / » sans prénom (« vasseur / perrot ») sont
/// masqués tous les deux. Avant : ils restaient en clair (100 % des cas,
/// mesure P2-705). Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).
/// Noms synthétiques ; aucun texte réel.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const duos = [
    ['vasseur', 'perrot'],
    ['chevrier', 'verdier'],
    ['lacombe', 'tarvenic'],
    ['malorvin', 'quenelle'],
  ];
  const contextes = [
    'le dossier de',
    'suite à la demande de',
    'compte rendu : entretien avec',
  ];
  const seps = [' / ', '/', ' /', '/ '];

  String casse(String s, String forme) => switch (forme) {
        'minuscules' => s,
        'phrase' => s[0].toUpperCase() + s.substring(1),
        _ => s.toUpperCase(),
      };

  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    test('deux noms coordonnés, $forme', () async {
      var n = 0;
      for (final ctx in contextes) {
        for (final d in duos) {
          for (final sep in seps) {
            final texte = casse('$ctx ${d[0]}$sep${d[1]} est incomplet', forme);
            final r = (await masque(texte)).toLowerCase();
            for (final mot in d) {
              expect(r.contains(mot), isFalse,
                  reason: 'mot en clair (forme $forme, cas $n)');
            }
            expect(r, contains('est incomplet'),
                reason: 'mot suivant avalé (cas $n)');
            n++;
          }
        }
      }
      expect(n, 48);
    });
  }

  group('aucun mot suivant avalé', () {
    const suites = [
      'est incomplet',
      'a été transmis',
      'mardi prochain',
      'du 12 mars 2026',
      'de sortie est signé',
      'le 5 mars',
      '12/03/2026',
    ];
    for (final suite in suites) {
      test(suite, () async {
        final r = await masque('le dossier de vasseur / perrot $suite');
        expect(r.contains('perrot'), isFalse);
        expect(r.contains('vasseur'), isFalse);
        expect(r.contains(suite), isTrue, reason: 'suite avalée : $suite');
      });
    }
  });

  group('compléments de dossier coordonnés : rien de nouveau', () {
    const complements = [
      'soins / sortie',
      'admission / transfert',
      'psychiatrie / gériatrie',
      'lundi / mardi',
      'mars / avril',
      'caf / mdph',
      'tel / adresse',
      'nord / sud',
    ];
    for (final c in complements) {
      test(c, () async {
        final r = await masque('le dossier de $c est clos');
        expect(r, contains(c));
      });
    }
  });

  group('hors contexte de nom', () {
    test('sans « dossier de » : comportement d\'avant', () async {
      final r = await masque('vasseur / perrot est incomplet');
      expect(r, contains('vasseur / perrot'));
    });
    test('un seul côté : rien d\'ajouté', () async {
      final r = await masque('le dossier de vasseur / est clos');
      expect(r, contains('vasseur'));
    });
  });

  // Reprise (décision 176) : la règle ne doit ni laisser le patronyme d'un
  // second terme « prénom nom » en clair, ni couper une entité voisine
  // (établissement, adresse, commune, plaque) après « / ». Cas de la sonde de la
  // PR #1155, noms synthétiques.
  group('second terme « prénom nom » : le patronyme reste masqué', () {
    const cas = [
      [
        'le dossier de vasseur / julien chevrier est incomplet',
        ['vasseur', 'julien', 'chevrier']
      ],
      [
        'le dossier de vasseur/julien chevrier',
        ['vasseur', 'julien', 'chevrier']
      ],
      [
        'suite à la demande de vasseur / sophie lormeau, reçue hier',
        ['vasseur', 'sophie', 'lormeau']
      ],
      [
        'le dossier de vasseur / jean-pierre martin est clos',
        ['vasseur', 'jean-pierre', 'martin']
      ],
      [
        'entretien avec vasseur / marie tarvenic\nà revoir',
        ['vasseur', 'marie', 'tarvenic']
      ],
      [
        'le dossier de malorvin / paul quenelle est clos',
        ['malorvin', 'paul', 'quenelle']
      ],
      [
        'le dossier de julien / sophie chevrier est clos',
        ['julien', 'sophie', 'chevrier']
      ],
      [
        'entretien avec épouse / sophie lormeau hier',
        ['sophie', 'lormeau']
      ],
      [
        'suite à la demande de kinésithérapeute / julien chevrier',
        ['julien', 'chevrier']
      ],
      [
        'le dossier de éducateur / marie tarvenic',
        ['marie', 'tarvenic']
      ],
    ];
    for (final forme in ['minuscules', 'phrase', 'capitales']) {
      test(forme, () async {
        for (final c in cas) {
          final r = (await masque(casse(c[0] as String, forme))).toLowerCase();
          for (final mot in c[1] as List<String>) {
            expect(r.contains(mot), isFalse,
                reason: 'mot en clair : $mot ($forme)');
          }
        }
      });
    }
    test('le nom repris plus loin reste reconnu', () async {
      final r = await masque(
          'le dossier de vasseur / julien chevrier est clos. chevrier rappelle');
      expect(r.contains('chevrier'), isFalse);
    });
    test('nom puis prénom en capitales', () async {
      final r = (await masque('ENTRETIEN AVEC VASSEUR / CHEVRIER JULIEN, REÇU'))
          .toLowerCase();
      expect(r.contains('vasseur'), isFalse);
      expect(r.contains('chevrier'), isFalse);
      expect(r.contains('julien'), isFalse);
    });
  });

  group('une entité voisine après « / » n\'est jamais coupée', () {
    const cas = [
      [
        'le dossier de vasseur / ehpad bellevue est clos',
        ['bellevue']
      ],
      [
        'suite à la demande de vasseur / chu tarvolin',
        ['tarvolin']
      ],
      [
        'le dossier de delamarre-vassincourt / ehpad bellevue est clos',
        ['bellevue']
      ],
      [
        'le dossier de delamarre-vassincourt / foyer les tilleuls est clos',
        ['tilleuls']
      ],
      [
        'le dossier de delamarre-vassincourt / clinique saint-orvan',
        ['saint-orvan']
      ],
      [
        'le dossier de delamarre-vassincourt / hôpital de vesoul',
        ['vesoul']
      ],
      [
        'le dossier de vasseur / residence les iris',
        ['iris']
      ],
      [
        'LE DOSSIER DE VASSEUR / BELFORT (90000)',
        ['90000']
      ],
      [
        'le dossier de delamarre-vassincourt / chemin vert 25000 besançon',
        ['25000', 'besançon', 'vert']
      ],
      [
        'le dossier de vasseur / résidence du parc 4 allée des pins',
        ['parc']
      ],
      [
        'LE DOSSIER DE VASSEUR / AB-123-CD',
        ['123']
      ],
    ];
    for (final forme in ['minuscules', 'phrase', 'capitales']) {
      test(forme, () async {
        for (final c in cas) {
          final r = (await masque(casse(c[0] as String, forme))).toLowerCase();
          for (final mot in c[1] as List<String>) {
            expect(r.contains(mot), isFalse,
                reason: 'reste en clair : $mot ($forme)');
          }
        }
      });
    }
  });
}
