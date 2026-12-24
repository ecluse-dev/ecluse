import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Aperçu avec masquage étendu (P2-1037). Données inventées.
void main() {
  const texte = 'Mme Quorvaux sera reçue le 12 mars 2026 à 14h30.';

  group('Apercu.propose(etendu:)', () {
    test('sans famille, propose ce que propose main', () async {
      final sans = await Apercu.propose(texte);
      final vide = await Apercu.propose(texte, etendu: const {});
      final types = [for (final e in vide.entites) e.type];
      expect(types, [for (final e in sans.entites) e.type]);
      expect(types, isNot(contains(EntityType.date)));
      expect(vide.etendu, isEmpty);
    });

    test('chaque famille demandée, et elle seule, est proposée', () async {
      final p =
          await Apercu.propose(texte, etendu: const {FamilleEtendue.dates});
      final types = [for (final e in p.entites) e.type];
      expect(types, contains(EntityType.date));
      expect(types, isNot(contains(EntityType.heure)));
      expect(p.etendu, {FamilleEtendue.dates});
    });

    test('applique masque comme redact, et la restauration est exacte',
        () async {
      const familles = {FamilleEtendue.dates, FamilleEtendue.heures};
      final p = await Apercu.propose(texte, etendu: familles);
      final r = await Apercu.applique(p, const DecisionApercu(),
          texteAEnvoyer: texte);
      final direct = await Ecluse.redact(texte, etendu: familles);
      expect(r.maskedText, direct.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });

    test('avec un dossier, même résultat', () async {
      final dossier = Dossier();
      final p = await Apercu.propose(texte,
          dossier: dossier, etendu: const {FamilleEtendue.heures});
      final r = await Apercu.applique(p, const DecisionApercu(),
          dossier: dossier, texteAEnvoyer: texte);
      expect(r.maskedText, contains('[HEURE_1]'));
      expect(r.maskedText, contains('12 mars 2026'));
      dossier.fermer();
    });

    test('l\'ensemble porté ne suit pas les changements de l\'appelant',
        () async {
      final familles = {FamilleEtendue.dates};
      final attente = Apercu.propose(texte, etendu: familles);
      familles.clear();
      final p = await attente;
      expect(p.etendu, {FamilleEtendue.dates});
      expect(() => p.etendu.add(FamilleEtendue.heures), throwsUnsupportedError);
    });
  });
}
