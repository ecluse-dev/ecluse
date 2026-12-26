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

/// P2-1256 : 100 noms inventés par champ.
final List<String> _cent = () {
  final alea = Random(1256);
  const debuts = [
    'Quor',
    'Stel',
    'Brav',
    'Zul',
    'Vorn',
    'Plaz',
    'Krem',
    'Drou'
  ];
  const milieux = ['va', 'ri', 'ou', 'é', 'an', 'il', 'or'];
  const fins = ['vaux', 'quin', 'zel', 'drec', 'mont', 'nard', 'sky', 'bel'];
  String tire(List<String> l) => l[alea.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < 100) {
    noms.add('${tire(debuts)}${tire(milieux)}${tire(fins)}');
  }
  return noms.toList();
}();

const _msh = 'MSH|^~\\&|APP|HOP|||202601011200||ADT^A01|1|P|2.5\r';

final Map<String, String Function(String)> _champs = {
  'PID-6 nom de la mère': (v) => '${_msh}PID|1||77||Durand^Paul|$v^Anne|'
      '19500312|F',
  'NK1-2 proche': (v) => '${_msh}NK1|1|$v^Anne^^^Mme|SPO^Conjoint',
  'PV1-7 médecin traitant': (v) =>
      '${_msh}PV1|1|I|MED^12^1||||10001234^$v^Anne^^^Dr',
  'PV1-8 adressant': (v) => '${_msh}PV1|1|I|||||||10009^$v^Anne',
  'PV1-9 consultant': (v) => '${_msh}PV1|1|I||||||10009^$v^Anne',
  'PV1-17 admettant, identifiant absent': (v) =>
      '${_msh}PV1|1|I|||||||||||||||^$v^Anne',
};

/// Le même contenu en JSON et en XML : `n` nom, `p` prénom.
final Map<String, (String Function(String), String Function(String))> _fhir = {
  'patient': (
    (v) => '{"resourceType": "Patient", "name": '
        '[{"family": "$v", "given": ["Aline"]}]}',
    (v) => '<Patient xmlns="http://hl7.org/fhir"><name>'
        '<family value="$v"/><given value="Aline"/></name></Patient>',
  ),
  'prénom': (
    (v) => '{"resourceType": "Patient", "name": '
        '[{"family": "Martin", "given": ["$v"]}]}',
    (v) => '<Patient xmlns="http://hl7.org/fhir"><name>'
        '<family value="Martin"/><given value="$v"/></name></Patient>',
  ),
  'proche': (
    (v) => '{"resourceType": "Patient", "contact": '
        '[{"name": {"family": "$v"}}]}',
    (v) => '<Patient><contact><name>\n  <family value="$v" />\n'
        '</name></contact></Patient>',
  ),
  'nom de la mère': (
    (v) => '{"resourceType": "Patient", "extension": [{"url": '
        '"http://hl7.org/fhir/StructureDefinition/patient-mothersMaidenName", '
        '"valueString": "$v"}]}',
    (v) => '<Patient xmlns="http://hl7.org/fhir"><extension url='
        '"http://hl7.org/fhir/StructureDefinition/patient-mothersMaidenName">'
        "<valueString value='$v'/></extension></Patient>",
  ),
};

/// Témoins de P2-1256 : codes, champs sans personne, XML d'autre chose.
const _temoinsDePosition = [
  '<Condition xmlns="http://hl7.org/fhir"><code><coding>'
      '<code value="185349003"/><display value="Consultation"/>'
      '</coding></code></Condition>',
  '{"resourceType": "Condition", "code": {"coding": '
      '[{"code": "185349003", "display": "Consultation"}]}}',
  '${_msh}PV1|1|I|MED^12^1||||10001234|||CHIR',
  // Un code seul, sans « ^ », est un identifiant : le dossier ne doit pas
  // l'apprendre comme un nom (P2-1253).
  '${_msh}PV1|1|I|MED^12^1||||10001234||CHIR',
  '${_msh}PV1|1|I||||LEVER',
  '${_msh}NK1|1||SPO^Conjoint',
  '${_msh}PID|1||77||||19500312|F',
  '<font><family value="Arial"/></font>',
  '<police><family value="Verdana" /></police>',
  '<proteine><family value="185349003"/></proteine>',
  '<Device xmlns="http://hl7.org/fhir"><type value="Scanner"/></Device>',
  'La balise <family value="..."/> est décrite dans la norme.',
];

void main() {
  for (final champ in _champs.entries) {
    test('${champ.key} : aucun des 100 noms en clair', () async {
      final restes = <String>[];
      for (final nom in _cent) {
        final texte = champ.value(nom);
        final lu = await Ecluse.redact(texte);
        if (lu.maskedText.contains(nom)) restes.add(nom);
        expect(Ecluse.restore(lu.maskedText, lu.mapping), texte);
      }
      expect(restes, isEmpty, reason: '${restes.length} / 100');
    });
  }

  for (final paire in _fhir.entries) {
    test('FHIR ${paire.key} : JSON et XML, mêmes masques', () async {
      var restes = 0;
      for (final nom in _cent) {
        final json = await Ecluse.redact(paire.value.$1(nom));
        final xml = await Ecluse.redact(paire.value.$2(nom));
        if (json.maskedText.contains(nom)) restes++;
        if (xml.maskedText.contains(nom)) restes++;
        expect({for (final (_, v) in xml.mapping.entrees) v},
            {for (final (_, v) in json.mapping.entrees) v});
      }
      expect(restes, 0, reason: '$restes / 200');
    });
  }

  test('P2-1256 : codes et balises sans personne inchangés', () async {
    for (final texte in _temoinsDePosition) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });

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
      'NK1|^~',
      'PV1|^~|||||||||||||||||||||',
      '<family value="A',
      'patient-mothersMaidenName" ',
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
