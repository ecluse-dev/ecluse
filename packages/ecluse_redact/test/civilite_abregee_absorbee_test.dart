import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-450 (décision 77, une seule règle ; arbitrage du pilote, décision 88) :
/// une adresse ou un établissement qui s'arrête sur une civilité abrégée
/// (« M », « Dr », « Pr »…) ne laisse plus en clair le nom qui la suit.
///
/// Défaut sur `main` : « 12 rue du M. Paul MAS » donnait « [ADRESSE_1]. Paul
/// MAS », « Clinique M. Paul MAS » donnait « [ETABLISSEMENT_1]. Paul MAS » : le
/// motif de voie ou d'établissement prend « M » pour un mot du nom, le point
/// l'arrête, et le prénom et le nom restent lisibles.
///
/// La première version (#812) prolongeait l'empan dans les détecteurs : elle
/// recouvrait l'entité `nom` de `NameDetector` et laissait la fin d'un nom à
/// particule ou à initiale en clair. La règle vit donc après la résolution des
/// chevauchements et n'ajoute que des entités `nom` séparées sur les morceaux
/// non couverts : rien de ce que `main` masquait ne peut être démasqué.
/// Noms et lieux synthétiques.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte : $texte');
    return r.maskedText;
  }

  group('les 9 entrées de la sonde (régressions de #812) restent masquées', () {
    // (texte, mots du nom qui ne doivent pas rester lisibles)
    const cas = <(String, List<String>)>[
      ('Il vit au 12 rue du M. Paul d\'Arcy depuis mars.', ['Paul', 'Arcy']),
      ('Admise à la Clinique Dr. Paul d\'Arcy depuis mars.', ['Paul', 'Arcy']),
      (
        'Admise à la Clinique Dr. Paul de la Tour depuis mars.',
        ['Paul', 'Tour']
      ),
      ('Admise à la Clinique Dr. Paul van Buren depuis mars.', ['Buren']),
      ('Admise à la Clinique Dr. Paul von Trier ce jour.', ['Trier']),
      ('Il vit au 12 rue du M. Paul ben Saïd ce jour.', ['Saïd']),
      ('Admise à la Clinique Dr. Paul ben Saïd ce jour.', ['Saïd']),
      ('Admise à la Clinique Dr. P. MAS ce jour.', ['MAS']),
      ('Suivie à l’EHPAD Mme. P. MAS ce jour.', ['MAS']),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final m = await masque(texte);
        for (final mot in mots) {
          expect(m, isNot(contains(mot)), reason: '« $mot » en clair : $m');
        }
      });
    }
  });

  group('les 3 faux positifs de la sonde ne sont pas prolongés', () {
    // Une seule capitale derrière la civilité : l'adresse ou l'établissement
    // ne se prolonge pas. Le détecteur de noms, lui, lit « M. Il » (comme dans
    // « Vu M. Il est sorti. ») : depuis P2-913, ce qu'il couvrait hors de
    // l'entité gagnante reste couvert.
    const cas = <(String, String)>[
      (
        'Admis à la Clinique M. Il est sorti.',
        'Admis à la [ETABLISSEMENT_1]. [NOM_1] est sorti.'
      ),
      (
        'Il vit 12 rue du M. Ensuite rien.',
        'Il vit [ADRESSE_1]. [NOM_1] rien.'
      ),
      (
        'Rendez-vous Clinique Me. Pour info.',
        'Rendez-vous [ETABLISSEMENT_1]. Pour info.'
      ),
    ];
    for (final (texte, attendu) in cas) {
      test(texte, () async {
        expect(await masque(texte), attendu);
      });
    }
  });

  group('le nom derrière la civilité abrégée est masqué (grille)', () {
    const civilites = ['M', 'Mme', 'Mlle', 'Dr', 'Pr', 'Me', 'Mr', 'MM', 'Mgr'];
    const personnes = [
      'Paul MAS',
      'Claire DUPONT',
      'Hugo Roux',
      'Léa Martin',
      'Paul d\'Arcy',
      'Paul de la Tour',
      'Paul van Buren',
      'Paul von Trier',
      'Paul ben Saïd',
      'P. MAS',
      'Paul dit MAS',
      'Paul e Silva',
      'Paul MAS',
    ];
    for (final debut in [
      '12 rue du',
      '3 impasse des Lilas',
      '14 avenue de',
      'Clinique',
      'Résidence',
      'Hôpital',
    ]) {
      for (final civ in civilites) {
        for (final pers in personnes) {
          final texte = 'Voir $debut $civ. $pers pour le suivi.';
          test(texte, () async {
            final m = await masque(texte);
            for (final mot in pers.split(RegExp(r'[  ]'))) {
              // Particules et « dit » : mots ordinaires, pas des identifiants.
              if (const {'de', 'la', 'van', 'von', 'ben', 'dit', 'e', 'd\''}
                  .contains(mot)) {
                continue;
              }
              final nu = mot.replaceAll('d\'', '').replaceAll('.', '');
              if (nu.length < 2) continue;
              expect(m, isNot(contains(nu)),
                  reason: '« $nu » reste en clair : $m');
            }
          });
        }
      }
    }
  });

  group('rien de ce que main masquait ne repasse en clair (additivité)', () {
    test('adresse et commune voisines', () async {
      final m = await masque('12 rue du Port, 25000 Besançon avec Paul MAS');
      expect(m, isNot(contains('Port')));
      expect(m, isNot(contains('Besançon')));
      expect(m, isNot(contains('MAS')));
    });
    test('nom voisin après l\'adresse', () async {
      final m = await masque(
          'Dossier de Claire DUPONT, 12 rue du M. Paul MAS, 25000 Besançon.');
      for (final mot in ['DUPONT', 'Claire', 'Paul', 'MAS', 'Besançon']) {
        expect(m, isNot(contains(mot)), reason: m);
      }
    });
    test('établissement puis nom voisin', () async {
      final m = await masque('Suivi par Hugo Roux à la Clinique M. Paul MAS.');
      for (final mot in ['Hugo', 'Roux', 'Paul', 'MAS']) {
        expect(m, isNot(contains(mot)), reason: m);
      }
    });
    test('la prolongation ne passe jamais à la ligne', () async {
      final texte = '12 rue du M.\nPaul MAS est venu.';
      final m = await masque(texte);
      // Même sortie que main : la ligne suivante n'est pas lue.
      expect(m.contains('\n'), isTrue);
    });
    test('civilité en minuscules : lecture de main inchangée', () async {
      await masque('il vit au 12 rue du m. paul mas.');
    });
  });

  group('état de dossier cohérent', () {
    test('le nom lu derrière la civilité est le même jeton que plus loin',
        () async {
      final dossier = Dossier();
      final r1 = await Ecluse.redact('Admis à la Clinique M. Paul MAS hier.',
          dossier: dossier);
      expect(r1.maskedText, isNot(contains('MAS')));
      final r2 = await Ecluse.redact('Paul MAS est revenu.', dossier: dossier);
      expect(r2.maskedText, isNot(contains('MAS')));
      expect(r2.maskedText, isNot(contains('Paul')));
    });
  });
}
