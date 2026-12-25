import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-1092, règle 3 : ce que la lecture à distance ne prend pas. Valeurs
// inventées.

void main() {
  test('années, références, colis, soldes : pas une carte', () async {
    for (final t in [
      'Visa : 2024 2025 2026 2027',
      'Visa 1999 2000 2001 2002',
      'Amex relevé 01.2026 02.2026 03.2026',
      'La carte bancaire, colis 306984157755445',
      'Carte bancaire - IMEI : 943660975945296',
      'Visa / Numéro de suivi : 7295336397110',
      'Carte bancaire - Référence : 63686339237016',
      'Carte bancaire, réf. 63686339237016',
      'Carte bancaire plafond 1 500 2 000 3 000 4 000',
      'Visa : solde 1 250 000 000 000 dollars',
      'Carte de crédit : 1 250 000 000 000 dollars',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, isNot(contains('CARTE_BANCAIRE')), reason: t);
    }
  });

  test('autour de la règle : la carte reste masquée', () async {
    for (final t in [
      // Le mot n'est pas juste devant la valeur.
      'Carte bancaire (plafond relevé) : 416 79840 58 208030',
      'Visa, référence du titulaire inconnue : 416 79840 58 208030',
      // Une année parmi d'autres groupes.
      'Visa : 2024 79840 58 208030',
      'Carte de crédit 4167 2025 4058 2030',
      // Clé juste : lue sans la lecture à distance, comme avant P2-1080.
      'Visa référence 4970101234567893',
      'Visa : 416 79840 58 208030 solde nul',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, contains('[CARTE_BANCAIRE_1]'), reason: t);
    }
  });
}
