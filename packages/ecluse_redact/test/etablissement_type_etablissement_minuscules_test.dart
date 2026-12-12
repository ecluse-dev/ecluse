import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-585 : « établissement » écrit en minuscules suivi d'un nom propre
/// capitalisé (« à l'établissement Les Tilleuls ») masque le nom entier.
/// Défaut mesuré sur `main` : le nom restait en clair. Règle qui AJOUTE du
/// masquage (même mécanisme que P2-557). Chemin mesuré : `Ecluse.redact`, ce
/// que reçoit le LLM. Données synthétiques, listes fixes, aucune graine.
void main() {
  const noms = <String>[
    'Les Tilleuls',
    'Brindille',
    'Calanque',
    'Mirabelle',
    'Soleiade',
    'Val Fleuri',
    'Beau Rivage',
    'Les Aubépines',
    'Clair Matin',
    'Haute Lande',
    'Les Quatre Vents',
    'Source du Moulin',
    'Saint Joseph',
    'Les Courlis',
    'Mont Clair',
  ];
  const cadres = <String>[
    "Il vit à l'établissement {nom} depuis mars.",
    'Rendez-vous à la direction de cet établissement {nom}.',
    'Elle travaille à l’établissement {nom}, à Montfaucon.',
  ];

  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  group('le nom entier derrière « établissement » est masqué', () {
    for (final nom in noms) {
      for (final g in cadres) {
        final t = g.replaceAll('{nom}', nom);
        test(t, () async {
          final m = await masque(t);
          for (final mot in nom.split(' ')) {
            if (mot[0] == mot[0].toUpperCase()) {
              expect(
                  RegExp('(?<![\\wÀ-ÿ])$mot(?![\\wÀ-ÿ])').hasMatch(m), isFalse,
                  reason: 'mot en clair : $t');
            }
          }
        });
      }
    }
  });

  test('sans accent : « etablissement » est lu de la même façon', () async {
    final m = await masque("Il vit a l'etablissement Les Tilleuls.");
    expect(m, isNot(contains('Tilleuls')));
  });

  group('mots d usage : pas aggravés', () {
    for (final t in [
      "L'établissement de santé est fermé.",
      'Cet établissement public est ouvert.',
      "Dans l'établissement Public, tout est calme.",
      "Dans l'établissement Ville, tout est calme.",
      "Le chef d'établissement Hier a parlé.",
      'Un établissement fermera demain.',
      'Cet établissement est agréé.',
    ]) {
      test(t, () async {
        expect(await masque(t), t);
      });
    }
  });

  group('un nom de personne voisin reste masqué', () {
    for (final t in [
      "Mme Durand vit à l'établissement Les Tilleuls.",
      "À l'établissement Les Tilleuls, Mme Durand est arrivée.",
      "Dans l'établissement Pasteur, Mme Durand est arrivée.",
      'Jean Ferrandou, établissement Les Tilleuls, a signé.',
      "Il vit à l'établissement Calanque avec Marie Ferrandou.",
    ]) {
      test(t, () async {
        final m = await masque(t);
        expect(m, isNot(contains('Durand')));
        expect(m, isNot(contains('Ferrandou')));
        expect(m, isNot(contains('Tilleuls')));
        expect(m, isNot(contains('Pasteur')));
        expect(m, isNot(contains('Calanque')));
      });
    }
  });

  // Reprise 1 de #973 : la sonde a mesuré des faux positifs nouveaux (mots
  // d'usage capitalisés, sigles, débuts de phrase, étiquettes de formulaire,
  // civilités). Ces témoins ne contiennent aucun nom : aucune entité
  // `etablissement` ne doit être créée (sur `main` aucune ne l'est).
  group('témoins sans nom : aucun établissement créé', () {
    const usage = [
      'Scolaire', 'Bancaire', 'Thermal', 'Pénitentiaire', 'Médico-Social',
      'Sanitaire', 'Partenaire', 'Recevant du Public', 'Hospitalier',
      'Associatif', 'Concerné', 'Pilote', 'Référent', 'Spécialisé', //
      'Touristique', 'Judiciaire', 'Existant', 'Voisin', 'Actuel', 'Fermé',
      'Ouvert', 'Précédent', 'Urbain', 'Mutualiste', 'Agréé', 'Employeur',
      'Hébergeur', 'Financeur', 'Fournisseur', 'Habilité', 'Complet',
    ];
    const sigles = ['ESAT', 'ARS', 'HAS', 'CPAM', 'MDPH', 'CAF', 'IME', 'FAM'];
    const debuts = [
      'Le directeur a signé.', 'Depuis lundi il est fermé.',
      'Selon le rapport il est conforme.', 'Il est ouvert.', //
      'Dans ce cas il ferme.', 'Mme Quintard est arrivée.',
      'M. Maëlys Quintard est arrivé.', 'Dr Quintard est arrivé.',
    ];
    const etiquettes = [
      'Adresse : 12 rue des Lilas',
      'Tél : 06 12 34 56 78',
      'Courriel : contact@exemple.fr',
      'Nir 185052505612380',
      'Née le 12/03/1985',
      'Code postal 25000',
      'Contact : Anouk Ferrandou',
      'Responsable : Lisandro Vaucheret',
      'Fax 03 81 22 33 45',
      'Finess 250784121',
      'Ville Besançon',
      'Date 12/03/1985',
    ];
    final textes = <String>[
      for (final u in usage) 'Un établissement $u doit déclarer ses effectifs.',
      for (final u in sigles) "L'établissement $u a été contacté.",
      for (final u in debuts) "Dans l'établissement $u",
      for (final u in etiquettes) "Coordonnées de l'établissement $u",
      for (final u in etiquettes) 'établissement\t$u',
    ];
    for (final t in textes) {
      test(t.replaceAll('\t', ' '), () async {
        expect(await masque(t), isNot(contains('[ETABLISSEMENT_')));
      });
    }
  });

  test('un nom entre guillemets reste masqué en entier', () async {
    final m =
        await masque('Il vit à l\'établissement « Le Clos » depuis mars.');
    expect(m, isNot(contains('Clos')));
  });

  test('la restauration rend le texte d origine', () async {
    const t = "Mme Durand vit à l'établissement Les Tilleuls depuis mars.";
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });
}
