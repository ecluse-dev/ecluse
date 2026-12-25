/// P2-1101 (décision 296) : les numéros que la sonde de #1669 a vus redevenir
/// lisibles restent masqués. La fiche s'est arrêtée sans changer le détecteur
/// (voir la PR) ; ce test garde les cas pour une reprise. Données inventées.
library;

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Texte, et les suites de chiffres qui ne doivent pas en sortir.
const sonde = <(String, List<String>)>[
  ('Le numéro de client est le 4458123 %.', ['4458123']),
  ('Le numéro de client est le 4458123 k€.', ['4458123']),
  ('Le numéro de client est le 4458123 M€.', ['4458123']),
  ('Le numéro de client est le 4458123 millions.', ['4458123']),
  ('Le numéro de client est le 4458123 milliards.', ['4458123']),
  ('Le numéro de client est le 4458123 kg.', ['4458123']),
  ('Le numéro de client est le 4458123 km.', ['4458123']),
  ('Le numéro de client est le 4458123 heures.', ['4458123']),
  ('Le numéro de client est le 4458123 jours.', ['4458123']),
  ('Le numéro de client est le 4458123 mois.', ['4458123']),
  ('Le numéro de client est le 4458123 ans.', ['4458123']),
  ('Le numéro de client est le 4458123 points.', ['4458123']),
  ('Le numéro de client est le 4458123 dossiers.', ['4458123']),
  ('Le numéro de client est le 4458123 personnes.', ['4458123']),
  ('Le numéro de client est le 4458123 agents.', ['4458123']),
  ('Le numéro de client est le 4458123 salariés.', ['4458123']),
  ('Le numéro de client est le 4458123 clients.', ['4458123']),
  ('Le numéro de client est le 4458123 patients.', ['4458123']),
  ('Le numéro de client est le 4458123 résidents.', ['4458123']),
  ('Le numéro de client est le 4458123 habitants.', ['4458123']),
  ('Le numéro de client est le 4458123 bénéficiaires.', ['4458123']),
  ('Le numéro de client est le 4458123 assurés.', ['4458123']),
  ('Le numéro de client est le 4458123 exemplaires.', ['4458123']),
  ('Le numéro de client est le 4458123 feuilles.', ['4458123']),
  ('Le numéro de client est le 4458123 pages.', ['4458123']),
  ('Le numéro de client est le 4458123 factures.', ['4458123']),
  ('Le numéro de client est le 4458123 documents.', ['4458123']),
  ('Le numéro de client est le 4458123 transactions.', ['4458123']),
  ('Le numéro de client est le 4458123 demandes.', ['4458123']),
  ('Le numéro de client est le 4458123 actes.', ['4458123']),
  ('Le numéro de client est le 4458123 places.', ['4458123']),
  ('Le numéro de client est le 4458123 unités.', ['4458123']),
  ('Le numéro de client est le 4458123 lignes.', ['4458123']),
  ('Le numéro de client est le 4458123 Patients : Mme Perrin', ['4458123']),
  ('Le numéro de client est le 4458123 Agents : Paul Girard', ['4458123']),
  ('Le numéro de client est le 4458123 Documents : carte vitale', ['4458123']),
  ('Le numéro de client est le 4458123 Demandes : néant', ['4458123']),
  ('Le numéro de client est le 4458123 Actes : 3', ['4458123']),
  ('Le numéro de client est le 4458123 Places : Vesoul', ['4458123']),
  ('Le numéro de client est le 4458123 Lignes : 2', ['4458123']),
  ('Le numéro de client est le 4458123 Transactions : aucune', ['4458123']),
  ('Le numéro de client est le 4458123 Factures : 2', ['4458123']),
  ('Le numéro de client est le 4458123 Points : 40', ['4458123']),
  ('Le numéro de client est le 4458123 Mois : mars', ['4458123']),
  ('Le numéro de client est le 4458123 Jours : lundi', ['4458123']),
  ('Le numéro de client est le 4458123 Heures : 35', ['4458123']),
  ('Le numéro de client est le 4458123 Ans : 4', ['4458123']),
  ('Le numéro de client est le 4458123 Pages : 2', ['4458123']),
  ('Le numéro de client est le 4458123 KM : 12', ['4458123']),
  ('Le numéro de client est le 4458123 Résidents : Jean Faivre', ['4458123']),
  ('Le numéro de client est le 4458123\u00A0patients', ['4458123']),
  ('Le numéro de client est le 4458123 PATIENTS', ['4458123']),
  ('Le numéro de client est le 4458123 pages’ Perrin', ['4458123']),
  ('Le numéro de client est le 4458123 salariés de Mme Perrin', ['4458123']),
  (
    'Le numéro de client est le 4458123 agents référents : Paul Girard',
    ['4458123']
  ),
  (
    'Le matricule du salarié est le 882134 agents de nuit, Paul Girard.',
    ['882134']
  ),
  (
    'Le matricule du salarié Jean Faivre est le 882134 Résidents concernés : 12',
    ['882134']
  ),
  (
    'Son numéro de passeport associé est le 4458123 jours après la demande.',
    ['4458123']
  ),
  ('Le numéro de client est le 4458123 125 euros.', ['4458123']),
  ('Le numéro de client est le 4458123 100 patients suivis', ['4458123']),
  ('Le matricule du salarié est le 882134 350 heures au compteur', ['882134']),
  ('Le matricule du salarié (4458123) agents.', ['4458123']),
  ('Le numéro de client (4458123) patients, Mme Perrin.', ['4458123']),
  ('Le numéro de client (4458123) patients\nMme Perrin', ['4458123']),
  ('Le numéro de client (4458123) dossiers', ['4458123']),
  ('Le matricule (882134) heures, puis Paul Girard.', ['882134']),
  ('Le numéro de client (4458123) Factures ; à payer', ['4458123']),
  ('Le numéro de client (4458123) Actes.', ['4458123']),
  ('Le numéro de client (4458123) places!', ['4458123']),
  ('Le numéro de client (4458123)\u00A0pages, voir annexe', ['4458123']),
  ('Le numéro de compte du client (4458123) EUR.', ['4458123']),
  ('Le numéro de passeport (4458123) Demandes, Vesoul', ['4458123']),
  ('Le numéro de client de Mme Perrin (4458123) points.', ['4458123']),
  ('Le numéro de client est le 4000000.', ['4000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 4000000',
    ['4000000']
  ),
  ('Le numéro de client est le 12000000.', ['12000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 12000000',
    ['12000000']
  ),
  ('Le numéro de compte bancaire de Lucie Maillard est le 45 000 000', ['000']),
  ('Le numéro de client est le 38.000.000.', ['000']),
  ('Le numéro de compte bancaire de Lucie Maillard est le 38.000.000', ['000']),
  ('Le numéro de client est le 1000000.', ['1000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 1000000',
    ['1000000']
  ),
  ('Le numéro de compte bancaire de Lucie Maillard est le 7 000 000', ['000']),
  ('Le numéro de client est le 4458000000.', ['4458000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 4458000000',
    ['4458000000']
  ),
  ('Le numéro de client est le 100000000.', ['100000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 100000000',
    ['100000000']
  ),
  ('Le numéro de client est le 30001000000.', ['30001000000']),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 30001000000',
    ['30001000000']
  ),
  (
    'Le numéro de compte bancaire de Lucie Maillard est le 1 850 000 000',
    ['000', '850']
  ),
  ('Le matricule du salarié est le 2000000, Paul Girard.', ['2000000']),
  (
    'Son numéro de passeport associé est le 990 000 000, M. Faivre.',
    ['000', '990']
  ),
  (
    'Le numéro de sécurité sociale de Mme Perrin est : 185000000',
    ['185000000']
  ),
  ('Le numéro de client au titre solde : 4458123', ['4458123']),
  ('Le numéro de client au titre montant : 4458123', ['4458123']),
  ('Le numéro de client au titre total : 4458123', ['4458123']),
  ('Le numéro de client au titre somme : 4458123', ['4458123']),
  ('Le numéro de client au titre prix : 4458123', ['4458123']),
  ('Le numéro de client au titre balance : 4458123', ['4458123']),
  ('Le numéro de client au titre amount : 4458123', ['4458123']),
  ('Le numéro de client au titre découvert : 4458123', ['4458123']),
  ('Le numéro de client au titre Total : 4458123', ['4458123']),
  ('Le numéro de client au titre SOMME : 4458123', ['4458123']),
  ('Le numéro de client au titre Prix : 4458123', ['4458123']),
  ('Le numéro de client au titre Balance : 4458123', ['4458123']),
  ('Le numéro de client de Mme Total est : 4458123', ['4458123']),
  ('Le matricule du salarié M. TOTAL : 882134', ['882134']),
  ('Le numéro de client de Mme Prix est : 4458123', ['4458123']),
  ('Le matricule du salarié M. PRIX : 882134', ['882134']),
  ('Le numéro de client de Mme Somme est : 4458123', ['4458123']),
  ('Le matricule du salarié M. SOMME : 882134', ['882134']),
  ('Le numéro de client de Mme Solde est : 4458123', ['4458123']),
  ('Le matricule du salarié M. SOLDE : 882134', ['882134']),
  ('Le numéro de client de Mme Balance est : 4458123', ['4458123']),
  ('Le matricule du salarié M. BALANCE : 882134', ['882134']),
  ('Le numéro de client de Mme Montant est : 4458123', ['4458123']),
  ('Le matricule du salarié M. MONTANT : 882134', ['882134']),
  ('Le numéro de client de Mme Découvert est : 4458123', ['4458123']),
  ('Le matricule du salarié M. DÉCOUVERT : 882134', ['882134']),
  ('Le numéro de client chez Total est : 4458123', ['4458123']),
  ('Le numéro de client de la Somme est : 4458123', ['4458123']),
  ('Le numéro de client, département Somme : 4458123', ['4458123']),
  ('Le numéro de client pour le solde est : 4458123', ['4458123']),
  ('Le numéro de client à la caisse du prix à : 4458123', ['4458123']),
  ('Le matricule de Paul Prix est : 882134', ['882134']),
  ('Le numéro de client, montant est 4458123', ['4458123']),
  (
    'Le numéro de client est connu, le total est : 48250 pour Jean Faivre.',
    ['48250']
  ),
];

void main() {
  test('sonde de #1669 : les numéros restent masqués', () async {
    final clairs = <int>[];
    for (var i = 0; i < sonde.length; i++) {
      final (texte, numeros) = sonde[i];
      final sortie = (await Ecluse.redact(texte)).maskedText;
      if (numeros.any(sortie.contains)) clairs.add(i);
    }
    expect(clairs, isEmpty, reason: 'positions dans la liste');
  });
}
