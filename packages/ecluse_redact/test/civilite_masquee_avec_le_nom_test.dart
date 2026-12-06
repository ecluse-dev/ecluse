import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-343 (décision du 30 novembre, point 24, qui revient sur P2-145) : la
/// civilité de genre est masquée **avec** le nom ; les titres professionnels
/// restent **en clair**, hors du masque. Le genre est un indice de
/// ré-identification ; la profession, elle, est un choix du mainteneur
/// (précision de 12 h 33), mesuré et écrit dans `LIMITES.md`.
void main() {
  const civilites = [
    'M.',
    'Mme',
    'Mlle',
    'Monsieur',
    'Madame',
    'Mademoiselle',
  ];
  const titres = [
    'Dr',
    'Dr.',
    'Pr',
    'Pr.',
    'Me',
    'Mgr',
    'Docteur',
    'Professeur',
  ];

  for (final c in civilites) {
    test('civilité « $c » masquée avec le nom', () async {
      final texte = 'Rendez-vous avec $c Julien Chevrier demain.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('Rendez-vous avec [NOM_1] demain.'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
      expect(r.mapping['[NOM_1]'], equals('$c Julien Chevrier'));
    });

    test('civilité « $c » masquée avec un nom seul', () async {
      final texte = 'Merci de rappeler $c Chevrier.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('Merci de rappeler [NOM_1].'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });
  }

  for (final t in titres) {
    test('titre professionnel « $t » en clair, nom masqué', () async {
      final texte = 'Rendez-vous avec $t Julien Chevrier demain.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('Rendez-vous avec $t [NOM_1] demain.'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });
  }

  group('en minuscules', () {
    test('« m. julien chevrier » : civilité masquée avec le nom', () async {
      const texte = 'rdv avec m. julien chevrier demain';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('rdv avec [NOM_1] demain'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });

    test('« mme chevrier » : civilité masquée avec le nom', () async {
      const texte = 'rdv avec mme chevrier demain';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('rdv avec [NOM_1] demain'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });

    test('« dr julien chevrier » : titre en clair, nom masqué', () async {
      const texte = 'rdv avec dr julien chevrier demain';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('rdv avec dr [NOM_1] demain'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });
  });

  group('une même personne, un seul jeton', () {
    // P2-400 : même personne, même numéro ; l'écriture distincte reçoit une
    // variante, la restauration est exacte.
    test('« M. Julien Chevrier » puis « Chevrier » : même numéro', () async {
      const texte = 'M. Julien Chevrier est venu. Chevrier repart.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('[NOM_1] est venu. [NOM_1.2] repart.'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });

    test('un couple reste deux personnes', () async {
      const texte = 'M. Chevrier et Mme Chevrier sont venus.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, equals('[NOM_1] et [NOM_2] sont venus.'),
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });

    test('casse différente, même personne, même numéro', () async {
      const texte = 'M. Antoine Lacombe. Plus tard : m. antoine lacombe.';
      final r = await Ecluse.redact(texte);
      // Une écriture par jeton (P2-400) : deux jetons, un seul numéro.
      expect(r.mapping.length, equals(2), reason: r.maskedText);
      expect(r.mapping.jetons.every((j) => j.startsWith('[NOM_1')), isTrue,
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), equals(texte));
    });
  });

  _communesAvecCiviliteDansLeNom();

  test('une civilité sans nom reste en clair', () async {
    const texte = 'Madame, Monsieur, bonjour.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, equals(texte));
  });
}

/// P2-343 : la civilité absorbée dans le masque ne doit jamais écraser une
/// adresse. « Madame » dans « BOURG-MADAME » (commune des Pyrénées-Orientales)
/// n'est pas une civilité : mesuré par le balayage des communes du tableau de
/// bord (`corpus_cedex_balayage_sans_majuscules`), le nom absorbé « MADAME⏎MERCI
/// DE VOTRE » faisait perdre l'adresse entière, « 66930 BOURG- » restait en clair.
void _communesAvecCiviliteDansLeNom() {
  group('commune dont le nom contient une civilité', () {
    const textes = [
      'COURRIER À ADRESSER À :\n66930 BOURG-MADAME\nMERCI DE VOTRE RETOUR.',
      'COURRIER À ADRESSER À :\n66426 BOURG-MADAME\nMERCI DE VOTRE RETOUR.',
      'Courrier à adresser à :\n66930 Bourg-Madame\nMerci de votre retour.',
    ];
    for (final t in textes) {
      test('adresse masquée en entier : ${t.replaceAll('\n', '⏎')}', () async {
        final r = await Ecluse.redact(t);
        expect(r.maskedText, isNot(contains('669')), reason: r.maskedText);
        expect(r.maskedText.toLowerCase(), isNot(contains('bourg')),
            reason: r.maskedText);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
      });
    }
  });
}
