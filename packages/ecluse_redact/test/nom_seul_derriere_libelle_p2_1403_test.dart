import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1403 (spec P2-1364, décision A) : un nom seul derrière « Dossier suivi
/// par : », « Référent : », « Contact : » reste en clair quand rien ne prouve le
/// formulaire. Il est désormais signalé « à vérifier » ; le texte envoyé ne
/// change pas. Noms fabriqués.
const _debut = 'mot seul derrière un libellé de suivi';

void main() {
  const tetes = ['Quor', 'Zav', 'Brel', 'Stel', 'Dru', 'Tass', 'Bris', 'Vaug'];
  const corps = ['va', 'ril', 'mo', 've', 'dri'];
  const fins = ['ux', 'lec', 'nt', 'ard', 'eau'];
  final noms = [
    for (var i = 0; i < 200; i++)
      tetes[i % 8] + corps[(i ~/ 8) % 5] + fins[(i ~/ 40) % 5]
  ];
  const libelles = [
    'Dossier suivi par',
    'Affaire suivie par',
    'Suivi par',
    'Référent',
    'Référente',
    'Contact',
    'Interlocuteur',
    'Votre interlocutrice',
    'Correspondant',
  ];

  List<String> signales(RedactResult r) => [
        for (final w in r.warnings)
          if (w.startsWith(_debut)) w
      ];

  test('200 noms seuls : signalés, position juste, jamais la valeur', () async {
    var vus = 0;
    for (var i = 0; i < noms.length; i++) {
      final nom = i.isEven ? noms[i] : noms[i].toUpperCase();
      final avant = 'Objet : demande\n${libelles[i % libelles.length]} : ';
      final r = await Ecluse.redact('$avant$nom\nMadame, Monsieur,');
      if (!r.maskedText.contains(nom)) continue;
      final w = signales(r);
      if (w.isEmpty) continue;
      vus++;
      expect(w.single, contains('1 occurrence, position ${avant.length}'));
      expect(w.single.toLowerCase(), isNot(contains(nom.toLowerCase())));
    }
    expect(vus, greaterThanOrEqualTo(190));
  });

  test('formes de ligne : suite de numéro, puce, CRLF, deux libellés',
      () async {
    for (final t in [
      'Contact : Quorvaux — 03 81 12 34 56',
      '- Référent : Quorvaux',
      'Suivi par : Quorvaux\r\nMerci.',
      'CONTACT : QUORVAUX.',
    ]) {
      expect(signales(await Ecluse.redact(t)), hasLength(1), reason: t);
    }
    final r = await Ecluse.redact('Suivi par : Quorvaux\nSuivi par : Zavrilux');
    expect(signales(r).single, contains('2 occurrences'));
  });

  test('pas de signalement : valeur ordinaire, plusieurs mots, déjà masqué',
      () async {
    for (final t in [
      'Contact : Accueil',
      'Référent : Secrétariat',
      'Contact : Service social',
      'Suivi par : la famille',
      'Contact : Quorvaux Zavrilux',
      'Contact : 03 81 12 34 56',
      'Référent : Quorvaux\nTéléphone : 03 81 12 34 56',
      'Le contact : Quorvaux reste à prévoir',
    ]) {
      expect(signales(await Ecluse.redact(t)), isEmpty, reason: t);
    }
  });

  test('le texte masqué ne change pas', () async {
    final r = await Ecluse.redact('Contact : Quorvaux');
    expect(r.maskedText, 'Contact : Quorvaux');
    expect(r.entities, isEmpty);
  });
}
