// P2-1249 : le patronyme qui suit un prénom masqué, derrière un libellé de
// personne (« Salariée : Marjorie de X », « NOM, Prénom »). Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// 200 patronymes inventés, construits par syllabes.
final List<String> _noms = [
  for (final a in [
    'Vaur',
    'Kerv',
    'Quorv',
    'Brisv',
    'Stelm',
    'Drouv',
    'Talt',
    'Zerv'
  ])
    for (final b in ['a', 'e', 'i', 'o', 'u'])
      for (final c in ['lec', 'vault', 'nec', 'dron', 'quet']) '$a$b$c',
];

const _prenoms = ['Julie', 'Marjorie', 'Karine', 'Loïc', 'Radu', 'Rosalba'];

/// Formes mesurées par `agent/specs/P2-1220.md`, derrière un libellé.
final List<String Function(String p, String n, String n2)> _formes = [
  (p, n, n2) => 'Salariée : $p de $n     Matricule : 00698',
  (p, n, n2) => 'Signalée par $p $n $n2.',
  (p, n, n2) => 'Salarié : MAC ${n.toUpperCase()} $p',
  (p, n, n2) => 'Salariée concernée : ${n.toUpperCase()}, $p',
  (p, n, n2) => 'Note — LA ${n.toUpperCase()}, $p',
  (p, n, n2) => 'Visa : $p $n $n2',
  (p, n, n2) => 'Salarié : $p de la $n, service Paie',
  (p, n, n2) => 'SALARIÉE : $p $n $n2',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  test('200 noms : aucun mot de patronyme ne part en clair', () async {
    expect(_noms, hasLength(200));
    final restes = <int>[];
    for (var i = 0; i < _noms.length; i++) {
      final n = _noms[i];
      final n2 = _noms[(i + 71) % _noms.length];
      final forme = _formes[i % _formes.length];
      final p = _prenoms[(i ~/ _formes.length) % _prenoms.length];
      final sortie = (await _masque(forme(p, n, n2))).toLowerCase();
      final attendus = [n, if (i % _formes.length case 1 || 5 || 7) n2];
      if (attendus.any((m) => sortie.contains(m.toLowerCase()))) restes.add(i);
    }
    expect(restes, isEmpty, reason: 'indices des cas en clair');
  });

  // Le dossier n'apprend ni le second nom ni le patronyme à particule : hors
  // de cette tâche. Il ne doit rien perdre de ce qu'il apprenait.
  test('le premier patronyme reste appris par le dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Signalée par Julie Kervadec Brisvel.',
        dossier: dossier);
    final suite =
        await Ecluse.redact('Vu Kervadec ce matin.', dossier: dossier);
    expect(suite.maskedText.contains('Kervadec'), isFalse);
    dossier.fermer();
  });

  test('rubriques, sigles, mots courants et prose restent comme avant',
      () async {
    const temoins = {
      'Salarié : Julie Kervadec RH.': 'RH',
      'Salarié : Julie Kervadec CDI.': 'CDI',
      'Salarié : Julie Kervadec Stagiaire.': 'Stagiaire',
      'Salarié : Julie Kervadec Mail a renvoyer': 'Mail',
      'Salarié : Julie Kervadec Mél jk@exemple.fr': 'Mél',
      'Salarié : Julie Kervadec Adr. 12 rue des Lilas': 'Adr.',
      'Salarié : Contrat de Travail': 'Contrat de Travail',
      'Salarié : Arrêt de Travail': 'Arrêt de Travail',
      'Salarié : Temps de Travail': 'Temps de Travail',
      'Julie Kervadec Stagiaire.': 'Stagiaire',
      'Marjorie de Montrévault arrive.': 'de Montrévault',
      'IMPORTANT, Rosalba': 'IMPORTANT,',
      'URGENT, Rosalba': 'URGENT,',
      'DRH, Rosalba': 'DRH,',
      'LA POSTE, Rosalba': 'LA POSTE,',
      'DE SERVICE, Rosalba': 'DE SERVICE,',
      'MERCI, Rosalba': 'MERCI,',
      'BESANCON, Rosalba': 'BESANCON,',
      'ENTRETIEN AVEC PIERRE TALTULOT EP. BELIEUX.': 'EP.',
      'Dr Paul DE LA FAX 03 84 00 11 22': 'FAX',
    };
    for (final e in temoins.entries) {
      final sortie = await _masque(e.key);
      if (e.value == 'EP.') {
        expect(sortie.contains('BELIEUX'), isFalse, reason: e.key);
      } else {
        expect(sortie, contains(e.value), reason: e.key);
      }
    }
  });
}
