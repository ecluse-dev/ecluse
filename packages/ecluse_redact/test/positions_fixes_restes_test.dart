import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1277 : `PID-9`, `NK1-30`, `display` d'une référence FHIR et entités XML.
/// Noms inventés par syllabes, graine 1277. Les témoins ont été écrits avant
/// la règle. Chemin mesuré : `Ecluse.redact`, sans option.
final List<String> _noms = () {
  final alea = Random(1277);
  const debuts = [
    'Quor',
    'Stel',
    'Brav',
    'Zul',
    'Vorn',
    'Plaz',
    'Krem',
    'Dral'
  ];
  const milieux = ['va', 'ri', 'ou', 'é', 'an', 'il', 'o'];
  const fins = ['vaux', 'quin', 'zel', 'drec', 'mont', 'nard', 'sky', 'tef'];
  String tire(List<String> l) => l[alea.nextInt(l.length)];
  final noms = <String>{};
  while (noms.length < 100) {
    noms.add('${tire(debuts)}${tire(milieux)}${tire(fins)}');
  }
  return noms.toList();
}();

final Map<String, String Function(String)> _formes = {
  'PID-9': (v) => 'PID|1||12345^^^HOP^PI||Martin^Paul||19500312|F|$v^Jeanne',
  'NK1-30': (v) => 'NK1|1|Martin^Anne|SPO${'|' * 27}$v^Jeanne|0384000000',
  'display Practitioner': (v) =>
      '{"resourceType": "Patient", "generalPractitioner": [{"reference": '
      '"Practitioner/42", "display": "Dr $v"}]}',
  'display avant reference': (v) =>
      '{"requester": {"display": "$v", "reference": "Practitioner/7"}}',
  'display Patient': (v) =>
      '{"subject": {"reference": "Patient/12", "display": "$v Paul"}}',
  'display type': (v) =>
      '{"performer": [{"type": "RelatedPerson", "display": "Mme $v"}]}',
  'display sans reference': (v) =>
      '{"resourceType": "ServiceRequest", "requester": {"display": "$v"}}',
  'display XML': (v) =>
      '<generalPractitioner><reference value="Practitioner/42"/>'
      '<display value="Dr $v"/></generalPractitioner>',
  'entité XML family': (v) =>
      '<Patient><name><family value="d&apos;$v"/></name></Patient>',
  'entité XML numérique': (v) =>
      '<Patient><name><family value="D&#39;$v"/></name></Patient>',
};

const _temoins = [
  '{"code": {"coding": [{"system": "http://snomed.info/sct", "code": '
      '"185349003", "display": "Consultation de suivi"}]}}',
  '{"resourceType": "Encounter", "class": {"display": "Ambulatoire"}}',
  '{"subject": {"reference": "Group/3", "display": "Atelier mémoire"}}',
  '{"requester": {"reference": "Organization/8", "display": "Cabinet des '
      'Lilas"}}',
  '{"performer": [{"reference": "PractitionerRole/2", "display": '
      '"Infirmière de nuit"}]}',
  '{"location": {"reference": "Location/1", "display": "Salle de soins"}}',
  '<code><coding><code value="185349003"/><display value="Consultation de '
      'suivi"/></coding></code>',
  '<requester><reference value="Organization/8"/><display value="Cabinet des '
      'Lilas"/></requester>',
  '{"subject": {"reference": "Patient/12", "display": "Patient 12"}}',
  '<family value="Segoe &amp; Arial"/>',
  r'PID|1||12345^^^HOP^PI||||19500312|F|Dole',
  'NK1|1||SPO||non renseigné',
];

void main() {
  for (final MapEntry(key: champ, value: forme) in _formes.entries) {
    test('$champ : 0 nom en clair sur 100', () async {
      final enClair = <String>[];
      for (final nom in _noms) {
        final envoye = (await Ecluse.redact(forme(nom))).maskedText;
        if (envoye.contains(nom)) enClair.add(envoye);
      }
      expect(enClair, isEmpty, reason: '${enClair.length} / 100');
    });
  }

  test('témoins : textes inchangés', () async {
    final changes = <String>[];
    for (final texte in _temoins) {
      final envoye = (await Ecluse.redact(texte)).maskedText;
      if (envoye != texte) changes.add('$texte -> $envoye');
    }
    expect(changes, isEmpty);
  });
}
