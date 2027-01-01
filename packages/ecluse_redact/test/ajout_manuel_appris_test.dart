import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Noms inventés (syllabes tirées, graine fixe) : aucun ne vise une personne.
List<String> noms(int n) {
  const debuts = ['Ker', 'Tal', 'Vor', 'Bri', 'Mau', 'Quel', 'Dra', 'Zor'];
  const milieux = ['va', 'mi', 'lou', 'ba', 'ti', 'go', 'ran', 'pe'];
  const fins = ['dec', 'mont', 'rix', 'nau', 'vert', 'zan', 'quin', 'lec'];
  final alea = Random(1546);
  final s = <String>{};
  while (s.length < n) {
    s.add('${debuts[alea.nextInt(8)]}${milieux[alea.nextInt(8)]}'
        '${fins[alea.nextInt(8)]}');
  }
  return s.toList();
}

Future<void> ajoute(Dossier d, String texte, String passage,
    [EntityType type = EntityType.nom]) async {
  final p = await Apercu.propose(texte, dossier: d);
  final i = texte.indexOf(passage);
  await Apercu.applique(
      p,
      DecisionApercu(refusees: {
        for (final e in p.entites)
          if (e.start >= i && e.end <= i + passage.length) e.id
      }, ajouts: [
        AjoutManuel(i, i + passage.length, type)
      ]),
      texteAEnvoyer: texte,
      dossier: d);
}

void main() {
  test('200 noms ajoutés à la main : aucun ne repart à la pièce suivante',
      () async {
    final liste = noms(200);
    var clairs = 0;
    for (var i = 0; i < liste.length; i++) {
      final nom = i.isEven ? liste[i] : liste[i].toUpperCase();
      final d = Dossier();
      await ajoute(d, 'Point fait, $nom attendu.', nom);
      final r = await Ecluse.redact('Point fait, $nom attendu.', dossier: d);
      if (r.maskedText.contains(nom)) clairs++;
      expect(
          Ecluse.restore(r.maskedText, r.mapping), 'Point fait, $nom attendu.');
    }
    expect(clairs, 0);
  });

  test('chaque mot d\'un nom ajouté est repris seul', () async {
    final d = Dossier();
    await ajoute(
        d, 'Point fait, Yolvane Kermivadec attendu.', 'Yolvane Kermivadec');
    for (final mot in ['Yolvane', 'KERMIVADEC', 'Kermivadec']) {
      final r = await Ecluse.redact('Point fait, $mot attendu.', dossier: d);
      expect(r.maskedText, isNot(contains(mot)));
    }
  });

  test('aucun mot ordinaire ajouté par erreur ne suit le dossier', () async {
    const suite = 'Le rendez-vous de mardi reste le même pour Madame.';
    final temoin = (await Ecluse.redact(suite)).maskedText;
    for (final passage in ['Le', 'mardi', 'Madame', 'le même', 'rendez-vous']) {
      final d = Dossier();
      await ajoute(d, suite, passage);
      final r =
          await Ecluse.redact('Le point de mardi est le même.', dossier: d);
      expect(r.maskedText, 'Le point de mardi est le même.', reason: passage);
      expect(temoin, suite);
    }
  });

  test('un ajout d\'un autre type n\'apprend pas de nom', () async {
    final d = Dossier();
    await ajoute(d, 'Point fait, Kervalec attendu.', 'Kervalec',
        EntityType.etablissement);
    final r = await Ecluse.redact('Vu Kervalec hier.', dossier: d);
    expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
  });

  test('un aperçu refusé n\'apprend rien', () async {
    final d = Dossier();
    const t = 'Point fait, Kervalec attendu.';
    final p = await Apercu.propose(t, dossier: d);
    await expectLater(
        Apercu.applique(p,
            const DecisionApercu(ajouts: [AjoutManuel(12, 20, EntityType.nom)]),
            texteAEnvoyer: '$t.', dossier: d),
        throwsA(isA<ApercuException>()));
    final r = await Ecluse.redact(t, dossier: d);
    expect(r.maskedText, t);
  });
}
