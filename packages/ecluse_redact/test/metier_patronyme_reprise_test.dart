import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Un nom lu derrière un métier seul était oublié ensuite : « Vu Quorvaux
/// lundi. » partait en clair (P2-985). Noms fabriqués.
void main() {
  const metiers = [
    "L'infirmière",
    'L’infirmier',
    "L'aide-soignante",
    'Le médecin',
    'Le psychologue',
    "L'assistante sociale",
    'La cadre de santé',
    'Le kiné',
    'L’avocat',
    'La secrétaire',
  ];
  const debuts = [
    'Quor', 'Sab', 'Brel', 'Tav', 'Kerm', //
    'Malv', 'Dro', 'Fen', 'Gast', 'Hurl',
  ];
  const fins = ['vaux', 'ennec'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];
  final cas = [
    for (final metier in metiers)
      for (final nom in noms) (metier, nom),
  ];

  test('pièce suivante d’un dossier : 200 noms repris', () async {
    expect(cas, hasLength(200));
    var enClair = 0;
    for (final (metier, nom) in cas) {
      final dossier = Dossier();
      await Ecluse.redact('$metier $nom a appelé.', dossier: dossier);
      final suite = 'Vu $nom lundi.';
      final r = await Ecluse.redact(suite, dossier: dossier);
      expect(Ecluse.restore(r.maskedText, r.mapping), suite);
      if (r.maskedText.contains(nom)) enClair++;
    }
    expect(enClair, 0);
  });

  test('même texte : 200 noms repris', () async {
    var enClair = 0;
    for (final (metier, nom) in cas) {
      final texte = '$metier $nom a appelé. Vu $nom lundi.';
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      if (r.maskedText.contains(nom)) enClair++;
    }
    expect(enClair, 0);
  });

  test('nom à particule, à « œ » ou composé : repris en entier ou seul',
      () async {
    for (final (nom, mention) in const [
      ('El Quorvaux', 'El Quorvaux'),
      ('El Quorvaux', 'Quorvaux'),
      ('De Sabennec', 'SABENNEC'),
      ('Lebœuf', 'Lebœuf'),
      ('Quorvaux-Tavimbert', 'Quorvaux-Tavimbert'),
    ]) {
      final dossier = Dossier();
      await Ecluse.redact("L'infirmière $nom a appelé.", dossier: dossier);
      final r = await Ecluse.redact('Vu $mention lundi.', dossier: dossier);
      expect(r.maskedText, matches(r'^Vu \[NOM_\d+\] lundi\.$'));
    }
  });

  test('40 mots courants derrière un métier : aucun appris', () async {
    const mots = [
      'Absente', 'Présente', 'Disponible', 'Prévenue', 'Informée', 'Passée', //
      'Confirme', 'Signale', 'Demande', 'Refuse', 'Prévient', 'Note', 'Hier', //
      'Demain', 'Bonjour', 'Malade', 'Nouvelle', 'Ancienne', 'Présent', //
      'Occupé', 'Indisponible', 'Injoignable', 'Rassurante', 'Attentive', //
      'Vacante', 'Absent', 'Parti', 'Revenue', 'Souriante', 'Fatiguée', //
      'Choisie', 'Désignée', 'Habituelle', 'Chargée', 'Mobilisée', 'Prête', //
      'Seule', 'Venue', 'Jointe', 'Excusée',
    ];
    expect(mots, hasLength(40));
    final appris = <String>[];
    for (final mot in mots) {
      final dossier = Dossier();
      await Ecluse.redact("L'infirmière $mot a fait le point.",
          dossier: dossier);
      final r = await Ecluse.redact('Vu $mot lundi.', dossier: dossier);
      if (!r.maskedText.contains(mot)) appris.add(mot);
    }
    expect(appris, isEmpty);
  });

  test('une mention en minuscules n’est pas cherchée', () async {
    final dossier = Dossier();
    await Ecluse.redact("L'infirmière Quorvaux a appelé.", dossier: dossier);
    final r = await Ecluse.redact('Le mot quorvaux reste.', dossier: dossier);
    expect(r.maskedText, 'Le mot quorvaux reste.');
  });
}
