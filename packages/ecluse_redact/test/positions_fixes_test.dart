import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Noms à position fixe dans un format d'échange (P2-1202, fiche 3 de
/// `agent/specs/P2-1159.md`) : SQL `INSERT`, vCard `N:`, HL7 `PID-5`, FHIR
/// `family` et `given`. Noms inventés par syllabes, graine fixe.
final List<String> _noms = () {
  final alea = Random(1202);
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

final Map<String, String Function(String)> _formes = {
  'sql une colonne': (v) => "INSERT INTO patients (nom) VALUES ('$v');",
  'sql trois colonnes': (v) =>
      "INSERT INTO patients (id, nom, ville) VALUES (12, '$v', 'Dole');",
  'sql deux lignes': (v) =>
      'insert into `patients` (`id`, `nom_usage`)\nvalues (1, NULL),\n'
      " (2, '$v');",
  'vcard': (v) => 'BEGIN:VCARD\nVERSION:3.0\nN:$v;Paul;;;\nEND:VCARD',
  'vcard seule': (v) => 'N:$v;Paul;;;',
  'vcard paramètre': (v) => 'N;CHARSET=UTF-8:$v;Paul;;M.;',
  'hl7': (v) => r'PID|1||12345^^^HOP^PI||'
      '$v^Paul||19500312|F',
  'hl7 deux lignes': (v) =>
      'MSH|^~\\&|APP|HOP|||202601011200||ADT^A01|1|P|2.5\r'
      'PID|||77||$v^Paul^Marie^^Mme~Autre^Paul||19500312',
  'fhir': (v) => '{"family": "$v"}',
  'fhir ressource': (v) => '{"resourceType": "Patient", "name": '
      '[{"use": "official", "family": "$v", "given": ["Paul"]}]}',
  'fhir prénom': (v) => '{"resourceType": "Patient", "name": '
      '[{"family": "Martin", "given": ["$v"]}]}',
};

/// Témoins écrits sans lire la règle : aucun ne porte de nom de personne.
final List<String> _temoins = () {
  const choses = ['Nginx', 'Excel', 'Ventoline', 'Compresse', 'Scanner'];
  const formes = [
    "INSERT INTO produits (id, libelle, stock) VALUES (1, '{c}', 40);",
    "INSERT INTO logs (niveau, message) VALUES ('INFO', '{c} relancé');",
    "INSERT INTO stock VALUES (3, '{c}', 'Dole');",
    "INSERT INTO t (nom) VALUES ('Service {c}');",
    r'OBR|1||998|NFS^Numération^L|||{c}',
    r'OBX|1|TX|CR^Compte rendu||{c}^Contrôle|||N',
    r'PID|1||12345^^^HOP^PI||||19500312|F|{c}',
    'N: {c}; voir la note',
    '{"font": {"family": "{c}"}}',
    '{"fontFamily": "{c}", "family": "Arial"}',
    '{"family": "IPv4", "address": "{c}"}',
    'Scénario : "given": "{c} est démarré"',
  ];
  return [
    for (var i = 0; i < 200; i++)
      formes[i % formes.length].replaceAll('{c}', choses[i % choses.length]),
  ];
}();

void main() {
  for (final forme in _formes.entries) {
    test('${forme.key} : aucun des 40 noms en clair', () async {
      final restes = <String>[];
      for (final nom in [..._noms, ..._noms.map((n) => n.toUpperCase())]) {
        final texte = forme.value(nom);
        final lu = await Ecluse.redact(texte);
        if (lu.maskedText.contains(nom)) restes.add(nom);
        expect(Ecluse.restore(lu.maskedText, lu.mapping), texte);
      }
      expect(restes, isEmpty);
    });
  }

  test('200 témoins sans personne : texte inchangé', () async {
    final touches = <String>[];
    for (final texte in _temoins) {
      final lu = await Ecluse.redact(texte);
      if (lu.maskedText != texte) touches.add(lu.maskedText);
    }
    expect(touches, isEmpty);
  });

  test('textes hostiles : le temps reste proportionnel à la longueur',
      () async {
    for (final motif in [
      "INSERT INTO t (nom) VALUES ('",
      'INSERT INTO t (nom) VALUES (((',
      'PID|^~',
      '"given": [',
      '"family": "A',
    ]) {
      Future<int> duree(int n) async {
        final chrono = Stopwatch()..start();
        await Ecluse.redact(motif * n);
        return chrono.elapsedMilliseconds;
      }

      final petit = await duree(250);
      final grand = await duree(2000);
      expect(grand, lessThan(petit * 24 + 3000), reason: motif);
    }
  });
}
