import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-300 (décision du 26 novembre, point 1) : garde `iban_g45` de P2-272. Un
/// IBAN de forme française à clé fausse, écrit avec des séparateurs, n'est
/// masqué par `IbanCleInvalideDetector` que s'il est groupé comme un IBAN : 4-4-4-4-4-4-3,
/// RIB 4-5-5-11-2 ou 4-5-5-5-5-3. Sans séparateur, ou en paires derrière
/// « FR » + séparateur (P2-277), rien ne change. Pourquoi : « FR » + 25
/// caractères en groupes de trois, c'est surtout un code de pièce (10 des 14
/// masquages à tort du témoin durci de P2-268) ; le coût mesuré est de 40 IBAN
/// sur 40 de la sonde écrits ainsi, d'où l'avertissement de `Ecluse.redact`
/// (testé dans `ecluse_redact`). Les identifiants sont synthétiques, clé fausse.
void main() {
  const detecteur = IbanCleInvalideDetector();
  // Un même corps de 27 caractères, clé fausse, écrit de cinq façons.
  const quatre = 'FR24 2714 2872 6996 4N17 7449 410';
  const compact = 'FR242714287269964N177449410';
  const rib = 'FR24 27142 87269 964N1774494 10';
  const cinq = 'FR24 27142 87269 964N1 77449 410';
  const trois = 'FR2 427 142 872 699 64N 177 449 410';
  // Forme d'un IBAN imprimé regroupé par trois après « FR » + clé (P2-672).
  const troisApresCle = 'FR24 271 428 726 996 4N1 774 494 10';
  // Un groupement qui n'est ni usuel ni « par trois » : reste écarté (garde).
  const inhabituel = 'FR24 27 1428 7269 964N 1774 49410';
  const paires = 'FR 24 27 14 28 72 69 96 4N 17 74 49 41 0';

  List<DetectedEntity> detecte(String iban) =>
      detecteur.detect("L'IBAN $iban a été refusé.");

  test('groupes usuels, compact, paires : masqués en entier à 0,3', () {
    for (final iban in [quatre, compact, rib, cinq, paires]) {
      final e = detecte(iban);
      expect(e, hasLength(1), reason: iban);
      expect(e.single.confidence, 0.3, reason: iban);
      expect(e.single.value, iban, reason: iban);
    }
  });

  test('groupes de trois : masqués en entier à 0,3 (P2-672)', () {
    for (final iban in [trois, troisApresCle]) {
      final e = detecte(iban);
      expect(e, hasLength(1), reason: iban);
      expect(e.single.confidence, 0.3, reason: iban);
      expect(e.single.value, iban, reason: iban);
    }
  });

  test('autres séparateurs, mêmes groupes de trois : masqués en entier', () {
    // (« FR2 » + séparateur autre que l'espace n'est pas un candidat, avant
    // comme après P2-672 : seule la forme « FRkk » est vérifiée ici.)
    for (final sep in ['-', '.', '/']) {
      final e = detecte(troisApresCle.replaceAll(' ', sep));
      expect(e, hasLength(1), reason: sep);
    }
  });

  test('groupement inhabituel : non masqué (garde iban_g45)', () {
    expect(detecte(inhabituel), isEmpty);
  });

  test(
      'ecartes : le groupement inhabituel est rendu, avec ses bornes, pas la '
      'valeur', () {
    final texte = "L'IBAN $inhabituel a été refusé.";
    final e = detecteur.ecartes(texte);
    expect(e, hasLength(1));
    expect(e.single.start, texte.indexOf(inhabituel));
    expect(e.single.end, texte.indexOf(inhabituel) + inhabituel.length);
    expect(detecteur.ecartes("L'IBAN $quatre a été refusé."), isEmpty);
    expect(detecteur.ecartes("L'IBAN $compact a été refusé."), isEmpty);
    expect(detecteur.ecartes("L'IBAN $trois a été refusé."), isEmpty);
  });

  group('P2-672, reprise : ce qui suit le dernier groupe de deux caractères',
      () {
    const iban = 'FR11 526 018 159 083 016 613 186 09';

    test('un téléphone collé derrière est rattaché à l\'IBAN', () {
      for (final suite in [
        ' 06 28 80 80 74',
        '\n06 28 80 80 74',
        '\u00A006.28.80.80.74',
        '-06-28-80-80-74',
        ' 03 1958',
      ]) {
        final e = detecteur.detect('$iban$suite');
        expect(e, hasLength(1), reason: suite);
        expect(e.single.start, 0, reason: suite);
        expect(e.single.end, iban.length + suite.length, reason: suite);
      }
    });

    test('un code postal derrière : laissé à l\'adresse', () {
      for (final suite in ['\n25000 Besançon', ' 25000 Besançon']) {
        final e = detecteur.detect('$iban$suite');
        expect(e.single.end, iban.length, reason: suite);
      }
    });

    test('un mot derrière : l\'IBAN reste sur ses 27 caractères', () {
      for (final suite in [' à vérifier', ' (compte joint)', ' Gaston', '']) {
        final e = detecteur.detect('$iban$suite');
        expect(e.single.end, iban.length, reason: suite);
      }
    });

    test('un numéro de voie derrière : écarté et signalé, jamais masqué', () {
      for (final voie in ['rue des Lilas', 'bis avenue Foch', 'Boulevard X']) {
        final texte = 'Dossier FR41 297 701 743 624 873 402 952 25 $voie';
        expect(detecteur.detect(texte.substring(8)), isEmpty, reason: voie);
        final e = detecteur.ecartes(texte);
        expect(e, hasLength(1), reason: voie);
        expect(e.single.start, 8, reason: voie);
        expect(e.single.end, texte.indexOf(' $voie'), reason: voie);
      }
    });

    test('une fin de trois caractères n\'absorbe rien', () {
      const trois3 = 'FR1 152 601 815 908 301 661 318 609';
      final e = detecteur.detect('$trois3\n12 rue Pasteur');
      expect(e, hasLength(1));
      expect(e.single.end, trois3.length);
    });

    test('forme « FR » + 1 chiffre : candidat sur le texte d\'origine', () {
      const trois3 = 'FR1 152 601 815 908 301 661 318 609';
      expect(detecteur.detect('$trois3 12 rue Pasteur').single.value, trois3);
      expect(detecteur.detect('Réf. $trois3.').single.value, trois3);
    });
  });
}
