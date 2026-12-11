import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Reprise de #929 (P2-544) : les 5 régressions de la sonde. L'empan
/// `etablissement` prolongé absorbait le prénom ; la résolution des
/// chevauchements gardait l'établissement et abandonnait l'entité `nom` : le
/// nom de famille sortait en clair. Textes synthétiques. Chemin testé :
/// `Ecluse.redact` (ce que reçoit le LLM). ⍽ = espace insécable (U+00A0).
void main() {
  const nbsp = ' ';
  final cas = <(String, String)>[
    ('ehpad entre ognon et marie ferrandou a signé.', 'ferrandou'),
    ('elle vit au clinique val${nbsp}jean ferrandou présent.', 'ferrandou'),
    ('elle vit au centre la source${nbsp}jean ferrandou présent.', 'ferrandou'),
    (
      'elle vit au hôpital les cèdres${nbsp}jean ferrandou présent.',
      'ferrandou'
    ),
    ('ELLE VIT AU CENTRE LA SOURCE${nbsp}JEAN FERRANDOU PRÉSENT.', 'FERRANDOU'),
  ];
  for (final (texte, nom) in cas) {
    test('le nom de famille reste masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }
}
