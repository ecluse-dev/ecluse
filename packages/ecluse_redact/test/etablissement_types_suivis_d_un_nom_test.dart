import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1685 : « Institut », « Pavillon », « FJT » et « Centre hospitalier »
/// suivis d'un nom (mesure P2-1663). Noms inventés.
void main() {
  test('le nom ne part plus en clair', () async {
    for (final (texte, nom) in [
      ('Admis au Pavillon Peldul depuis lundi.', 'Peldul'),
      ('Admis au pavillon Peldul depuis lundi.', 'Peldul'),
      ('Elle travaille à l’Institut Gromaux.', 'Gromaux'),
      ('Elle travaille au FJT Le Clos Joli à Blois.', 'Clos Joli'),
      ('Retour du Centre hospitalier Nevranz ce soir.', 'Nevranz'),
      ('Admis au Centre hospitalier Les Coquelicots.', 'Coquelicots'),
      ('Admis au Pavillon La Pinède depuis lundi.', 'Pinède'),
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
  });

  test('les emplois ordinaires restent lisibles', () async {
    for (final texte in [
      'Rendez-vous à l’institut de beauté.',
      'Un séjour au pavillon de chasse.',
      'Admis au Pavillon Central depuis lundi.',
      'Admis au Pavillon B depuis lundi.',
      'Admis au Pavillon Nord depuis lundi.',
      'Un courrier de l’Institut National est arrivé.',
      'Un courrier de l’Institut Médical est arrivé.',
      'Il suit les cours de l’Institut Supérieur.',
      'Retour du Centre hospitalier Universitaire ce soir.',
      'Le Pavillon Les Résidents est fermé.',
      'Le FJT Adultes ouvre lundi.',
      '12 rue du Pavillon Peldul.',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
          r.entities.where((e) => e.type == EntityType.etablissement), isEmpty,
          reason: texte);
    }
  });

  test('renvoi du pilote : mot courant, mois, étiquette', () async {
    for (final texte in [
      'Pavillon Effectif : 12',
      'Pavillon Régime : mixé',
      'Pavillon Capacité : 20',
      'Pavillon Visite : 14 h',
      'Pavillon Chambre : 12',
      'Pavillon\tChambre\tLit',
      'Service\tPavillon\tChambre 4',
      for (final mot in const [
        'Témoin', 'Administratif', 'Hospitalisation', 'Fermé', 'Complet', //
        'Protégé',
      ])
        'Le Pavillon $mot est fermé.',
      for (final mot in const [
        'Facture', 'Intercommunal', 'Fermé', 'Complet', 'Admission', //
        'Transfert', 'Retour',
      ])
        'Centre hospitalier $mot',
      'Pavillon Mars 2026',
      'Pavillon Chambre Lit',
      'Liste : Pavillon Chambre Nom Prénom',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    }
  });

  test('sonde de #2389 : étiquette de rôle, verbe, qualificatif, service',
      () async {
    for (final texte in [
      for (final role in const [
        'Médecin traitant',
        'Médecin coordonnateur',
        'Cadre de santé',
        'Chef de pôle',
      ]) ...[
        'Centre hospitalier $role',
        'Pavillon $role',
      ],
      'Le Pavillon Reste ouvert.',
      'Le Pavillon Sera repeint.',
      'L’Institut Propose une formation.',
      'Le pavillon Ouvre à huit heures.',
      'Le Centre hospitalier Annonce la date.',
      for (final mot in const [
        'Gauche', 'Droit', 'Annexe', 'Calme', 'Admissions', //
        'Maternité', 'Chirurgie', 'Médecine', 'Toussaint',
      ])
        'Le Pavillon $mot est fermé.',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
          r.entities.where((e) => e.type == EntityType.etablissement), isEmpty,
          reason: texte);
    }
  });
}
