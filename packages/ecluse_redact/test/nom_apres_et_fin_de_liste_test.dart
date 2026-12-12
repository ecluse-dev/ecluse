import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Dernier nom d'une liste après « et » ou « ou » (P2-575). Sur `main`,
/// « avec Mme Brisemotte et Ferrandou » laissait « Ferrandou » en clair : le
/// contexte de personne ne couvrait que le premier nom de la liste. Règle de
/// structure : un mot capitalisé qui suit « et » ou « ou » juste après un nom
/// DÉJÀ masqué est masqué à son tour.
///
/// Noms inventés ou génériques, aucune donnée réelle. Chemin : `Ecluse.redact`.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  // Noms synthétiques, volontairement absents des référentiels.
  const derniers = [
    'Ferrandou', 'Zorglub', 'Quenelle', 'Brisemontier', 'Tarabiscot',
    'Lampourde', 'Gringalet', 'Pestouille', 'Fricotin', 'Bardanou', //
  ];
  const gabarits = <String>[
    'Entretien avec Mme Brisemotte et %s ce matin.',
    'Rendez-vous avec M. Dupond ou %s demain.',
  ];

  group('le dernier nom de la liste est masqué (20 témoins)', () {
    for (final g in gabarits) {
      for (final nom in derniers) {
        test(g.replaceAll('%s', nom), () async {
          final m = await masque(g.replaceAll('%s', nom));
          expect(m, isNot(contains(nom)), reason: m);
        });
      }
    }
  });

  group('listes plus longues et noms à plusieurs mots', () {
    test('trois noms', () async {
      final m = await masque(
          'Rendez-vous avec Mme Brisemotte, M. Quenelle et Ferrandou demain.');
      expect(m, isNot(contains('Ferrandou')));
      expect(m, isNot(contains('Quenelle')));
    });
    test('chaîne « et … et »', () async {
      final m = await masque('Elle est venue avec Zorglub et Ferrandou et '
          'Tarabiscot.');
      for (final n in ['Zorglub', 'Ferrandou', 'Tarabiscot']) {
        expect(m, isNot(contains(n)), reason: m);
      }
    });
    test('dernier nom à deux mots', () async {
      final m = await masque('Entretien avec Mme Brisemotte et Zorglub '
          'Quenelle ce matin.');
      expect(m, isNot(contains('Zorglub')));
      expect(m, isNot(contains('Quenelle')));
    });
    test('« ou »', () async {
      final m = await masque('Elle est venue avec Zorglub ou Ferrandou.');
      expect(m, isNot(contains('Ferrandou')));
    });
  });

  group('ce que la règle ne masque pas', () {
    const nonNoms = [
      'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche',
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin', 'Juillet', //
      'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre', 'Paris', 'SAMU',
    ];
    for (final mot in nonNoms) {
      test('jour, mois, commune, sigle : $mot', () async {
        final m = await masque('Entretien avec Mme Brisemotte et $mot.');
        expect(m, contains(mot), reason: m);
      });
    }
    test('fête du calendrier : « Noël et Pâques » (garde de couverture)',
        () async {
      const t = 'COURRIER À ADRESSER À :\n60608 VILLERS LE SEC ENTRE NOËL ET '
          'PÂQUES\nMERCI DE VOTRE RETOUR.';
      NameDetector.regleListeActive = false;
      final main = await masque(t);
      NameDetector.regleListeActive = true;
      expect(await masque(t), main);
      final c = await masque('Rendez-vous avec Mme Brisemotte et Pâques.');
      expect(c, contains('Pâques'), reason: c);
    });
    test('civilité : le nom qui suit reste couvert par la règle des civilités',
        () async {
      final m = await masque('Entretien avec Mme Brisemotte et Mme Durand.');
      expect(m, isNot(contains('Durand')));
    });
  });

  group('budget de faux positifs : témoins sans nom masqué avant « et »', () {
    // Aucun nom masqué avant le lien : la règle ne doit rien ajouter. Mesure :
    // au plus 10 % de témoins qui gagnent un [NOM.
    const sansNom = [
      'La prise en charge et Lundi sont notés.',
      'Le suivi et Mars sont prévus.',
      'Le dossier ou Septembre est clos.',
      'Les soins et Tendresse du personnel.',
      'Le repas et Patience ont été évoqués.',
      'Le bilan et Vendredi restent à planifier.',
      'La visite et Dimanche sont maintenus.',
      'Les ateliers et Décembre sont complets.',
      'Le transport ou Mercredi est annulé.',
      'Le calme et Mai sont revenus.',
    ];
    test('au plus 10 % de faux positifs nouveaux', () async {
      var nouveaux = 0;
      for (final t in sansNom) {
        NameDetector.regleListeActive = false;
        final main = (await Ecluse.redact(t)).maskedText;
        NameDetector.regleListeActive = true;
        final tete = (await Ecluse.redact(t)).maskedText;
        if (tete != main) nouveaux++;
      }
      expect(nouveaux / sansNom.length, lessThanOrEqualTo(0.10));
    });
  });

  group('additivité du résultat final', () {
    Future<List<bool>> couverture(String texte) async {
      final r = await Ecluse.redact(texte);
      final c = List<bool>.filled(texte.length, false);
      for (final e in r.entities) {
        for (var i = e.start; i < e.end && i < c.length; i++) {
          c[i] = true;
        }
      }
      return c;
    }

    test('aucun caractère masqué sur main ne passe en clair', () async {
      const debuts = [
        'Reçue avec Mme Brisemotte',
        'Reçue avec Zorglub',
        'Mme Dubois, Zorglub',
        'Dossier de Quenelle',
        'Étaient présents Brisemotte',
      ];
      const fins = [
        'Ferrandou', 'Lundi', 'Zorglub Quenelle', 'Paris', 'SAMU', 'Mme Roux',
        'Dr Martin', 'ferrandou', 'Jean-Pierre', //
      ];
      const suites = [
        '',
        ' au 12 rue des Lilas 25000 Besançon',
        ' (CMP Vesoul)',
        ', née le 04/11/1948',
      ];
      final defauts = <String>[];
      for (final d in debuts) {
        for (final lien in ['et', 'ou']) {
          for (final f in fins) {
            for (final s in suites) {
              final t = '$d $lien $f$s.';
              NameDetector.regleListeActive = false;
              final List<bool> main;
              try {
                main = await couverture(t);
              } catch (_) {
                continue;
              } finally {
                NameDetector.regleListeActive = true;
              }
              final tete = await couverture(t);
              for (var i = 0; i < t.length; i++) {
                if (main[i] && !tete[i]) {
                  defauts.add('$i');
                  break;
                }
              }
            }
          }
        }
      }
      expect(defauts, isEmpty);
    });
  });
}
