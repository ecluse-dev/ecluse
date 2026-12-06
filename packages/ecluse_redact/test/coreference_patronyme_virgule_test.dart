import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// P2-416 (décision 68) : « NOM, Prénom » dont le patronyme est rendu seul
/// (« MAS » puis « Pierre ») ne doit plus être relié à une autre personne du
/// même patronyme déjà vue (« Claire MAS »). Avant, « MAS » rejoignait
/// `[NOM_1]` par inclusion de segments (`[NOM_1.2]`) : la restauration était
/// exacte, mais le LLM lisait une seule personne. Textes synthétiques.
///
/// Chemin testé : `Ecluse.redact` (moteur complet), puis `Ecluse.restore`.

/// Numéro de base (`[NOM_2.3]` donne 2) du jeton de la première entité `nom`
/// dont la valeur est [valeur].
String _base(RedactResult r, String valeur) {
  final e = r.entities.firstWhere(
      (e) => e.type == EntityType.nom && e.value == valeur,
      orElse: () => throw StateError('entité absente : $valeur'));
  final jeton = r.mapping.entrees.firstWhere((t) => t.$2 == e.value).$1;
  return RegExp(r'\[NOM_(\d+)').firstMatch(jeton)![1]!;
}

void main() {
  // (texte, mention A, mention B, patronyme qui ne doit pas rester en clair)
  const deuxPersonnes = <(String, String, String, String)>[
    (
      'Fille : Claire MAS, 06 12 34 56 78\nMAS, Pierre est suivi.',
      'Claire MAS',
      'MAS',
      'MAS'
    ),
    (
      'Fille : Claire Mas, 06 12 34 56 78\nMas, Pierre est suivi.',
      'Claire Mas',
      'Mas',
      'Mas'
    ),
    (
      'FABRE, Claire arrive demain. Puis Bastien FABRE sortira lundi.',
      'FABRE',
      'Bastien FABRE',
      'FABRE'
    ),
    (
      'Marchand, Julien arrive demain. Puis Claire Marchand sortira lundi.',
      'Marchand',
      'Claire Marchand',
      'Marchand'
    ),
    (
      'Élodie LEFÈVRE arrive demain. Puis LEFÈVRE, Julien sortira lundi.',
      'Élodie LEFÈVRE',
      'LEFÈVRE',
      'LEFÈVRE'
    ),
    (
      'Jean Costa arrive demain. Puis Costa, Nadia sortira lundi.',
      'Jean Costa',
      'Costa',
      'Costa'
    ),
    (
      'Hélène Reynaud arrive demain. Puis Reynaud, Thomas sortira lundi.',
      'Hélène Reynaud',
      'Reynaud',
      'Reynaud'
    ),
  ];

  for (final (texte, a, b, nom) in deuxPersonnes) {
    test('deux personnes : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(_base(r, a), isNot(_base(r, b)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      for (final e in r.entities) {
        expect(texte.substring(e.start, e.end), e.value);
      }
    });
  }

  // Témoins : la même personne reste reliée (même base de jeton) quand le
  // prénom qui suit le patronyme est celui déjà connu.
  const memePersonne = <(String, String, String)>[
    (
      'Claire MAS arrive demain. Puis MAS, Claire sortira lundi.',
      'Claire MAS',
      'MAS'
    ),
    ('Fille : Claire MAS.\nMme MAS est suivie.', 'Claire MAS', 'Mme MAS'),
  ];
  for (final (texte, a, b) in memePersonne) {
    test('même personne : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(_base(r, a), _base(r, b), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Témoin : une liste de prénoms n'est pas un « NOM, Prénom ».
  test('liste de prénoms : « Marie » reste reliée à « Marie Dupont »',
      () async {
    const texte = 'Marie Dupont est venue. Marie, Pierre et Paul sont partis.';
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    final avant = _base(r, 'Marie Dupont');
    final noms = r.entities.where((e) => e.value == 'Marie').toList();
    if (noms.isNotEmpty) expect(_base(r, 'Marie'), avant, reason: r.maskedText);
  });
}
