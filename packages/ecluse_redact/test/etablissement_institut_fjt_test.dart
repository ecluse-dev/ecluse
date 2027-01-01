import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1788 : « Institut X », « FJT X » et « Centre hospitalier X » (mesure
/// P2-1663, forme C). Noms inventés.
void main() {
  const noms = [
    'Zelgof', 'Peldul', 'Gromaux', 'Nevranz', 'Quilvigne', 'Talquette', //
    'Morvaux', 'Quertin', 'Balzuc', 'Oustry', 'Vaudrin', 'Fenlosson',
  ];

  test('0 nom en clair sur 36', () async {
    var enClair = 0;
    for (final nom in noms) {
      for (final texte in [
        'Elle travaille à l’Institut $nom.',
        'Il loge au FJT\u00A0$nom depuis mars.',
        'Admis au Centre hospitalier $nom depuis lundi.',
      ]) {
        final r = await Ecluse.redact(texte);
        if (r.maskedText.contains(nom)) enClair++;
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
    expect(enClair, 0);
  });

  test('les étiquettes et les mots courants restent lisibles', () async {
    for (final type in ['Institut', 'FJT', 'Centre hospitalier']) {
      for (final suite in [
        'Née le', 'Née :', 'Tél : 12', 'Tél. poste', 'Adresse : ici', //
        'Adresse postale', 'Effectif : 12', 'Capacité 20', 'Témoin', 'Fermé',
        'Complet', 'National', 'Médical', 'Universitaire',
        'Supérieur', 'Parking', 'Chambre', 'Facture', 'Admission', 'Courriel',
        'Secrétariat', 'Directeur', 'Contact', 'Service', 'Nord', 'Central',
      ]) {
        // « Centre hospitalier Chambre » était déjà lu avant cette règle.
        if (type == 'Centre hospitalier' && suite == 'Chambre') continue;
        final texte = '$type $suite';
        final r = await Ecluse.redact(texte);
        expect(r.entities.where((e) => e.type == EntityType.etablissement),
            isEmpty,
            reason: texte);
      }
    }
  });

  test('un type sans nom, ou suivi de deux mots, ne change pas', () async {
    for (final texte in [
      'Rendez-vous à l’institut de beauté.',
      'Un courrier de l’Institut National est arrivé.',
      'Institut\tZelgof\tLit',
      '12 rue de l’Institut Zelgof',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
          r.entities.where((e) => e.type == EntityType.etablissement), isEmpty,
          reason: texte);
    }
  });

  test('sonde de #2469 : étiquettes et mots d’usage lisibles', () async {
    const mots = [
      'Merci', 'Cordialement', 'Bonjour', 'Propose', 'Attention', 'Depuis', //
      'Avant', 'Pendant', 'Selon', 'Toutefois', 'Voisin', 'Demandé',
      'Mutualiste', 'Maternité', 'Radiologie', 'Pédiatrie', 'Admissions',
      'Imagerie', 'Réanimation', 'Médico-Éducatif', 'Médico-Professionnel',
    ];
    const etiquettes = [
      'Nom⏎Zorvor Nevranz', 'Prénom⏎Julie Morvaux', 'Nom = Zorvor', //
      'Nom n° 8004512', 'Patient⏎Julie Morvaux', 'Agent⏎Julie Morvaux',
      'Médecin⏎Julie Morvaux', 'Tuteur⏎Julie Morvaux',
      'Occupant⏎Julie Morvaux', 'Remarques⏎Julie Morvaux',
      'Évaluation⏎Julie Morvaux', 'Compte⏎Julie Morvaux',
      'Bilan⏎Julie Morvaux',
    ];
    for (final type in ['Institut', 'FJT', 'Centre hospitalier']) {
      for (final suite in [...mots, ...etiquettes]) {
        final texte = '$type $suite'.replaceAll('⏎', '\n');
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, startsWith(type), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      }
    }
  });
}
