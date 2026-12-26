import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1157 : le mot de métier d'une raison sociale n'est pas appris comme
/// patronyme par le dossier. Textes inventés.
Future<String> _pieceSuivante(String premiere, String suivante) async {
  final dossier = Dossier();
  addTearDown(dossier.fermer);
  await Ecluse.redact(premiere, dossier: dossier);
  return (await Ecluse.redact(suivante, dossier: dossier)).maskedText;
}

void main() {
  const metiers = [
    'Menuiserie', 'Garage', 'Boulangerie', 'Pharmacie', 'Boucherie', //
    'Ambulances', 'Transports', 'Entreprise', 'Société', 'Blanchisserie', //
    'Plomberie', 'Carrosserie', 'Électricité', 'Peinture', 'Maçonnerie', //
    'Imprimerie', 'Librairie', 'Fleuriste', 'Traiteur', 'Laboratoire', //
    'Cabinet', 'Agence', 'Maison', 'Atelier', 'Ferme', 'Domaine', 'Hôtel', //
    'Restaurant', 'Charpente', 'Serrurerie', 'Toiture', 'Paysages', //
    'Jardinerie', 'Optique', 'Coiffure', 'Taxi', 'Auto-école', 'Scierie', //
    'Fromagerie', 'Coopérative',
  ];

  for (final metier in metiers) {
    test('$metier : ni repris, ni repris en minuscules', () async {
      for (final premiere in [
        'Nom client;Ville\n$metier Lambert;Dole',
        'Nom client : $metier Lambert',
        'NOM CLIENT;VILLE\n${metier.toUpperCase()} LAMBERT;DOLE',
      ]) {
        final masquee = (await Ecluse.redact(premiere)).maskedText;
        expect(masquee.toLowerCase(), isNot(contains('lambert')));

        expect(
          await _pieceSuivante(
              premiere, 'La livraison de $metier est prévue jeudi.'),
          contains(metier),
        );
        expect(
          await _pieceSuivante(
              premiere, 'La ${metier.toLowerCase()} passe jeudi.'),
          contains(metier.toLowerCase()),
        );
        expect(await _pieceSuivante(premiere, 'Vu Lambert hier.'),
            isNot(contains('Lambert')));
      }
    });
  }

  test('derrière une civilité, le patronyme homonyme reste appris', () async {
    expect(
      await _pieceSuivante('M. Maison est arrivé ce matin.', 'Vu Maison hier.'),
      isNot(contains('Maison')),
    );
  });
}
