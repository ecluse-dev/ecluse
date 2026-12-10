import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-462, reprise 1/5 (sonde sur #824) : en levant la garde de P2-454 devant
/// un mot outil (« Au », « Le », « Rendez-vous »…), la première version
/// exposait des emplois génériques que la garde protégeait « par accident » :
/// qualificatif, jour, mois, sigle d'administration ou étiquette de formulaire
/// capitalisés derrière le sigle. Ces témoins doivent rester en clair, comme
/// sur `main` ; les familles de la fiche (lieu réel derrière le sigle) restent
/// masquées. Phrases synthétiques ; chemin mesuré : `Ecluse.redact`.
void main() {
  const sigles = [
    'HAD', 'SAVS', 'SAMSAH', 'CMP', 'CMPP', 'CAMSP', 'USLD', 'SMR', 'SSR',
    'CATTP', 'PASA', 'UHR', 'SPASAD', 'SAAD', 'CSAPA', 'CHRS', 'MECS', 'IEM',
    'EEAP', //
  ];
  const outils = ['Au', 'Le', 'Rendez-vous', 'Un', 'Ce', 'Notre', 'Via'];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  void temoins(String famille, List<String> mots, String modele) {
    group('témoin : $famille', () {
      var i = 0;
      for (final mot in mots) {
        final s = sigles[i % sigles.length];
        final o = outils[i % outils.length];
        i++;
        final texte = modele
            .replaceAll('{o}', o)
            .replaceAll('{s}', s)
            .replaceAll('{m}', mot);
        test(texte, () async {
          final m = await masque(texte);
          expect(m, isNot(contains('ETABLISSEMENT')), reason: 'masqué : $m');
          expect(m, contains(mot), reason: 'mot masqué : $m');
        });
      }
    });
  }

  temoins(
    'qualificatif capitalisé',
    [
      'Adultes', 'Gériatrique', 'Pédiatrique', 'Alzheimer', 'Insertion',
      'Cardiologique', 'Psychiatrique', 'Enfants', 'Ambulatoire', 'Unité',
      'Renforcé', 'Adolescents', //
    ],
    '{o} {s} {m} reçoit le mardi.',
  );
  temoins(
    'jour ou mois',
    [
      'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche',
      'Janvier', 'Septembre',
      'Décembre', // « Mars », « Avril », « Mai » : communes, prénoms, masqués
    ],
    '{o} {s} {m}, atelier collectif.',
  );
  temoins(
    'sigle d\'administration',
    [
      'MDPH', 'ARS', 'CAF', 'CPAM', 'RQTH', 'PCH', 'AVC', 'RSA', 'IRM', 'APA',
      'AAH', //
    ],
    '{o} {s} {m} valide le dossier.',
  );

  group('témoin : étiquette de formulaire suivie de sa donnée', () {
    var i = 0;
    for (final (etiquette, donnee) in <(String, String)>[
      ('Tél', '03 84 75 12 34'),
      ('Fax', '03 84 75 12 35'),
      ('Courriel', 'secretariat@exemple.fr'),
      ('Adresse', '12 rue Pasteur'),
      ('Mail', 'accueil@exemple.fr'),
      ('Téléphone', '03 84 75 12 36'),
      ('Service', 'Pneumologie'),
      ('Lit', '4'),
      ('Chambre', '12'),
      ('Portable', '06 12 34 56 78'),
      ('Secrétariat', '03 84 75 12 37'),
      ('Date', '12/03/2026'),
    ]) {
      final s = sigles[i % sigles.length];
      final o = outils[i % outils.length];
      i++;
      final texte = '$o $s $etiquette $donnee';
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains('ETABLISSEMENT')), reason: 'masqué : $m');
        expect(m, contains(etiquette), reason: 'étiquette masquée : $m');
      });
    }
  });

  group('familles de la fiche : lieu réel derrière le mot outil', () {
    for (final (texte, lieu) in <(String, String)>[
      ('Au CMP de Lure, il va mieux.', 'Lure'),
      ('Le SAVS Vesoul reçoit le mardi.', 'Vesoul'),
      ('Rendez-vous HAD Vesoul jeudi.', 'Vesoul'),
      ('Chez SAMSAH Vesoul ce matin.', 'Vesoul'),
      ('Au CSAPA Les Tilleuls reçoit le mardi.', 'Tilleuls'),
      ('Le SSR Pédiatrique Les Capucins reçoit le mardi.', 'Capucins'),
      ('Un CMPP Gray reçoit le mardi.', 'Gray'),
      ('Au SAAD Vesoul Adultes reçoit le mardi.', 'Vesoul'),
      ('AU CMP VESOUL, mardi.', 'VESOUL'),
      ('Au CMP « Les Tilleuls » depuis mars.', 'Tilleuls'),
      ('Au HAD Vesoul depuis mars.', 'Vesoul'),
    ]) {
      test(texte.replaceAll(' ', '⍽'), () async {
        final m = await masque(texte);
        expect(m, isNot(contains(lieu)), reason: 'en clair : $m');
      });
    }
  });
}
