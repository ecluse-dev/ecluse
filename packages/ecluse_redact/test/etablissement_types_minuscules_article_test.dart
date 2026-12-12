import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-557 : un type d'établissement écrit en minuscules dans une phrase
/// (« il est allé au lycée Brindille ») masque le nom entier. Mesure P2-556 sur
/// `main` : 231 caractères de nom sur 254 en clair derrière ces types.
/// Chemin mesuré : `Ecluse.redact`, ce que reçoit le LLM. Données synthétiques,
/// aucune graine nécessaire (listes fixes).
void main() {
  // (type, article) comme P2-556.
  const types = <(String, String)>[
    ('hôpital', "à l'hôpital"),
    ('lycée', 'au lycée'),
    ('crèche', 'à la crèche'),
    ('école', "à l'école"),
    ('centre', 'au centre'),
    ('collège', 'au collège'),
    ('institut', "à l'institut"),
  ];
  // 24 noms synthétiques de 1 à 4 mots (aucun établissement réel visé).
  const noms = <String>[
    'Brindille',
    'Calanque',
    'Mirabelle',
    'Soleiade',
    'Cormoran',
    'Val Fleuri',
    'Beau Rivage',
    'Les Aubépines',
    'Clair Matin',
    'Haute Lande',
    'Terre Neuve',
    'Pré Joli',
    'Les Quatre Vents',
    'Source du Moulin',
    'Port aux Hérons',
    'Vallée des Cigales Bleues',
    'Rive Gauche du Lac Vert',
    'Chemin des Trois Chênes Anciens',
    'Domaine des Hauts Plateaux',
    'Les Courlis',
    'Croix Lumineuse',
    'Saint Aubin',
    'Mont Clair',
  ];
  const cadres = <String>[
    'Il est passé {art} {nom} jeudi.',
    'Rendez-vous {art} {nom}.',
    'Voir {type} {nom} jeudi.',
  ];

  String cadre(String g, (String, String) t, String nom) => g
      .replaceAll('{art}', t.$2)
      .replaceAll('{type}', t.$1)
      .replaceAll('{m}', nom)
      .replaceAll('{nom}', nom);

  group('le nom entier derrière un type en minuscules est masqué', () {
    for (final t in types) {
      for (final g in cadres) {
        test('${t.$1} / $g', () async {
          for (final nom in noms) {
            final texte = cadre(g, t, nom);
            final r = await Ecluse.redact(texte);
            // Chaque mot du nom disparaît de la sortie.
            for (final mot in nom.split(' ')) {
              if (mot.length < 4) continue;
              expect(r.maskedText.contains(mot), isFalse,
                  reason: 'mot de nom en clair (type ${t.$1}, cadre $g)');
            }
          }
        });
      }
    }
  });

  group('témoins sans nom : aucun masquage nouveau', () {
    // Un témoin sans nom n'identifie personne : le type seul, suivi d'un mot
    // qui désigne la catégorie ou le lieu commun, ou d'un mot en minuscules.
    const categories = <String>[
      'Ville',
      'Primaire',
      'Maternelle',
      'Elémentaire',
      'Public',
      'Publique',
      'Privé',
      'Médical',
      'Commercial',
      'Social',
      'Professionnel',
      'Hospitalier',
      'Agricole',
      'Technique',
      'Général',
      'Spécialisé',
    ];
    const suites = <String>[
      'Il est passé {art} {m} jeudi.',
      'Voir {type} {m} jeudi.',
      'Rendez-vous {art} {m}.',
    ];
    var fp = 0, n = 0;
    final vus = <String>[];
    test('types × catégories × cadres', () async {
      for (final t in types) {
        for (final m in categories) {
          for (final g in suites) {
            final texte = cadre(g, t, m);
            final r = await Ecluse.redact(texte);
            n++;
            if (r.maskedText != texte) {
              fp++;
              vus.add('${t.$1}|$m|${g.length}');
            }
          }
        }
      }
      expect(fp / n, lessThanOrEqualTo(0.10),
          reason: 'faux positifs $fp/$n : $vus');
    });

    // Contextes que `main` laisse en clair : « au centre jeudi » ou « au lycée
    // ferme » y sont déjà masqués (faux positif antérieur à P2-557, relevé
    // dans la PR), donc hors de ce témoin.
    test('le type seul, en minuscules, n\'est pas masqué', () async {
      for (final t in types) {
        for (final texte in [
          'Il est passé ${t.$2}.',
          'Elle travaille ${t.$2}, en équipe de jour.',
        ]) {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, texte, reason: 'type seul masqué');
        }
      }
    });
  });

  group('voisins : la donnée voisine reste masquée', () {
    for (final texte in [
      'Mme Camille Varenne est suivie au lycée Brindille depuis septembre.',
      'Il a rencontré Julien Marchetti à l\'hôpital Saint Aubin, 25000 Besançon.',
      'Contacter Hugo Perrin au collège Haute Lande, 70000 Vesoul.',
      'Elle a été vue au centre Mirabelle par Dr Sophie Delorme.',
      'Rendez-vous à la crèche Calanque avec Nadia Fontaine.',
      'Le dossier de Paul Garnier est parti à l\'école Les Courlis.',
    ]) {
      test(texte, () async {
        final r = (await Ecluse.redact(texte)).maskedText;
        for (final mot in [
          'Camille', 'Varenne', 'Julien', 'Marchetti', 'Hugo', 'Perrin',
          'Sophie', 'Delorme', 'Nadia', 'Fontaine', 'Paul', 'Garnier', //
          'Brindille', 'Aubin', 'Haute', 'Lande', 'Mirabelle', 'Calanque',
          'Courlis', '25000', '70000',
        ]) {
          expect(r.contains(mot), isFalse, reason: 'donnée en clair');
        }
      });
    }
  });

  test('un nom voisin collé au nom de l\'établissement reste masqué', () async {
    final r =
        (await Ecluse.redact('Il est allé au lycée Brindille Paul Garnier.'))
            .maskedText;
    expect(r.contains('Brindille'), isFalse);
    expect(r.contains('Garnier'), isFalse);
  });
}
