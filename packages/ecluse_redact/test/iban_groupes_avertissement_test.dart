import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-300 (décision du 26 novembre, points 0 et 1) : la garde `iban_g45`
/// retire le masquage d'un IBAN à clé fausse écrit en groupes inhabituels (de
/// trois par exemple) ; une garde ne rend jamais une donnée silencieuse, donc
/// `Ecluse.redact` le signale « à vérifier », sans la valeur. Tous les textes
/// sont synthétiques, clé volontairement fausse.
void main() {
  const trois = 'FR2 427 142 872 699 64N 177 449 410';
  const troisApresCle = 'FR24 271 428 726 996 4N1 774 494 10';
  const inhabituel = 'FR24 27 1428 7269 964N 1774 49410';
  const quatre = 'FR24 2714 2872 6996 4N17 7449 410';
  final motif = RegExp(r'IBAN à clé fausse.*non masqué.*à vérifier');

  Iterable<String> avertissements(RedactResult r) =>
      r.warnings.where(motif.hasMatch);

  test('groupes de trois : masqués en entier, sans avertissement (P2-672)',
      () async {
    for (final iban in [trois, troisApresCle]) {
      final r = await Ecluse.redact('Merci de recopier $iban dans la case.');
      final ibans = r.entities.where((e) => e.type == EntityType.iban);
      expect(ibans, hasLength(1), reason: iban);
      expect(r.maskedText, isNot(contains(iban.split(' ').last)));
      expect(avertissements(r), isEmpty, reason: iban);
    }
  });

  test('groupement inhabituel : non masqué, avertissement sans la valeur',
      () async {
    final texte = 'Merci de recopier $inhabituel dans la case prévue.';
    final r = await Ecluse.redact(texte);
    expect(r.entities.where((e) => e.type == EntityType.iban), isEmpty);
    final a = avertissements(r).toList();
    expect(a, hasLength(1));
    expect(a.single, contains('1 occurrence'));
    for (final morceau in inhabituel.split(' ')) {
      expect(a.single, isNot(contains(morceau)));
    }
  });

  test('compte et positions de plusieurs occurrences', () async {
    final r = await Ecluse.redact('Pièce $inhabituel puis pièce $inhabituel.');
    final a = avertissements(r).toList();
    expect(a, hasLength(1));
    expect(a.single, contains('2 occurrences'));
  });

  test('groupes de quatre : masqué en entier, pas d\'avertissement de garde',
      () async {
    final r = await Ecluse.redact("L'IBAN $quatre a été refusé.");
    expect(r.entities.where((e) => e.type == EntityType.iban), hasLength(1));
    expect(avertissements(r), isEmpty);
  });

  test('texte sans IBAN : rien', () async {
    final r = await Ecluse.redact('Réunion lundi à 14 h, salle 3.');
    expect(avertissements(r), isEmpty);
  });

  test(
      'avec un libellé (« IBAN : »), le libellé fort couvre tout : pas de '
      'signalement', () async {
    // Limite écrite dans `LIMITES.md` : la garde ne regarde pas le libellé ;
    // c'est le libellé fort qui masque ici le groupement inhabituel en entier,
    // donc rien à signaler.
    final r = await Ecluse.redact('IBAN : $inhabituel');
    expect(r.maskedText, isNot(contains('49410')));
    expect(avertissements(r), isEmpty);
  });
}
