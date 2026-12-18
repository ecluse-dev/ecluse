import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-714 : derrière « dossier de », « à la demande de » ou « entretien avec »,
/// un nom de trois mots (prénom + deux noms, ou prénom + nom + « de » + nom)
/// est masqué en entier. Avant : le troisième mot restait en clair (98 % des
/// cas, mesure P2-705). Chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).
/// Noms synthétiques ; aucun texte réel.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const prenoms = ['julien', 'sophie', 'thomas', 'marie'];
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

  String casse(String s, String forme) => switch (forme) {
        'minuscules' => s,
        'phrase' => s[0].toUpperCase() + s.substring(1),
        _ => s.toUpperCase(),
      };

  for (final forme in ['minuscules', 'phrase', 'capitales']) {
    group('trois mots, $forme', () {
      test('prénom + deux noms : aucun mot en clair', () async {
        var n = 0;
        for (final ctx in contextes) {
          for (final p in prenoms) {
            for (final d in duos) {
              final texte =
                  casse('$ctx $p ${d[0]} ${d[1]} est incomplet', forme);
              final r = await masque(texte);
              for (final mot in [p, d[0], d[1]]) {
                expect(r.toLowerCase().contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r.toLowerCase(), contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
        expect(n, 36);
      });

      test('prénom + nom + « de » + nom : aucun mot en clair', () async {
        var n = 0;
        for (final ctx in contextes) {
          for (final p in prenoms) {
            for (final d in duos) {
              final texte =
                  casse('$ctx $p ${d[0]} de ${d[1]} est incomplet', forme);
              final r = await masque(texte);
              for (final mot in [p, d[0], d[1]]) {
                expect(r.toLowerCase().contains(mot), isFalse,
                    reason: 'mot en clair (forme $forme, cas $n)');
              }
              expect(r.toLowerCase(), contains('est incomplet'),
                  reason: 'mot suivant avalé (cas $n)');
              n++;
            }
          }
        }
        expect(n, 36);
      });
    });
  }

  group('prénom inconnu du gazetteer', () {
    test('trois mots en clair avant : plus aucun en clair', () async {
      for (final texte in [
        'le dossier de yaroslav vasseur perrot est incomplet',
        'le dossier de yaroslav vasseur de lorme est incomplet',
        'à la demande de zorglub chevrier verdier est incomplet',
        'DOSSIER DE YAROSLAV VASSEUR PERROT EST INCOMPLET',
      ]) {
        final r = (await masque(texte)).toLowerCase();
        for (final mot in [
          'yaroslav',
          'zorglub',
          'vasseur',
          'perrot',
          'lorme',
          'chevrier',
          'verdier'
        ]) {
          expect(r.contains(mot), isFalse, reason: '$mot en clair');
        }
        expect(r, contains('est incomplet'));
      }
    });
  });

  group('aucun mot suivant avalé dans le jeton', () {
    const suites = [
      'est incomplet',
      'a été transmis',
      'arrive demain',
      'mardi prochain',
      'du 12 mars 2026',
      'de sortie est signé',
      'de soins infirmiers',
      'du service',
      '12/03/2026',
      'le 5 mars',
      'manque encore',
      'reste ouvert',
    ];
    for (final suite in suites) {
      test(suite, () async {
        final r = await masque('le dossier de julien vasseur perrot $suite');
        expect(r.contains('perrot'), isFalse);
        expect(r.contains('vasseur'), isFalse);
        expect(r.contains(suite), isTrue, reason: 'suite avalée : $suite');
      });
    }
  });

  test('« ep. » et « épouse » ne sont pas un troisième mot de nom', () async {
    for (final lien in ['ep.', 'épouse', 'née']) {
      final r = await masque('dossier de julien vasseur $lien perrot signé');
      expect(r, contains(lien), reason: 'lien avalé : $lien');
    }
  });

  group('ne démasque rien', () {
    test('prénom + un nom reste masqué', () async {
      final r = await masque('le dossier de julien vasseur est incomplet');
      expect(r.contains('julien'), isFalse);
      expect(r.contains('vasseur'), isFalse);
      expect(r, contains('est incomplet'));
    });
    test('sans contexte de nom, comportement d\'avant', () async {
      final r = await masque('rendez-vous julien vasseur perrot demain');
      expect(r.contains('julien'), isFalse);
    });
  });
}
