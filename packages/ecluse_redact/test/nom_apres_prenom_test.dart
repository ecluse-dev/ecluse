import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1234 : « [NOM_1] de Montrévault », « MAC [NOM_1] » : le patronyme partait
/// derrière un prénom masqué. Noms inventés.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  const radicaux = [
    'Vaurelec', 'Quorvaux', 'Drouvier', 'Stelmont', 'Brisvel', 'Plessac', //
    'Quenardin', 'Pelvimard', 'Morvanec', 'Gaudroux', 'Aubrissac', 'Holvruchet',
    'Scarmobin', 'Brisselot', 'Montrévault', 'Forgettes', 'Carvalhec', //
    'Flocquart', 'Rabasteau', 'Ponceton',
  ];
  const prenoms = ['Julie', 'Paul'];

  // Chaque forme rend le texte et les mots de patronyme qu'il porte.
  final formes = <String, (String, List<String>) Function(String, String)>{
    'particule': (p, n) => ('Salarié : $p de $n', [n]),
    'Des': (p, n) => ('Signalée par $p Des $n.', [n]),
    'MAC': (p, n) =>
        ('Salarié : MAC ${n.toUpperCase()} $p', ['MAC', n.toUpperCase()]),
    'second nom': (p, n) => ('Signalée par $p Kervadec $n.', ['Kervadec', n]),
    'NOM, Prénom': (p, n) =>
        ('Salariée concernée : ${n.toUpperCase()}, $p', [n.toUpperCase()]),
  };

  test('200 noms de cinq formes : aucun mot de patronyme en clair', () async {
    var total = 0;
    final enClair = <String>[];
    for (final forme in formes.values) {
      for (final p in prenoms) {
        for (final n in radicaux) {
          final (texte, mots) = forme(p, n);
          final sortie = await masque(texte);
          total++;
          if (mots.any(sortie.contains)) enClair.add('$texte -> $sortie');
        }
      }
    }
    expect(total, 200);
    expect(enClair, isEmpty);
  });

  test('exemples de la fiche, prénoms du fichier de référence', () async {
    for (final (texte, nom) in const [
      ('Salariée : Marjorie de Montrévault', 'Montrévault'),
      ('Signalée par Karine Ibáñez Carrasco.', 'Carrasco'),
      ('Salarié : MAC AULAY Loïc', 'MAC'),
      ('Note — LA ROUSSARIE, Radu', 'ROUSSARIE'),
      ('Salariée concernée : ESCAFFIT, Rosalba', 'ESCAFFIT'),
      ('| Collaborateur | THÉVENARD, Gwenaëlle |', 'THÉVENARD'),
    ]) {
      expect(await masque(texte), isNot(contains(nom)), reason: texte);
    }
  });

  test('la rubrique qui suit un nom reste lisible', () async {
    for (final mot in const [
      'Signature', 'Matricule', 'Né', 'Directeur', 'Lundi', 'Pontarlier', //
      'Chef', 'Cordialement', 'Psychologue', 'Présent', 'CEDEX', 'Prof', //
      'Lons-le-Saunier',
    ]) {
      expect(await masque('Jean Dupont $mot le matin.'), contains(mot));
    }
  });

  test('dossier : l’extension ne fait oublier aucun patronyme appris',
      () async {
    for (final n in radicaux) {
      final d = Dossier();
      await masque('Salarié : Paul Kervadec $n', d: d);
      expect(await masque('Kervadec rappellera.', d: d),
          isNot(contains('Kervadec')));
    }
  });
}
