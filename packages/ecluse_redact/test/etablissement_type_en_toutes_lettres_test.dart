import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-482 (mesure P2-478, décision 92) : un établissement nommé SANS sigle,
/// dont le type est écrit en minuscules après un article (« le foyer Les
/// Tilleuls », « la clinique des Cerisiers »), ou en formes longues (« Maison
/// d'Accueil Spécialisée », « Établissement et Service d'Aide par le Travail »),
/// laissait son nom en clair : 210 textes sur 210 en minuscules, 60 sur 60 pour
/// MAS et ESAT en toutes lettres (corpus de #837, graine 42).
///
/// Chemin mesuré : `Ecluse.redact` puis `restore` (ce que reçoit le LLM).
/// Noms et personnes synthétiques. Règle additive (décision 94) : le résultat
/// final ne démasque aucun caractère que `main` masquait.
void main() {
  const types = [
    'foyer',
    'foyer de vie',
    "maison d'accueil spécialisée",
    'maison d’accueil spécialisée',
    'institut médico-éducatif',
    "établissement et service d'aide par le travail",
    'clinique',
    'résidence',
    "Maison d'Accueil Spécialisée",
    "Maison d'accueil spécialisée",
    "Établissement et Service d'Aide par le Travail",
    "Établissement et service d'aide par le travail",
    'Foyer de vie',
  ];
  const noms = [
    ('Les Tilleuls', 'Tilleuls'),
    ('des Cerisiers', 'Cerisiers'),
    ('La Source', 'Source'),
    ('Les Hirondelles', 'Hirondelles'),
  ];
  const gabarits = [
    'Elle est accueillie dans le %s.',
    'Lieu : %s',
    'Réunion de synthèse à la %s le 12 mars.',
  ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('le mot distinctif du nom est masqué', () {
    for (final t in types) {
      for (final (nom, mot) in noms) {
        for (final g in gabarits) {
          final texte = g.replaceFirst('%s', '$t $nom');
          test(texte, () async {
            final m = await masque(texte);
            expect(m, isNot(contains(mot)), reason: m);
          });
        }
      }
    }
  });

  // Mesuré sur `main` : « le foyer fiscal », « la résidence principale », « la
  // clinique vétérinaire » sont DÉJÀ masqués par `Ecluse.redact` (un autre
  // lecteur lit le type seul : constat de #837, « type seul »). La lecture
  // ajoutée par P2-482 n'y ajoute rien : le type en minuscules n'est lu que
  // suivi d'un nom propre capitalisé.
  group('emplois génériques : la lecture ajoutée ne lit rien', () {
    for (final texte in [
      'Le foyer fiscal est déclaré.',
      'La résidence principale est vendue.',
      'La clinique vétérinaire ferme le lundi.',
      "Une maison d'accueil est ouverte.",
      'Il rentre au foyer après la sortie de l’hôpital.',
      "Le foyer d'accueil médicalisé est complet.",
      'Il vit dans une résidence secondaire.',
      'Le foyer Fiscal est déclaré.',
      'La résidence Principale est vendue.',
    ]) {
      test(texte, () {
        expect(const EtablissementDetector(lectureAjoutee: true).detect(texte),
            isEmpty);
      });
    }
  });

  group('dans une voie : l’adresse garde la main', () {
    for (final texte in [
      '12 rue de la clinique Pasteur, Vesoul',
      '5 impasse du foyer Les Tilleuls',
      '3 avenue de la résidence Les Glycines',
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains('[ETABLISSEMENT_')), reason: m);
      });
    }
  });

  group('noms voisins : le nom de personne reste masqué', () {
    for (final texte in [
      'Mme Claire Martin, foyer Les Tilleuls, Vesoul',
      'Paul Morel est accueilli dans la clinique des Cerisiers.',
      "Dr Paul Durand, maison d'accueil spécialisée Les Hirondelles",
      "M. Louis Perrin travaille dans l'établissement et service d'aide par le travail Les Cerisiers.",
      'Mme Rose Lambert, résidence La Source, née le 12/03/1950',
      'foyer Les Tilleuls Paul Morel',
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        for (final mot in [
          'Claire', 'Martin', 'Morel', 'Durand', 'Perrin', 'Lambert', //
          'Tilleuls', 'Cerisiers', 'Hirondelles',
        ]) {
          expect(m, isNot(contains(mot)), reason: '$mot dans $m');
        }
        expect(m, contains('[NOM_'), reason: m);
      });
    }
  });

  group('additif : tout caractère masqué par la lecture de main le reste', () {
    for (final texte in [
      'Mme Claire Martin, foyer Les Tilleuls, Vesoul',
      'Foyer Les Tilleuls, Paul Morel',
      'Le CMP Vesoul et la clinique des Cerisiers, M. Louis Perrin',
      '12 rue du Centre Hospitalier, Mme Anne Roux',
    ]) {
      test(texte, () async {
        final avant = const EtablissementDetector().detect(texte);
        final r = await Ecluse.redact(texte);
        final masques = List<bool>.filled(texte.length, false);
        for (final e in r.entities) {
          for (var i = e.start; i < e.end; i++) {
            masques[i] = true;
          }
        }
        for (final e in avant) {
          for (var i = e.start; i < e.end; i++) {
            expect(masques[i], isTrue, reason: 'position $i démasquée');
          }
        }
      });
    }
  });
}
