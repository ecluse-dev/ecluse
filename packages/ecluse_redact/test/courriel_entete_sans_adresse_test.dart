import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1309 : « De : ZAVRILLEC Ouandrine », en-tête de courriel sans adresse.
/// Noms et prénoms inventés (graine 1309), textes synthétiques ; chemin mesuré :
/// `Ecluse.redact`.
void main() {
  const syllabes = [
    'quor', 'vau', 'zel', 'tig', 'ouan', 'bre', 'dak', 'lim', //
    'gof', 'nar', 'vel', 'dri', 'pel', 'zav', 'rill',
  ];
  const etiquettes = ['De', 'À', 'Cc', 'Cci', 'From', 'To', 'Destinataire'];

  String mot(Random r, int n) {
    final s =
        List.generate(n, (_) => syllabes[r.nextInt(syllabes.length)]).join();
    return s[0].toUpperCase() + s.substring(1);
  }

  test('200 en-têtes à noms hors listes : aucun nom en clair', () async {
    final r = Random(1309);
    final enClair = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = mot(r, 3);
      final prenom = mot(r, 2);
      final autre = mot(r, 3);
      final cite = i % 3 == 0 ? '> ' : '';
      final etiquette = etiquettes[i % etiquettes.length];
      final personne = switch (i % 3) {
        0 => '${nom.toUpperCase()} $prenom',
        1 => '$prenom $nom',
        _ => '$prenom ${nom.toUpperCase()}',
      };
      final suite = i % 5 == 0 ? '; ${autre.toUpperCase()} $prenom' : '';
      final texte = '$cite$etiquette : $personne$suite\nObjet : réunion\n';
      final masque = (await Ecluse.redact(texte)).maskedText.toLowerCase();
      if (masque.contains(nom.toLowerCase()) ||
          masque.contains(prenom.toLowerCase()) ||
          (suite.isNotEmpty && masque.contains(autre.toLowerCase()))) {
        enClair.add('cas $i');
      }
    }
    expect(enClair, isEmpty);
  });

  test('200 en-têtes de service : 5 % masqués en plus au plus', () async {
    const services = [
      'Équipe de nuit', 'Secrétariat Médical', 'Secrétariat médical', //
      'Direction Générale', 'Service Social', 'Pharmacie Centrale',
      'Ressources Humaines', 'Équipe Mobile', 'Accueil Principal',
      'Bureau Infirmier', 'Conseil Départemental', 'Cellule Qualité',
      'Pôle Gériatrie', 'Tous Personnels', 'Cadre Supérieur',
      'Médecin Coordonnateur', 'Unité Protégée', 'Astreinte Technique',
      'Comité Social', 'Lingerie Restauration', 'CHU Besançon',
      'CCAS Belfort', 'EHPAD Les Tilleuls', 'IDE Jour',
      'MDPH Doubs', 'Admissions Clinique', 'Accueil Standard',
      'Groupe Qualité', 'Veilleurs Nuit', 'Kinés Ergos',
      'Direction Soins', 'La Direction', 'Les Familles', //
      'Infirmerie Étage', 'Hôpital Nord', 'Mission Handicap',
      'Info Équipe', 'Liste Diffusion', 'Planning Été', 'Médecine Travail',
    ];
    // Déjà masqués par `main` avant cette règle (mesuré à `38df3d37`).
    const dejaMasques = {
      'Tous Personnels', 'Kinés Ergos', 'Médecin Coordonnateur',
      'Info Équipe', //
      'Astreinte Technique', 'MDPH Doubs', 'Planning Été', 'Pharmacie Centrale',
      'Lingerie Restauration', 'Infirmerie Étage', 'Cadre Supérieur',
      'CCAS Belfort', 'Veilleurs Nuit', 'Mission Handicap',
    };
    final masques = <String>[];
    for (var i = 0; i < 200; i++) {
      final service = services[i % services.length];
      final texte =
          '${etiquettes[i % etiquettes.length]} : $service\nObjet : réunion\n';
      final rendu = await Ecluse.redact(texte);
      if (!dejaMasques.contains(service) &&
          rendu.entities.any((e) => e.type == EntityType.nom)) {
        masques.add(service);
      }
    }
    expect(masques.length, lessThanOrEqualTo(10), reason: '$masques');
  });

  test('le patronyme en capitales est repris plus loin', () async {
    final r = await Ecluse.redact(
      'De : ZAVRILLEC Ouandrine\nBonjour, Zavrillec confirme.\n',
    );
    expect(r.maskedText.toLowerCase(), isNot(contains('zavrillec')));
  });

  test('restauration exacte', () async {
    const texte = '> De : ZAVRILLEC Ouandrine\n> À : Zelgof Narvel; '
        'DAKLIM Pelvau\n';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('ZAVRILLEC')));
    expect(r.maskedText, isNot(contains('DAKLIM')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  // Rien ne doit être pris pour un nom : pas d'étiquette, ou une valeur qui
  // n'en est pas une.
  for (final texte in [
    'De : Lundi Matin\n',
    'De : Besançon Planoise\n',
    'Sortie de : Quorvaux Zelgof prévue\n',
    'À : Noter Absolument\n',
  ]) {
    test('pas un correspondant : ${texte.trim()}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
    });
  }
}
