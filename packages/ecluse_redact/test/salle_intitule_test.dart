import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1693 : « Salle⇥Fournisseur », en-tête d'une liste sans personne, était lu
/// comme un prénom et un nom (640 témoins sur 640). Données synthétiques.
void main() {
  Future<String> masque(String t) async {
    final r = await Ecluse.redact(t);
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
    return r.maskedText;
  }

  test('une ligne d’en-tête reste lisible', () async {
    for (final date in ['Date de contrôle', 'Livré le', 'Échéance']) {
      for (final t in [
        'Référence\tDésignation\t$date\tSalle\tFournisseur',
        'Référence\tDésignation\tSalle\tFournisseur\t$date',
        'RÉFÉRENCE\tDÉSIGNATION\t${date.toUpperCase()}\tSALLE\tFOURNISSEUR',
        'Référence\u00A0\tDésignation\t\t$date\tSalle \tFournisseur\r\n'
            'REF-120\tFauteuil\t12/03/2026\t101\tAtelier',
      ]) {
        expect(await masque(t), t);
      }
    }
  });

  // Les cas des deux sondes de #2364 : « Salle » est le nom d'une personne.
  test('hors d’une ligne d’en-tête, « Salle » reste masqué', () async {
    for (final i in [
      'Fournisseur', 'Prénom', 'Désignation', 'Référence', 'Responsable', //
    ]) {
      for (final t in [
        'Salle\t$i',
        'J\tSalle\t$i',
        'J P\tSalle\t$i',
        'M\tSalle\t$i',
        'Zelgof\tSalle\t$i',
        'J. Salle\t$i',
        'ZELGOF, Salle\t$i',
        'Salle\t$i, née le 12/03/1941',
        'Nom : Salle $i : Zelgof',
        '101\tSalle\t$i\t06 39 98 12 34',
        'Référence\tDésignation\nJ\tSalle\t$i',
      ]) {
        expect(await masque(t), isNot(contains('Salle\t$i')), reason: t);
        expect(await masque(t), isNot(contains('Salle $i')), reason: t);
      }
    }
  });

  // Sonde de #2364 : « Sallé » est un patronyme, pas l’intitulé « Salle ».
  test('« Sallé » reste masqué sur une ligne d’intitulés', () async {
    for (final nom in ['Sallé', 'Salle\u0301']) {
      final t = '$nom\tFournisseur\tÉchéance';
      expect(await masque(t), isNot(contains(nom)), reason: t);
    }
  });
}
