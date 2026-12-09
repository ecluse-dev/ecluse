import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-454 : sigles d'établissements du soin et du médico-social absents de la
/// liste (mesure P2-437 : 228 phrases sur 228 entièrement en clair, commune
/// comprise) et « Hôpital de jour ». Noms synthétiques ; communes publiques.
///
/// Règle additive : la liste ajoutée est lue par `EtablissementDetector` seul,
/// et un type ajouté qui se lit derrière un mot capitalisé (« Mme Claire Martin
/// CMP ») n'est pas lu : `NameDetector` l'absorbe comme sur `main`.
void main() {
  const sigles = [
    'HAD', 'SAVS', 'SAMSAH', 'CMP', 'CMPP', 'CAMSP', 'USLD', 'SMR', 'SSR',
    'CATTP', 'PASA', 'UHR', 'SPASAD', 'SAAD', 'CSAPA', 'CHRS', 'MECS', 'IEM',
    'EEAP', //
  ];
  const noms = [
    'Vesoul',
    'Besançon Nord',
    'Les Tilleuls',
    'de Dole',
    'Lons-le-Saunier Centre',
  ];
  const gabarits = [
    'Lieu : %s',
    'Elle est suivie par %s depuis mars.',
    'Réunion de coordination avec %s le 12 mars.',
  ];

  group('le nom entier est masqué (19 sigles × 5 noms × 3 gabarits)', () {
    for (final s in sigles) {
      for (final n in noms) {
        for (final g in gabarits) {
          final nom = '$s $n';
          final texte = g.replaceFirst('%s', nom);
          test(texte, () async {
            final r = await Ecluse.redact(texte);
            for (final mot in nom.split(' ').where((m) => m != 'de')) {
              expect(r.maskedText, isNot(contains(mot)),
                  reason: 'le mot « $mot » reste en clair');
            }
            expect(Ecluse.restore(r.maskedText, r.mapping), texte);
          });
        }
      }
    }
  });

  group('« Hôpital de jour »', () {
    for (final texte in [
      'Lieu : Hôpital de jour Vesoul',
      'Elle est suivie par l\'Hôpital de jour de Besançon depuis mars.',
      'Réunion avec Hôpital de jour Les Tilleuls le 12 mars.',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final mot in ['Vesoul', 'Besançon', 'Tilleuls']) {
          expect(r.maskedText, isNot(contains(mot)), reason: mot);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('emploi générique : le sigle seul reste lisible (témoins)', () {
    for (final s in sigles) {
      for (final g in [
        'Orientation vers le %s.',
        'Un %s est prévu. Le patient accepte.',
      ]) {
        final texte = g.replaceFirst('%s', s);
        test(texte, () async {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, texte);
        });
      }
    }
  });

  group('derrière un nom : la lecture de main est conservée (additif)', () {
    for (final s in ['CMP', 'SSR', 'SAVS', 'HAD', 'USLD']) {
      for (final texte in [
        'Voir Mme Claire Martin $s Vesoul.',
        'Voir Dr Paul $s Les Tilleuls.',
        'Voir Léa $s de Vesoul.',
        'Voir Claire DUPONT $s, 25000 Besançon.',
      ]) {
        test(texte, () async {
          final r = await Ecluse.redact(texte);
          for (final nom in ['Martin', 'Paul', 'Léa', 'DUPONT']) {
            if (texte.contains(nom)) {
              expect(r.maskedText, isNot(contains(nom)), reason: nom);
            }
          }
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        });
      }
    }
  });

  group('coût linéaire', () {
    String rep(String unite, int octets) {
      final b = StringBuffer();
      while (b.length < octets) {
        b.write(unite);
      }
      return b.toString().substring(0, octets);
    }

    const detecteur = EtablissementDetector();
    for (final unite in [
      'CMP Vesoul ',
      'Mme Claire Martin CMP ',
      'Hôpital de jour Dole\n',
      'SSR ',
    ]) {
      test('croissance linéaire de 32 à 128 Kio (${unite.trim()})', () async {
        detecteur.detect(rep(unite, 4096));
        await expectCroissanceLineaire(
          (n) => detecteur.detect(rep(unite, n)),
          n: 32 * 1024,
          raison: 'types du soin',
          essais: 2,
        );
      });
    }
  });
}
