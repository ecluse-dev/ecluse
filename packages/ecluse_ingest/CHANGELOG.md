# Changelog — ecluse_ingest

La liste n'est pas exhaustive : l'historique des PR fait foi.

## Non publié (0.1.0)

**Changements de comportement.**

- Seuls le texte et le PDF à texte natif sont lus par défaut ; Word et
  LibreOffice Writer sont en option (`formats`, `formatsBureautiques`), et un
  format non activé est refusé (`format_non_active`) (#1246).
- Tableurs : le nom de feuille n'est plus transmis, il est remplacé par
  « Feuille n » (#1329). Un tableur sans valeur lue rend un texte vide (#1373).
- Un texte fait de plus de 10 % de caractères de contrôle est refusé (#1203).
- Un `.odt` au XML coupé ou mal emboîté est refusé (#1257).
- PDF : texte en taille nulle refusé (`texte_taille_nulle`) (#976) ; budget de
  travail par document, refus au-delà (#999).

**Ajouts.**

- PDF à texte natif, avec refus motivé d'un PDF image (#58).
- Lecteur `.xlsx` en option (`formatsTableurs`), rendu tel qu'affiché (#1303).
- Lecteur `.ods` en option (`formatsTableurs`) (#1308).
