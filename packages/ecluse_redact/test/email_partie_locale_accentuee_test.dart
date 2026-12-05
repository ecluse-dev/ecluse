import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-369 : la partie locale d'un courriel peut contenir une lettre accentuée
/// (« léa.morel@exemple.fr », « LEFÈVRE.anne@exemple.fr »). Le détecteur
/// s'arrêtait au caractère accentué et laissait le début du prénom ou du nom en
/// clair (« lé[EMAIL_1] »), ce qui livre l'identité. Textes synthétiques.

/// Les adresses de ces cas, exactement : le détecteur seul doit les couvrir en
/// entier, sans avaler la ponctuation ni le mot qui précède.
const _cas = <String, String>{
  'Contact : léa.morel@exemple.fr': 'léa.morel@exemple.fr',
  'Écrire à LEFÈVRE.anne@exemple.fr demain': 'LEFÈVRE.anne@exemple.fr',
  'Mail : jean.lefèvre@exemple.fr.': 'jean.lefèvre@exemple.fr',
  'Mail : anaïs@exemple.fr, merci': 'anaïs@exemple.fr',
  'Mail : noël-müller@exemple.fr': 'noël-müller@exemple.fr',
  'Mail : cœur.dupont@exemple.fr': 'cœur.dupont@exemple.fr',
  'Mail : Œdipe.roi@exemple.fr': 'Œdipe.roi@exemple.fr',
  'Mail : zoé@exemple.fr': 'zoé@exemple.fr',
  'Mail : é@exemple.fr': 'é@exemple.fr',
  'Mail : jean_françois+rdv@exemple.fr': 'jean_françois+rdv@exemple.fr',
  '(léa.morel@exemple.fr)': 'léa.morel@exemple.fr',
  '<léa.morel@exemple.fr>': 'léa.morel@exemple.fr',
  'mailto:léa.morel@exemple.fr': 'léa.morel@exemple.fr',
  // Collé à un nom ou à une adresse postale : la virgule et l'espace bornent.
  'Mme Claire Martin, léa.morel@exemple.fr': 'léa.morel@exemple.fr',
  '12 rue des Lilas, 70000 Vesoul, léa.morel@exemple.fr':
      'léa.morel@exemple.fr',
  // Lettre accentuée décomposée (e + accent combinant).
  'Mail : léa.morel@exemple.fr': 'léa.morel@exemple.fr',
};

void main() {
  const detecteur = EmailDetector();

  for (final MapEntry(key: texte, value: adresse) in _cas.entries) {
    test('détecteur : $texte', () {
      final es = detecteur.detect(texte);
      expect(es.map((e) => e.value), [adresse]);
      expect(texte.substring(es.single.start, es.single.end), adresse);
    });

    test('masqué et restauré : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('@')), reason: r.maskedText);
      expect(r.maskedText, contains('[EMAIL_1]'), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('nom collé au courriel : empan de main, rien en clair à côté', () async {
    // P2-376 : un nom qui touche la partie locale élargie la fait revenir à
    // l'empan d'avant P2-369 (coupé à l'accent).
    const t = 'Martin Léa.Morel@exemple.fr';
    final es = detecteur.detect(t);
    expect(es.single.value, 'a.Morel@exemple.fr');
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('@')), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  group('rien de plus qu\'avant sans arobase ni domaine', () {
    for (final t in [
      'léa.morel exemple.fr',
      'léa.morel@',
      'léa@exemple',
      'Le café à côté de l\'église est fermé.',
      'prix 12 € hors taxes, très bien',
    ]) {
      test('aucun courriel : $t', () {
        expect(detecteur.detect(t), isEmpty);
      });
    }
  });

  test('balayage graine 42 : aucun caractère de courriel en clair', () async {
    // 400 documents avec une partie locale accentuée, 100 témoins sans
    // courriel : l'adresse entière est sous une détection, les témoins ne
    // donnent aucun courriel. Chemin : `Ecluse.detect`.
    final rng = Random(42);
    const prenoms = [
      'léa',
      'Zoé',
      'noël',
      'anaïs',
      'Élodie',
      'ÉRIC',
      'chloé',
      'Gaëlle',
      'jérôme',
      'océane',
      'Hélène',
      'cœlia',
      'Renée',
      'amélie',
      'LÉON',
    ];
    const noms = [
      'morel',
      'LEFÈVRE',
      'Garnier',
      'bernard',
      'Müller',
      'perrin',
      'Dubœuf',
      'Gérard',
      'colin',
      'DESCHÊNES',
      'poirier',
    ];
    const seps = ['.', '_', '-', ''];
    const domaines = ['exemple.fr', 'mail.exemple.org', 'ch-vesoul.exemple.fr'];
    // Sans voisin : un nom, une adresse ou un mot d'étiquette collé au courriel
    // le fait revenir à l'empan de `main` (P2-376), comparé à `main` dans
    // `email_accentue_non_regression_test.dart`.
    const avant = [
      'Contact : ',
      'Écrire à ',
      '(',
      '',
    ];
    const apres = ['', ' demain', '.', ', merci', ')', '\nSuite'];
    var enClair = 0;
    for (var i = 0; i < 400; i++) {
      final prenom = prenoms[rng.nextInt(prenoms.length)];
      final nom = noms[rng.nextInt(noms.length)];
      final sep = seps[rng.nextInt(seps.length)];
      final accent = rng.nextBool();
      // Au moins un caractère accentué dans la partie locale, quelle que soit
      // la forme tirée : on place le prénom accentué en tête ou en queue.
      final local = accent ? '$prenom$sep$nom' : '$nom$sep$prenom';
      final adresse = '$local@${domaines[rng.nextInt(domaines.length)]}';
      final pre = avant[rng.nextInt(avant.length)];
      final texte = '$pre$adresse${apres[rng.nextInt(apres.length)]}';
      final debut = texte.indexOf(adresse);
      final es = await Ecluse.detect(texte);
      final couverts = <int>{
        for (final e in es) ...[for (var k = e.start; k < e.end; k++) k]
      };
      for (var k = debut; k < debut + adresse.length; k++) {
        if (!couverts.contains(k)) enClair++;
      }
    }
    expect(enClair, 0);

    var faux = 0;
    for (var i = 0; i < 100; i++) {
      final texte = 'Le café de ${prenoms[rng.nextInt(prenoms.length)]} '
          '${noms[rng.nextInt(noms.length)]} est à côté de l\'église, '
          'à 12 € la part.';
      final es = await Ecluse.detect(texte);
      faux += es.where((e) => e.type == EntityType.email).length;
    }
    expect(faux, 0);
  });
}
