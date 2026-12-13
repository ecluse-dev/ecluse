import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Reprise 1 de #1015 (sonde, principe 0) : « prénom de la liste écrite à la
/// main + prénom INSEE inconnu de cette liste + patronyme ». Sur main, les
/// deux prénoms sont masqués ; avec l'INSEE par défaut, la paire « 2e prénom +
/// patronyme » gagnait la résolution et le 1er prénom repassait en clair.
/// Noms et phrases inventés.
void main() {
  // (phrase, nom complet attendu masqué d'un seul tenant)
  const cas = <(String, String)>[
    ('Marie Ange Dupuis est sortie.', 'Marie Ange Dupuis'),
    ('Jean Prosper Lacombe est sorti.', 'Jean Prosper Lacombe'),
    ('Anne Alba Morel est sorti ce matin.', 'Anne Alba Morel'),
    ('Pierre Constant Ferrand est sorti ce matin.', 'Pierre Constant Ferrand'),
    ('Marie Reine Barbier est sorti ce matin.', 'Marie Reine Barbier'),
    ('Louis Désiré Tessier est sorti ce matin.', 'Louis Désiré Tessier'),
    ('Paul Aimé Rolland est sorti ce matin.', 'Paul Aimé Rolland'),
    ('Claire Kenza Vasseur est sorti ce matin.', 'Claire Kenza Vasseur'),
    ('Sophie Aylin Carpentier est sorti ce matin.', 'Sophie Aylin Carpentier'),
    ('Julie Prudence Perrin est sorti ce matin.', 'Julie Prudence Perrin'),
    // Variantes : capitales et trait d'union.
    ('Mme Marie Ange DUPUIS, 80 ans.', 'Marie Ange DUPUIS'),
    ('Vu Marie-Ange Dupuis hier.', 'Marie-Ange Dupuis'),
  ];

  for (final (phrase, nom) in cas) {
    test('« $phrase » : aucun caractère masqué sur main n\'est en clair',
        () async {
      final main =
          await Ecluse.detect(phrase, prenomsInsee: PrenomsInsee.desactive);
      final tete = await Ecluse.detect(phrase);
      bool masque(List<DetectedEntity> l, int i) =>
          l.any((e) => e.start <= i && i < e.end);
      for (var i = 0; i < phrase.length; i++) {
        if (masque(main, i)) {
          expect(masque(tete, i), isTrue, reason: 'position $i en clair');
        }
      }
      // Les trois mots des dix phrases de la sonde sont masqués ensemble
      // (sur main, le patronyme restait en clair : c'est un gain).
      final r = await Ecluse.redact(phrase);
      expect(Ecluse.restore(r.maskedText, r.mapping), phrase);
      if (cas.indexOf((phrase, nom)) < 10) {
        for (final mot in nom.split(' ')) {
          expect(r.maskedText.contains(mot), isFalse, reason: 'mot en clair');
        }
        final debut = phrase.indexOf(nom);
        expect(tete.any((e) => e.start == debut && e.end == debut + nom.length),
            isTrue);
      }
    });
  }

  test('positions : « Marie Ange Dupuis » est un seul empan [0, 17[', () async {
    final e = await Ecluse.detect('Marie Ange Dupuis est sortie.');
    expect(
        e.where((x) => x.type == EntityType.nom).map((x) => (x.start, x.end)),
        [(0, 17)]);
  });

  test('désactivation explicite : identique à main', () async {
    const p = 'Marie Ange Dupuis est sortie.';
    final r = await Ecluse.redact(p, prenomsInsee: PrenomsInsee.desactive);
    expect(r.maskedText, '[NOM_1] Dupuis est sortie.');
  });
}
