import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-377 : « NOM, Prénom » dont le patronyme est en capitales, suivi d'une
/// phrase qui continue. Avant correction, le prénom seul était masqué et le
/// patronyme restait en clair. Les cas sont synthétiques.
void main() {
  const fuites = <String, String>{
    'VERDIER, Sophie est suivie par le Dr Lambert.': 'VERDIER',
    'Reçu DUPRAT, Marc ce matin.': 'DUPRAT',
    'VERDIER, Sophie a été vue hier.': 'VERDIER',
    'Patient : MARTIN, Paul sera revu le 12/03/2026.': 'MARTIN',
    'Bonjour. LEFEBVRE, Marie ; sortie lundi.': 'LEFEBVRE',
    'Mme DUBOIS, Claire est arrivée.': 'DUBOIS',
    'Admis :\nGIRARD, Thomas est calme.': 'GIRARD',
    'DE LA FONTAINE, Hélène est suivie.': 'FONTAINE',
    'LE GALL, Nadine est suivie.': 'GALL',
    'MARTIN-DUPUIS, Julie est suivie.': 'MARTIN-DUPUIS',
    'Vu BERTRAND, Pierre pour un bilan.': 'BERTRAND',
    'Dossier de ROUSSEAU, Camille remis à la famille.': 'ROUSSEAU',
  };

  for (final e in fuites.entries) {
    test('patronyme masqué : ${e.key.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, isNot(contains(e.value)), reason: r.maskedText);
    });
  }

  const temoins = <String>[
    'CHU, Service de médecine interne.',
    'URGENT, Merci de rappeler la famille.',
    'NB, Voir le dossier du patient.',
    'ATTENTION, Rappel du protocole demain.',
  ];

  for (final t in temoins) {
    test('témoin inchangé : $t', () async {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t, reason: r.maskedText);
    });
  }

  // Mot-cadre en capitales devant un prénom : le prénom est masqué (comme
  // avant), le mot-cadre reste lisible.
  for (final e in const {
    'IMPORTANT, Pierre est attendu.': 'IMPORTANT',
    'HIER, Marc est venu.': 'HIER',
  }.entries) {
    test('mot-cadre conservé : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, contains(e.value), reason: r.maskedText);
    });
  }

  // Régressions relevées par la sonde sur #677 : une adresse ou un établissement en
  // capitales avant « , Prénom » doit rester masqué comme sur `main`.
  const adressesEtEtablissements = <String, String>{
    '12 RUE DES LILAS, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    'EHPAD LES TILLEULS, Marie est référente.':
        '[ETABLISSEMENT_1], [NOM_1] est référente.',
    'Adresse : 4 AVENUE FOCH, Paul y vit.':
        'Adresse : [ADRESSE_1], [NOM_1] y vit.',
    '12 RUE DES LILAS, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    '25000 BESANÇON, Marc est arrivé.': '[ADRESSE_1], [NOM_1] est arrivé.',
    'Domicile : 3 IMPASSE DU MOULIN, Julie vit seule.':
        'Domicile : [ADRESSE_1], [NOM_1] vit seule.',
    '3 IMPASSE DU MOULIN, Julie vit seule avec Paul.':
        '[ADRESSE_1], [NOM_1] vit seule avec [NOM_2].',
    'CHU DE BESANÇON, Paul est interne.':
        '[ETABLISSEMENT_1], [NOM_1] est interne.',
    'Résidence LES GLYCINES, Odile a chuté.':
        '[ETABLISSEMENT_1], [NOM_1] a chuté.',
    'Adresse : 4 AVENUE FOCH, Paul TESSIER y vit.':
        'Adresse : [ADRESSE_1], [NOM_1] y vit.',
    "Vit au 7 CHEMIN DES PRÉS, Odile Branchu l'accompagne.":
        "Vit au [ADRESSE_1], [NOM_1] l'accompagne.",
    '39100 DOLE, Julie est arrivée.': '[ADRESSE_1], [NOM_1] est arrivée.',
    '70000 VESOUL, Pierre Girard est arrivé.':
        '[ADRESSE_1], [NOM_1] est arrivé.',
    'Né à 90000 BELFORT, Paul est suivi.':
        'Né à [ADRESSE_1], [NOM_1] est suivi.',
    'EHPAD LES TILLEULS, Marie Girard est référente.':
        '[ETABLISSEMENT_1], [NOM_1] est référente.',
    'CHU DE BESANÇON, Paul Girard est interne.':
        '[ETABLISSEMENT_1], [NOM_1] est interne.',
    '12 RUE DES LILAS 25000 BESANÇON, Marc y vit.':
        '[ADRESSE_1], [NOM_1] y vit.',
  };

  // Faux positifs relevés par la sonde : un mot courant, un sigle ou une commune en
  // capitales n'est pas un patronyme. Seul le prénom est masqué, comme sur `main`.
  const motsCourants = <String, String>{
    'SAMU, Marc doit rappeler la famille.':
        'SAMU, [NOM_1] doit rappeler la famille.',
    'APRÈS-MIDI, Marc doit rappeler la famille.':
        'APRÈS-MIDI, [NOM_1] doit rappeler la famille.',
    'MIDI, Paul doit rappeler la famille.':
        'MIDI, [NOM_1] doit rappeler la famille.',
    'NUIT, Claire doit rappeler la famille.':
        'NUIT, [NOM_1] doit rappeler la famille.',
    'SORTIE, Marie doit rappeler la famille.':
        'SORTIE, [NOM_1] doit rappeler la famille.',
    'OBJET, Pierre doit rappeler la famille.':
        'OBJET, [NOM_1] doit rappeler la famille.',
    'CONSIGNE, Paul doit rappeler la famille.':
        'CONSIGNE, [NOM_1] doit rappeler la famille.',
    'TRANSMISSIONS, Julie doit rappeler la famille.':
        'TRANSMISSIONS, [NOM_1] doit rappeler la famille.',
    'RAS, Marc doit rappeler la famille.':
        'RAS, [NOM_1] doit rappeler la famille.',
    'VU, Pierre doit rappeler la famille.':
        'VU, [NOM_1] doit rappeler la famille.',
    'FAIT, Claire doit rappeler la famille.':
        'FAIT, [NOM_1] doit rappeler la famille.',
    'RDV, Paul doit rappeler la famille.':
        'RDV, [NOM_1] doit rappeler la famille.',
    'TEL, Marie doit rappeler la famille.':
        'TEL, [NOM_1] doit rappeler la famille.',
    'JANVIER, Claire doit rappeler la famille.':
        'JANVIER, [NOM_1] doit rappeler la famille.',
    'SUITE, Pierre doit rappeler la famille.':
        'SUITE, [NOM_1] doit rappeler la famille.',
    'BILAN, Julie doit rappeler la famille.':
        'BILAN, [NOM_1] doit rappeler la famille.',
    'MÉDECIN, Paul doit rappeler la famille.':
        'MÉDECIN, [NOM_1] doit rappeler la famille.',
    'ÉQUIPE, Claire doit rappeler la famille.':
        'ÉQUIPE, [NOM_1] doit rappeler la famille.',
    'BLOC, Marc doit rappeler la famille.':
        'BLOC, [NOM_1] doit rappeler la famille.',
    'SOIRÉE, Marc doit rappeler la famille.':
        'SOIRÉE, [NOM_1] doit rappeler la famille.',
    'WEEK-END, Paul doit rappeler la famille.':
        'WEEK-END, [NOM_1] doit rappeler la famille.',
    'REPAS, Claire doit rappeler la famille.':
        'REPAS, [NOM_1] doit rappeler la famille.',
    'VISITE, Pierre doit rappeler la famille.':
        'VISITE, [NOM_1] doit rappeler la famille.',
    'TRAITEMENT, Marc doit rappeler la famille.':
        'TRAITEMENT, [NOM_1] doit rappeler la famille.',
    'PRIORITÉ, Julie doit rappeler la famille.':
        'PRIORITÉ, [NOM_1] doit rappeler la famille.',
    'ENTRÉE, Paul doit rappeler la famille.':
        'ENTRÉE, [NOM_1] doit rappeler la famille.',
    'ADMISSION, Claire doit rappeler la famille.':
        'ADMISSION, [NOM_1] doit rappeler la famille.',
    'FAMILLE, Marie doit rappeler la famille.':
        'FAMILLE, [NOM_1] doit rappeler la famille.',
    'CHUTE, Paul doit rappeler la famille.':
        'CHUTE, [NOM_1] doit rappeler la famille.',
    'CR, Marie doit rappeler la famille.':
        'CR, [NOM_1] doit rappeler la famille.',
    'TODO, Pierre doit rappeler la famille.':
        'TODO, [NOM_1] doit rappeler la famille.',
    'ACCUEIL, Julie doit rappeler la famille.':
        'ACCUEIL, [NOM_1] doit rappeler la famille.',
    "AUJOURD'HUI, Marc est sorti.": "AUJOURD'HUI, [NOM_1] est sorti.",
    'AUJOURD’HUI, Marc est sorti.': 'AUJOURD’HUI, [NOM_1] est sorti.',
    'BESANÇON, Marc est arrivé.': 'BESANÇON, [NOM_1] est arrivé.',
    'Service GÉRIATRIE, Julie est référente.':
        'Service GÉRIATRIE, [NOM_1] est référente.',
  };

  for (final e in adressesEtEtablissements.entries) {
    test('fin d\'adresse ou d\'établissement : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), e.key);
    });
  }

  for (final e in motsCourants.entries) {
    test('mot courant en capitales : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }

  // 2e rapport de la sonde sur #677 (27 régressions) : l'entité du prénom reste
  // celle de `main` et le mot en capitales n'est jamais posé sur un courriel,
  // une adresse ou un code postal voisin. La sortie attendue est celle de `main`.
  const voisinsInchanges = <String, String>{
    'PAUL.GIRARD@EXEMPLE.FR, Sophie est suivie.':
        '[EMAIL_1], [NOM_1] est suivie.',
    'Contact : VERDIER@EXEMPLE.FR, Sophie répondra.':
        'Contact : [EMAIL_1], [NOM_1] répondra.',
    'contact@EXEMPLE.FR, Sophie est joignable.':
        '[EMAIL_1], [NOM_1] est joignable.',
    's.verdier@exemple.FR, Paul répondra.': '[EMAIL_1], [NOM_1] répondra.',
    'MAIL : S.VERDIER@EXEMPLE.COM, Paul répondra.':
        'MAIL : [EMAIL_1], [NOM_1] répondra.',
    'Courriel S.VERDIER@EXEMPLE.FR, Paul a répondu hier.':
        'Courriel [EMAIL_1], [NOM_1] a répondu hier.',
    'VERDIER@EXEMPLE.FR, Sophie Martin répondra.':
        '[EMAIL_1], [NOM_1] répondra.',
    'CONTACT@EXEMPLE.FR, Sophie Martin répondra.':
        '[EMAIL_1], [NOM_1] répondra.',
    's.verdier@exemple.FR, Paul Girard répondra.':
        '[EMAIL_1], [NOM_1] répondra.',
    'PAUL.GIRARD@EXEMPLE.FR, Sophie Martin est suivie.':
        '[EMAIL_1], [NOM_1] est suivie.',
    'Tél. 06 12 34 56 78 - S.VERDIER@EXEMPLE.FR, Paul est joignable.':
        'Tél. [TELEPHONE_1] - [EMAIL_1], [NOM_1] est joignable.',
    '12 bis rue des LILAS, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12 ter rue des LILAS, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12 B rue des LILAS, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12, rue des LILAS, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12 rue de l\'ÉGLISE, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12 rue de l’ÉGLISE, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    '12 rue d\'ALSACE, Marc y habite seul.':
        '[ADRESSE_1], [NOM_1] y habite seul.',
    'Mme VERDIER habite 12 rue d\'ALSACE, Marc aussi.':
        '[NOM_1] habite [ADRESSE_1], [NOM_2] aussi.',
    '12 bis rue des LILAS, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    '12 ter rue des LILAS, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    '12, rue des LILAS, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    '12 rue de l\'ÉGLISE, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    '12 rue d\'ALSACE, Marc Tessier y habite.':
        '[ADRESSE_1], [NOM_1] y habite.',
    'CP25290 MONTFAUCON, Marc est arrivé.':
        'CP[ADRESSE_1], [NOM_1] est arrivé.',
    'CP25290 MONTFAUCON, Marc Tessier est arrivé.':
        'CP[ADRESSE_1], [NOM_1] est arrivé.',
    '52000 SAINT MARTIN LES LONGEAU SUR MARNE, Marc est arrivé.':
        '[ADRESSE_1], [NOM_1] est arrivé.',
  };

  for (final e in voisinsInchanges.entries) {
    test('voisin inchangé : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }

  // 48 mots du texte de soin devant « , Prénom » : le mot reste lisible, seul
  // le prénom est masqué (sortie de `main`).
  for (final mot in const [
    'DIAGNOSTIC',
    'CONCLUSION',
    'ANTÉCÉDENTS',
    'EXAMEN',
    'PLAN',
    'CADRE',
    'INTERNE',
    'PATIENT',
    'RÉSIDENT',
    'USAGER',
    'CONTEXTE',
    'DEMANDE',
    'PROJET',
    'COMPORTEMENT',
    'SOMMEIL',
    'DOULEUR',
    'TOILETTE',
    'DESTINATAIRE',
    'COPIE',
    'PJ',
    'CMP',
    'CATTP',
    'HDJ',
    'SSR',
    'USLD',
    'EMG',
    'DOLE',
    'VESOUL',
    'PONTARLIER',
    'FRANCE',
    'HUMEUR',
    'ALIMENTATION',
    'HYGIÈNE',
    'PRÉSENTS',
    'ORDRE',
    'DATE',
    'LIEU',
    'HEURE',
    'NOTA',
    'RÉF',
    'APPEL',
    'RÉUNION',
    'STAFF',
    'PSY',
    'KINÉ',
    'AIDE',
    'PROTOCOLE',
    'CONTRÔLE'
  ]) {
    test('mot de soin lisible : $mot', () async {
      final r = await Ecluse.redact('$mot, Marc doit rappeler la famille.');
      expect(r.maskedText, '$mot, [NOM_1] doit rappeler la famille.',
          reason: r.maskedText);
    });
  }

  // Le patronyme est une entité distincte : le prénom garde son jeton propre
  // et la restauration redonne le texte d'origine.
  test('patronyme et prénom : jetons distincts, restauration exacte', () async {
    const texte = 'VERDIER, Sophie est suivie par le Dr Lambert.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('VERDIER')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });
}
