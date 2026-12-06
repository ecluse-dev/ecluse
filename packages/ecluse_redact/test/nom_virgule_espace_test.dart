import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-398 (décision 58, mesure P2-393 § 3, tâche 2) : « NOM , Prénom » avec
/// une espace avant la virgule (ordinaire, insécable, fine) laissait le
/// patronyme en clair. Le texte n'est jamais réécrit : les positions rendues
/// restent celles du texte d'origine (règle 3). Textes synthétiques.
void main() {
  const espaces = <String, String>{
    'espace ordinaire': ' ',
    'insécable U+00A0': ' ',
    'fine insécable U+202F': ' ',
    'fine U+2009': ' ',
  };
  // (patronyme, reste du texte après la virgule)
  const formes = <(String, String)>[
    ('REYNAUD', ', Sophie arrive demain.'),
    ('MARCHAND', ', Mathilde.'),
    ('AUBRY', ', Camille, 06 12 34 56 78.'),
    ('Brunet', ', Élodie.'),
    ('Brunet', ', Élodie, 06 12 34 56 78.'),
  ];

  for (final esp in espaces.entries) {
    for (final (nom, reste) in formes) {
      final texte = '$nom${esp.value}$reste';
      test(
          'patronyme masqué (${esp.key}) : ${texte.replaceAll(RegExp('[   ]'), '␣')}',
          () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
        // Invariant 3 : le texte d'origine est restauré à l'octet près.
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  test('les positions rendues sont celles du texte d\'origine', () async {
    for (final esp in espaces.values) {
      final texte = 'Reçu MARCHAND$esp, Mathilde. Fin.';
      final debut = texte.indexOf('MARCHAND');
      final r = await Ecluse.redact(texte);
      // Une entité couvre le patronyme (avec ou sans le prénom), et chaque
      // valeur rendue est exactement le texte d'origine à ses positions.
      final couvrant = r.entities
          .where((e) => e.start <= debut && e.end >= debut + 'MARCHAND'.length);
      expect(couvrant, isNotEmpty,
          reason: r.entities
              .map((e) => '${e.type.name}[${e.start},${e.end})')
              .join(' '));
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
      expect(r.maskedText.startsWith('Reçu '), isTrue);
      expect(r.maskedText.endsWith('. Fin.'), isTrue, reason: r.maskedText);
    }
  });

  // Sonde sur #720 (2e passage) : un établissement ou une adresse qui précède
  // « NOM{espace}, Prénom » avalait le patronyme, et l'entité élargie écartait
  // le prénom avec lui. Le prénom ne part jamais en clair : même résultat que
  // `main` pour le prénom, patronyme masqué seulement s'il ne touche aucun
  // autre candidat.
  group('voisin avalant (sonde #720) : le prénom reste masqué', () {
    const devant = <String>[
      'Clinique des Lilas',
      'EHPAD Les Tilleuls',
      'CHU de Besançon',
      'Lycée Victor Hugo',
      '12 rue des Acacias',
      '25000 Besançon',
      'Mairie de Dole',
    ];
    const jonctions = <String>['\n', ' '];
    for (final d in devant) {
      for (final j in jonctions) {
        for (final esp in espaces.values) {
          for (final (nom, prenom) in const [
            ('GARDE', 'Hélène'),
            ('Brunet', 'Élodie'),
          ]) {
            final texte = '$d$j$nom$esp, $prenom.';
            test(texte.replaceAll(RegExp('[   \n]'), '␣'), () async {
              final r = await Ecluse.redact(texte);
              expect(r.maskedText, isNot(contains(prenom)),
                  reason: r.maskedText);
              expect(Ecluse.restore(r.maskedText, r.mapping), texte);
            });
          }
        }
      }
    }
  });

  test('U+200B (largeur nulle) inchangé : déjà masqué', () async {
    final r = await Ecluse.redact('REYNAUD​, Sophie arrive demain.');
    expect(r.maskedText, isNot(contains('REYNAUD')), reason: r.maskedText);
  });

  test('voisins : nom, adresse et prénom autour restent masqués', () async {
    for (final esp in espaces.values) {
      final texte = 'Mme Julie Lambert a vu GARDE$esp, Hélène à 25000 '
          'Besançon.';
      final r = await Ecluse.redact(texte);
      for (final s in ['Julie', 'Lambert', 'GARDE', 'Hélène', '25000']) {
        expect(r.maskedText, isNot(contains(s)), reason: r.maskedText);
      }
    }
  });

  group('témoins : aucun mot courant masqué à tort', () {
    const temoins = <String>[
      'CHU , Service de médecine interne.',
      'URGENT , Merci de rappeler la famille.',
      'NB , Voir le dossier du patient.',
      'Bonjour , Odette est attendue.',
      'ATTENTION , Rappel du protocole demain.',
    ];
    for (final t in temoins) {
      test(t.replaceAll(RegExp('[  ]'), '␣'), () async {
        final r = await Ecluse.redact(t);
        for (final mot in ['CHU', 'URGENT', 'NB', 'Bonjour', 'ATTENTION']) {
          if (t.startsWith(mot)) {
            expect(r.maskedText, startsWith(mot), reason: r.maskedText);
          }
        }
      });
    }
  });
}
