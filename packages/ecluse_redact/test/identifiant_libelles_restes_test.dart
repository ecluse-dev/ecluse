/// P2-1122 (décision 302) : « numéro de dossier » et « ID patient » séparés de
/// leur valeur, « numéro de compte » à préfixe (« CL-863940 ») partaient en
/// clair. Valeurs fabriquées, graine fixe.
library;

import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  final familles = <String, List<String Function(String)>>{
    'numéro de dossier éloigné': [
      (v) => 'Le numéro de dossier de M. Quorvaux est $v.',
      (v) => 'Le numéro de dossier indiqué sur le formulaire reçu : $v.',
    ],
    'ID patient éloigné': [
      (v) => 'L’ID patient de Mme Brumel est $v.',
      (v) => 'ID patient indiqué sur le bracelet : $v.',
    ],
    'numéro de compte à préfixe': [
      (v) => 'Numéro de compte : $v.',
      (v) => 'Le numéro de compte est $v.',
      (v) => 'Numéro de compte $v à créditer.',
      (v) => 'Le numéro de compte de M. Quorvaux est $v.',
    ],
  };
  const prefixes = ['CL-', 'PT-', 'RH.', 'CPT/', 'DOS-2026-'];

  for (final MapEntry(key: famille, value: tournures) in familles.entries) {
    test('$famille : 50 valeurs, 5 % en clair au plus', () async {
      final alea = Random(1122);
      final clairs = <String>[];
      for (var i = 0; i < 50; i++) {
        final nombre = '${100000 + alea.nextInt(899999)}';
        // Pour le compte, la fiche ne vise que la forme à préfixe.
        final v = famille.contains('préfixe') || i.isEven
            ? '${prefixes[i % prefixes.length]}$nombre'
            : nombre;
        final t = tournures[i % tournures.length](v);
        final r = await Ecluse.redact(t);
        expect(Ecluse.restore(r.maskedText, r.mapping), t);
        if (r.maskedText.contains(nombre)) clairs.add(t);
      }
      expect(clairs.length, lessThanOrEqualTo(2), reason: clairs.join('\n'));
    });
  }

  // Montants, quantités, dates : ce qui suit ces libellés sans être un numéro.
  test('montants, quantités et dates restent lisibles', () async {
    for (final (t, reste) in const [
      ('Le numéro de dossier est en attente : 125000 euros.', '125000 euros.'),
      ('Le numéro de dossier a été demandé le : 12/03/2026.', '12/03/2026.'),
      ('Le numéro de dossier manque pour : 3 personnes.', '3 personnes.'),
      ('Le numéro de dossier est à relire page 12.', 'page 12.'),
      ('ID patient manquant depuis : 2026-03.', '2026-03.'),
      ('L’ID patient est demandé aux 45 résidents.', '45 résidents.'),
      ('Le numéro de compte est à clôturer avant : 2026.', '2026.'),
      ('Le numéro de compte reçoit : 450000 euros.', '450000 euros.'),
      ('Le numéro de compte commence par : CL-12.', 'CL-12.'),
      ('Voir le numéro de compte, rubrique A-4.', 'rubrique A-4.'),
      ('Le numéro de dossier manque pour : 12000 personnes.', 'personnes.'),
      ('ID patient manquant pour : 45000 kg.', '45000 kg.'),
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, endsWith(reste), reason: t);
      expect(r.maskedText, isNot(contains('IDENTIFIANT')), reason: t);
    }
  });
}
