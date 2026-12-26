import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/introducteur_nom_detector.dart';
import 'package:test/test.dart';

/// Paire champ et valeur d'un formulaire HTML ou d'un export JSON, P2-1201,
/// fiche 2 de `agent/specs/P2-1159.md`. Noms inventés par syllabes, graine fixe.
final List<String> _noms = () {
  final alea = Random(1201);
  const debuts = ['Quor', 'Stel', 'Brav', 'Zul', 'Vorn', 'Plaz', 'Krem'];
  const milieux = ['va', 'ri', 'ou', 'é', 'an', 'il'];
  const fins = ['vaux', 'quin', 'zel', 'drec', 'mont', 'nard', 'sky'];
  String tire(List<String> l) => l[alea.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < 20) {
    noms.add('${tire(debuts)}${tire(milieux)}${tire(fins)}');
  }
  return noms.toList();
}();

final List<String Function(String, String)> _formes = [
  (c, v) => '<input name="$c" value="$v">',
  (c, v) => '<input type="text" id="f3" value="$v" name="$c" />',
  (c, v) => "<input name='$c' class='champ' value='$v'>",
  (c, v) => '<INPUT TYPE="hidden" NAME="$c"\n       VALUE="$v">',
  (c, v) => '{"champ": "$c", "valeur": "$v"}',
  (c, v) => '{"valeur": "$v", "champ": "$c"}',
  (c, v) => '{"field": "$c", "value": "$v"}',
  (c, v) => '[\n  {"id": 3, "value": "$v", "field": "$c"}\n]',
];

const List<String> _cles = [
  'nom', 'lastname', 'last_name', 'surname', 'family_name', 'nom_usage', //
  'nom_de_famille', 'patronyme', 'lastName',
];

/// Témoins : d'autres champs, et une chose sous un champ « nom ».
final List<(String, String)> _temoins = () {
  const paires = [
    ('service', 'Cardiologie'),
    ('ville', 'Besançon'),
    ('produit', 'Aspirine'),
    ('service', 'Lingerie'),
    ('ville', 'Dole'),
    ('couleur', 'Bleu'),
    ('nom_fichier', 'Rapport'),
    ('nom_produit', 'Zymoflex'),
    ('type', 'Kangoo'),
    ('username', 'Quorvaux'),
    ('company_name', 'Quorvaux'),
    ('nom', 'Salle de réunion'),
    ('nom', 'Aspirine'),
    ('lastname', 'Excel'),
    ('nom', 'nginx'),
    ('nom', 'Planning'),
    ('titre', 'Compte rendu'),
    ('statut', 'Validé'),
    ('objet', 'Commande'),
    ('lieu', 'Cuisine'),
  ];
  return [
    for (var i = 0; i < 200; i++)
      (
        _formes[(i + i ~/ 20) % _formes.length](
            paires[i % 20].$1, paires[i % 20].$2),
        paires[i % 20].$2,
      ),
  ];
}();

void main() {
  test('200 cas : aucun nom en clair', () async {
    final restes = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = i.isEven ? _noms[i % 20] : _noms[i % 20].toUpperCase();
      final texte = _formes[i ~/ 2 % _formes.length](_cles[i % 9], nom);
      final lu = await Ecluse.redact(texte);
      if (lu.maskedText.toLowerCase().contains(nom.toLowerCase())) {
        restes.add(texte);
      }
      expect(Ecluse.restore(lu.maskedText, lu.mapping), texte);
    }
    expect(restes, isEmpty, reason: '${restes.length} : ${restes.join(' | ')}');
  });

  // La clé, elle, peut être masquée : `name="service"` se lit déjà comme un
  // libellé « name » (`LibelleChampDetector`), voir `LIMITES.md`.
  test('200 témoins : 5 % de valeurs masquées au plus', () async {
    final touches = <String>[];
    for (final (texte, valeur) in _temoins) {
      final lu = await Ecluse.redact(texte);
      if (!lu.maskedText.contains(valeur)) touches.add(lu.maskedText);
    }
    expect(touches.length, lessThanOrEqualTo(10),
        reason: '${touches.length} : ${touches.join(' | ')}');
  });

  test('coût linéaire sur des ouvertures jamais fermées', () async {
    for (final motif in ['<input name="nom" ', '{"champ": "nom", ']) {
      final temps = Stopwatch()..start();
      const IntroducteurNomDetector().detect(motif * 20000);
      expect(temps.elapsed, lessThan(const Duration(seconds: 5)));
    }
  });
}
