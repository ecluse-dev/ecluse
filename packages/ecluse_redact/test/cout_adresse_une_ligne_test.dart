import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// Coût linéaire de `AdresseDetector` sur un texte d'UNE SEULE ligne (P2-373).
///
/// Pourquoi une seule ligne : la vue de détection recolle les fins de ligne qui
/// suivent un chiffre (« CEDEX 9⏎70000 » → « CEDEX 9 70000 »), si bien que le
/// détecteur lit en pratique une liste d'adresses sur une ligne. Six recherches
/// de saut de ligne (`lastIndexOf` / `indexOf`) remontaient alors jusqu'au
/// début du texte à chaque adresse : 40 000 lignes en 122 s (P2-364, exposant
/// ≈ 1,9). Chaque motif ci-dessous atteint l'une de ces recherches ; tous sont
/// des textes synthétiques répétés. Le détecteur est lu seul (pas
/// `Ecluse.redact`) : c'est lui qui portait la croissance (P2-364).
void main() {
  const detecteur = AdresseDetector();

  // Tailles propres à chaque motif (P2-1892) : celles des motifs lents sont
  // réduites, le grand essai restant au-dessus de 1 s.
  for (final (nom, motif, taille) in [
    ('commune au plafond (_communeAuPlafond)', '70000 VESOUL CEDEX 9', 420),
    (
      'commune qui est un mot de voie (_debutDepuisCodePostal)',
      '21320 CHEMIN D AISEY',
      320
    ),
    (
      'code postal puis voie (_debutDepuisCodePostal)',
      '12 rue des Lilas 70000 Vesoul',
      1250
    ),
    (
      'civilité derrière le code postal (_finNomEn)',
      '70000 Dr Jean Dupont',
      360
    ),
    (
      'liaison « en » dans la commune (_finNomEn)',
      '70000 Montfaucon-en Marie',
      420
    ),
    ('liaison « sur » (_entitesVoisines)', '70000 Montfaucon sur', 1250),
    ('commune de forme seule (_entitesVoisines)', '54321 Montfaucon', 1250),
    (
      'nom voisin avant la voie (_entitesVoisines)',
      '70000 Vesoul Jean Dupont 12 rue de la Paix',
      1250
    ),
  ]) {
    test('une seule ligne, coût linéaire : $nom', () async {
      await expectCroissanceLineaire((k) async {
        detecteur.detect(List.filled(k, motif).join(' '));
      }, n: taille, raison: nom);
    });
  }

  // `_contexteAdresse` lit la ligne d'avant un code postal seul : il n'est
  // atteint qu'avec des sauts de ligne. Chaque ligne n'est lue que pour
  // l'appel de la ligne qui la suit (coût total linéaire) ; ce test garde cette
  // propriété avec une ligne d'avant longue et sans chiffre, le pire cas.
  test('lignes longues sans chiffre devant un code postal seul : linéaire',
      () async {
    final longue = List.filled(40, 'Suivi du dossier en cours').join(' ');
    await expectCroissanceLineaire((k) async {
      detecteur.detect(List.filled(k, '$longue\n54321\nMontfaucon').join('\n'));
    }, n: 400, raison: "ligne d'avant longue");
  });
}
