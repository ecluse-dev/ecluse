# Changelog — ecluse_audit

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- Champs libres et nombres du journal filtrés et bornés pour les exports ;
  messages d'erreur fixes, sans la valeur reçue (#760).
- Le journal refuse un moteur dont un nom de détecteur n'est pas connu (#1077).
- L'export masque les comptes qui permettaient de retrouver, par
  soustraction, un effectif caché (#133).

**Ajouts.**

- Journal chaîné et horodaté, sans donnée personnelle (#54).
- Agrégat d'export pour le registre et l'AIPD (#107).
- `JournalAudit`, écritures sérialisées, et opération `secrets_refused`
  (schéma 2) (#259).
- Export AIPD (Markdown et texte) sous les trois rubriques de la CNIL ; il
  reste à valider par le responsable de traitement (#604, #621, #786).
- Refus de l'aperçu journalisés (`apercu_refus`, schéma 4), sans valeur (#1060).
- `RapportDpo.htmlLisible` : page locale en langage simple (#1051).
