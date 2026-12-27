import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1362 : la date de naissance écrite sans libellé sur la ligne de
/// coordonnées d'un CV (mesure P2-1342 : 12 sur 67 en clair). Données
/// inventées : numéros des tranches réservées à la fiction, domaines
/// `.example`.
void main() {
  const mois = [
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', //
    'septembre', 'octobre', 'novembre', 'décembre',
  ];
  const nb = '\u00A0';
  String deux(int v) => v.toString().padLeft(2, '0');

  String date(Random r, int annee) {
    final j = 1 + r.nextInt(28), m = 1 + r.nextInt(12);
    return [
      '${deux(j)}/${deux(m)}/$annee',
      '${j == 1 ? '1er' : j} ${mois[m - 1]} $annee',
      '${deux(j)}.${deux(m)}.$annee',
      '${deux(j)}-${deux(m)}-$annee',
    ][r.nextInt(4)];
  }

  String naissance(Random r) => date(r, 1962 + r.nextInt(45));

  String tel(Random r) {
    final d = '0639${deux(98)}${r.nextInt(10000).toString().padLeft(4, '0')}';
    final p = [for (var i = 0; i < 10; i += 2) d.substring(i, i + 2)];
    return [
      p.join(' '),
      p.join(nb),
      p.join('.'),
      d,
      '+33 ${d[1]} ${p.sublist(1).join(' ')}',
      '+33$nb(0)${d[1]}$nb$nb${p.sublist(1).join(nb)}',
    ][r.nextInt(6)];
  }

  String mel(Random r) => 'z.quorvaux${r.nextInt(90)}@boitemail.example';

  String ligne(Random r, String d) {
    final m = mel(r), t = tel(r);
    const adr = 'Bât. B, 12 rue des Tanneurs, 25000 Besançon';
    final sep = [' – ', ' — ', ' - ', ' | ', ' • ', ' · '][r.nextInt(6)];
    return [
      [m, t, d, adr].join(sep),
      [t, m, d].join(sep),
      [d, m, t].join(sep),
      '🎂 $d',
      '🎂$nb$d',
    ][r.nextInt(5)];
  }

  Future<int> enClair(List<(String, String)> cas) async {
    var n = 0;
    for (final (texte, d) in cas) {
      final r = await Ecluse.redact(texte);
      final debut = texte.indexOf(d);
      var couverts = 0;
      for (var i = debut; i < debut + d.length; i++) {
        if (r.entities.any((e) => e.start <= i && i < e.end)) couverts++;
      }
      if (couverts < d.length) n++;
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    }
    return n;
  }

  Future<int> masquees(Iterable<String> textes) async {
    var n = 0;
    for (final texte in textes) {
      final r = await Ecluse.redact(texte);
      if (r.entities.any((e) => e.type.name == 'dateNaissance')) n++;
    }
    return n;
  }

  test('200 lignes de coordonnées : aucune date de naissance en clair',
      () async {
    final r = Random(1362);
    final cas = <(String, String)>[];
    for (var i = 0; i < 200; i++) {
      final d = naissance(r);
      cas.add(('Zélie Quorvaux\n${ligne(r, d)}\n\nAide-soignante', d));
    }
    expect(await enClair(cas), 0);
  });

  test('200 témoins : aucune date de document ou de diplôme masquée', () async {
    final r = Random(2631);
    final textes = <String>[];
    for (var i = 0; i < 200; i++) {
      final m = mel(r), t = tel(r);
      final ancienne = date(r, 1990 + r.nextInt(23));
      final recente = date(r, 2024 + r.nextInt(4));
      textes.add([
        // Date libellée ou dans une phrase, sur la ligne des coordonnées.
        '$m – $t – diplôme obtenu le $ancienne',
        'Contact : $m – $t – Mise à jour : $ancienne',
        // Date seule de son champ, mais trop récente pour une naissance.
        '$m – $t – $recente',
        '🎂 $recente : pot en salle de pause',
        // Date seule sans coordonnées.
        'BTS Comptabilité – $ancienne – Lycée de Valmorin',
        // Une seule des deux coordonnées.
        '$m – $ancienne',
        '$t – $ancienne',
        // Liste de personnes : la date peut être une date d'entrée.
        'Ana Zelgof – $m – $t – $ancienne\n'
            'Luc Brevalin – ${mel(r)} – ${tel(r)} – ${date(r, 2008)}',
        // Tableau à barres.
        '| Courriel | Tél. | Entrée |\n|---|---|---|\n| $m | $t | $ancienne |',
        // Ligne suivante : la date n'est pas sur la ligne des coordonnées.
        '$m – $t\n$ancienne – stage en EHPAD',
      ][i % 10]);
    }
    expect(await masquees(textes), 0);
  });

  test('refus explicites : la date voisine d’un nom ne le démasque pas',
      () async {
    final r = await Ecluse.redact(
        'Mme Zélie Quorvaux – zq@boitemail.example – 06 39 98 12 34 – '
        '24/06/1999');
    expect(r.maskedText, isNot(contains('Quorvaux')));
    expect(r.maskedText, isNot(contains('24/06/1999')));
  });
}
