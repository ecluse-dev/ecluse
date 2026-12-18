import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-715 : derrière « dossier de », « à la demande de » ou « entretien avec »,
/// « nom ep. nom » et « nom épouse nom » masquent les deux noms. Avant : le nom
/// d'épouse restait en clair (100 % des cas, mesure P2-705). Chemin mesuré :
/// `Ecluse.redact` (ce que reçoit le LLM). Noms synthétiques ; aucun texte réel.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const prenoms = ['julien', 'sophie', 'thomas', 'marie', 'yaroslav'];
  const duos = [
    ['vasseur', 'perrot'],
    ['chevrier', 'verdier'],
    ['lacombe', 'tarvenic'],
  ];
  const contextes = [
    'le dossier de',
    'suite à la demande de',
    'compte rendu : entretien avec',
  ];
  const liens = ['ep.', 'ep', 'épouse'];

  String casse(String s, String forme) => switch (forme) {
        'minuscules' => s,
        'phrase' => s[0].toUpperCase() + s.substring(1),
        _ => s.toUpperCase(),
      };

  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    test('prénom + nom + lien + nom d\'épouse, $forme', () async {
      var n = 0;
      for (final ctx in contextes) {
        for (final p in prenoms) {
          for (final d in duos) {
            for (final lien in liens) {
              final texte =
                  casse('$ctx $p ${d[0]} $lien ${d[1]} est incomplet', forme);
              final r = (await masque(texte)).toLowerCase();
              for (final mot in [p, d[0], d[1]]) {
                expect(r.contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r, contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
      }
      expect(n, 135);
    });
  }

  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    test('sans prénom : nom + lien + nom d\'épouse, $forme', () async {
      var n = 0;
      for (final ctx in contextes) {
        for (final d in duos) {
          for (final lien in liens) {
            final texte =
                casse('$ctx ${d[0]} $lien ${d[1]} est incomplet', forme);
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
      expect(n, 27);
    });
  }

  // Reprise (décision 175) : le conjoint écrit « prénom + nom » ou un nom double
  // commençant par un prénom était masqué en entier sur main ; il doit l'être
  // encore.
  const conjoints = [
    ['marie', 'perrot'],
    ['sophie', 'lacombe'],
    ['martin', 'lacombe'],
    ['thomas', 'verdier'],
  ];
  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    test('conjoint « prénom + nom », $forme', () async {
      var n = 0;
      for (final ctx in contextes) {
        for (final p in ['julien', 'yaroslav']) {
          for (final lien in liens) {
            for (final c in conjoints) {
              final texte = casse(
                  '$ctx $p vasseur $lien ${c[0]} ${c[1]} est incomplet', forme);
              final r = (await masque(texte)).toLowerCase();
              for (final mot in [p, 'vasseur', c[0], c[1]]) {
                expect(r.contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r, contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
      }
      expect(n, 72);
    });

    test('sans prénom du titulaire, conjoint « prénom + nom », $forme',
        () async {
      var n = 0;
      for (final ctx in contextes) {
        for (final lien in liens) {
          for (final c in conjoints) {
            final texte = casse(
                '$ctx vasseur $lien ${c[0]} ${c[1]} est incomplet', forme);
            final r = (await masque(texte)).toLowerCase();
            for (final mot in ['vasseur', c[0], c[1]]) {
              expect(r.contains(mot), isFalse,
                  reason: 'mot en clair (forme $forme, cas $n)');
            }
            expect(r, contains('est incomplet'),
                reason: 'mot suivant avalé (cas $n)');
            n++;
          }
        }
      }
      expect(n, 36);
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
        final r =
            await masque('le dossier de julien vasseur ep. perrot $suite');
        expect(r.contains('perrot'), isFalse);
        expect(r.contains(suite), isTrue, reason: 'suite avalée : $suite');
      });
    }
  });

  group('conjoint « prénom + nom » : aucun mot suivant avalé', () {
    const suites = [
      'est incomplet',
      'mardi prochain',
      'du 12 mars 2026',
      'le 5 mars',
      '12/03/2026',
    ];
    for (final suite in suites) {
      test(suite, () async {
        final r = await masque(
            'le dossier de julien vasseur ep. marie perrot $suite');
        expect(r.contains('marie'), isFalse);
        expect(r.contains('perrot'), isFalse);
        expect(r.contains(suite), isTrue, reason: 'suite avalée : $suite');
      });
    }
  });

  group('rien de nouveau hors du cas visé', () {
    test('« épouse » sans nom derrière : rien d\'ajouté', () async {
      final r = await masque('le dossier de julien vasseur épouse est clos');
      expect(r, contains('épouse est clos'));
    });
    test('« épouse » suivie d\'un mot de dossier', () async {
      final r = await masque('le dossier de julien vasseur épouse du service');
      expect(r, contains('épouse du service'));
    });
    test('prénom + nom seul reste masqué', () async {
      final r = await masque('le dossier de julien vasseur est incomplet');
      expect(r.contains('julien'), isFalse);
      expect(r.contains('vasseur'), isFalse);
    });
  });
}
