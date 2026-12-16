import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-638 : avant l'envoi, l'aperçu liste les détections refusées (type,
/// nombre) et fournit un avertissement sans aucune valeur.
const _texte = 'Mme Sophie Verdier, née le 12/03/1950, joignable au '
    '01 99 00 12 34. Contact : sophie.verdier@example.fr';

void main() {
  test('aucun refus : pas d\'avertissement', () async {
    final p = await Apercu.propose(_texte);
    expect(Apercu.avertissement(p, const DecisionApercu()), isNull);
  });

  test('refus : comptes par type et message sans valeur', () async {
    final p = await Apercu.propose(_texte);
    final noms = p.entites.where((e) => e.type == EntityType.nom).toList();
    final tel = p.entites.firstWhere((e) => e.type == EntityType.telephone);
    final a = Apercu.avertissement(
        p, DecisionApercu(refusees: {for (final n in noms) n.id, tel.id}))!;
    expect(a.parType, {EntityType.nom: noms.length, EntityType.telephone: 1});
    expect(a.total, noms.length + 1);
    expect(a.message, contains('en clair'));
    expect(a.message, contains('nom'));
    expect(a.message, contains('telephone'));
    for (final e in p.entites) {
      expect(a.message, isNot(contains(e.valeur)), reason: e.type.name);
      expect(a.toString(), isNot(contains(e.valeur)));
    }
    expect(a.message, isNot(contains('Verdier')));
  });

  test('l\'avertissement ne dépend pas des ajouts', () async {
    final p = await Apercu.propose(_texte);
    final nom = p.entites.firstWhere((e) => e.type == EntityType.nom);
    final a = Apercu.avertissement(
        p,
        DecisionApercu(
            refusees: {nom.id},
            ajouts: const [AjoutManuel(0, 3, EntityType.nom)]));
    expect(a!.total, 1);
  });

  test('identifiant inconnu : refus explicite, sans la valeur', () async {
    final p = await Apercu.propose(_texte);
    expect(() => Apercu.avertissement(p, const DecisionApercu(refusees: {99})),
        throwsA(isA<ApercuException>()));
    expect(() => Apercu.avertissement(p, const DecisionApercu(refusees: {-1})),
        throwsA(isA<ApercuException>()));
  });

  test('n\'a aucun effet de bord : applique donne le même résultat', () async {
    final dossier = Dossier();
    final p = await Apercu.propose(_texte, dossier: dossier);
    final nom = p.entites.firstWhere((e) => e.type == EntityType.nom);
    final d = DecisionApercu(refusees: {nom.id});
    Apercu.avertissement(p, d);
    final r =
        await Apercu.applique(p, d, texteAEnvoyer: _texte, dossier: dossier);
    expect(r.maskedText, contains(nom.valeur));
  });
}
