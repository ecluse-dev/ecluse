import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// `nom: X` (YAML) et `nom => X` (tableau associatif), P2-1200, fiche 1 de
/// `agent/specs/P2-1159.md`. Noms inventés par syllabes, graine fixe.
final List<String> _noms = () {
  final alea = Random(1200);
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

final List<String Function(String)> _formes = [
  (v) => 'id: 4\nnom: $v',
  (v) => 'patient:\n  nom: $v\n  chambre: 12',
  (v) => 'patient:\n  nom: "$v"',
  (v) => "- nom: '$v'  # à vérifier",
  (v) => 'nom => $v',
  (v) => "'nom' => '$v',",
  (v) => r'$fiche = ["id" => 4, "nom" => ' '"$v"];',
  (v) => '{ :nom => "$v", :age => 80 }',
  (v) => 'nom_usage => $v',
  (v) => '  "nom": $v',
];

/// Témoins écrits sans lire la règle : des choses nommées.
final List<String> _temoins = () {
  const choses = [
    'nginx', 'Excel', 'postgres', 'Outlook', 'Redis', 'Salle de réunion', //
    'Aspirine', 'Serveur principal', 'web-01', 'Word', 'Tensiomètre', //
    'Cuisine', 'Teams', 'rapport.pdf', 'Planning', 'Docker', 'Service RH', //
    'Lit médicalisé', 'Windows', 'Compresses stériles',
  ];
  return [
    for (var i = 0; i < 200; i++)
      _formes[i % _formes.length](choses[(i + i ~/ 20) % choses.length]),
  ];
}();

void main() {
  test('200 écritures : 5 % de noms en clair au plus', () async {
    final restes = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = i.isEven ? _noms[i % 20] : _noms[i % 20].toUpperCase();
      final texte = _formes[i ~/ 2 % _formes.length](nom);
      final lu = await Ecluse.redact(texte);
      if (lu.maskedText.contains(nom)) restes.add(texte);
      expect(Ecluse.restore(lu.maskedText, lu.mapping), texte);
    }
    expect(restes.length, lessThanOrEqualTo(10), reason: restes.join(' | '));
  });

  test('une ligne « nom: X » seule reste lisible', () async {
    for (final nom in _noms) {
      final texte = 'nom: $nom';
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

  test('la valeur de la clé est masquée, pas sa copie en commentaire',
      () async {
    for (final nom in [..._noms, 'Li']) {
      final texte = 'id: 4\n  nom: $nom  # dossier $nom';
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, 'id: 4\n  nom: [NOM_1]  # dossier $nom');
    }
  });

  test('« prénom: » et « âge: » comptent comme autres clés', () async {
    for (final nom in _noms) {
      for (final texte in ['prénom: Marie\nnom: $nom', 'nom: $nom\nâge: 80']) {
        expect((await Ecluse.redact(texte)).maskedText, isNot(contains(nom)));
      }
    }
  });

  test('200 témoins : 5 % masqués au plus', () async {
    final touches = <String>[];
    for (final texte in _temoins) {
      final lu = await Ecluse.redact(texte);
      if (lu.maskedText != texte) touches.add(lu.maskedText);
    }
    expect(touches.length, lessThanOrEqualTo(10),
        reason: '${touches.length} : ${touches.join(' | ')}');
  });
}
