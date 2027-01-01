/// P2-1818 : une commune interpellée n'est pas un nom, sauf quand le mot est
/// aussi un prénom de la liste intégrée ou un nom de famille porté par
/// 5 000 naissances au moins (Insee, 1891-2000). La liste est l'intersection
/// de ce fichier et du référentiel des communes ; un test en tient la
/// parité. Une civilité devant la commune la masque toujours : c'est une
/// autre règle.
const Set<String> communesPortees = {
  'ALBERT', 'ALIX', 'ALLAIN', 'ANDRES', 'ANGLADE', 'AUBIN', 'AUGE', //
  'AVRIL', 'BACH', 'BAILLEUL', 'BAILLY', 'BARD', 'BARON', 'BARRE', //
  'BARRET', 'BARTHE', 'BARTHES', 'BASTIDE', 'BAUD', 'BEAULIEU', //
  'BEAUMONT', 'BEAUVAIS', 'BELLOT', 'BERNARD', 'BERT', 'BESSE', 'BESSON', //
  'BIARD', 'BIGNON', 'BILLY', 'BLAIN', 'BLANC', 'BLANDIN', 'BOIS', //
  'BOISSEAU', 'BONHOMME', 'BONNARD', 'BONNET', 'BONY', 'BORDES', 'BOSC', //
  'BOUCHET', 'BOUE', 'BOUILLON', 'BOULAY', 'BOUQUET', 'BOURDON', //
  'BOURGUIGNON', 'BOUSQUET', 'BOYER', 'BRESSON', 'BREUIL', 'BRION', //
  'BROUSSE', 'BRU', 'BRUNET', 'BRUYERE', 'BUISSON', 'BUSSON', 'CAILLE', //
  'CANTIN', 'CAPELLE', 'CARO', 'CARRERE', 'CASANOVA', 'CAZAUX', //
  'CELLIER', 'CHAMBON', 'CHAMPAGNE', 'CHAPELLE', 'CHARRON', 'CHASSAGNE', //
  'CHATEAU', 'CHATEL', 'CHATELAIN', 'CHAUMONT', 'CHEMIN', 'CHENE', //
  'CHENU', 'CHEVRIER', 'COMBES', 'COMTE', 'CONAN', 'CONTE', 'CORMIER', //
  'CORRE', 'COSTA', 'COTE', 'COUDRAY', 'COULON', 'CROS', 'CROUZET', //
  'DAUPHIN', 'DEVILLE', 'DIEUDONNE', 'DUCOS', 'FAYE', 'FERON', 'FERRE', //
  'FLEURY', 'FONTAINE', 'FOSSE', 'FOURNET', 'FRAISSE', 'FRANCOIS', //
  'FRAYSSE', 'GAILLARD', 'GALLET', 'GARIN', 'GARRIGUES', 'GILLES', //
  'GODEFROY', 'GOURDON', 'GRAND', 'GRANDJEAN', 'GRANGE', 'GRAS', //
  'GRIMAUD', 'GUERARD', 'GUERIN', 'HAMEL', 'HAMELIN', 'HERY', 'HUMBERT', //
  'JARDIN', 'JOLIVET', 'JOSSE', 'JOYEUX', 'LABORDE', 'LABROUSSE', //
  'LACAZE', 'LACOMBE', 'LACOSTE', 'LACOUR', 'LAFITTE', 'LAGARDE', //
  'LAGRANGE', 'LALANDE', 'LALANNE', 'LAMARQUE', 'LAMOTHE', 'LANDRY', //
  'LANGE', 'LAPEYRE', 'LARROQUE', 'LASSERRE', 'LATOUR', 'LAUNAY', //
  'LAURENS', 'LAURET', 'LAVAL', 'LAVERGNE', 'LEON', 'LEPINE', 'LESCURE', //
  'LHOMME', 'LOISON', 'LOMBARD', 'LUCE', 'MACE', 'MAGNE', 'MAILLE', //
  'MAILLET', 'MAILLOT', 'MAIRE', 'MAISONNEUVE', 'MARCHAIS', 'MARIE', //
  'MARIN', 'MARQUES', 'MARTEL', 'MARTINET', 'MARY', 'MAS', 'MATHIEU', //
  'MAURY', 'MELIN', 'MERY', 'MONTAGNE', 'MONTEIL', 'MORAND', 'MOTTE', //
  'MOURET', 'MOUTON', 'MURAT', 'NEAU', 'PARENT', 'PARIS', 'PARISOT', //
  'PASQUIER', 'PAULIN', 'PELLERIN', 'PERON', 'PERRIER', 'PERRON', //
  'PEYRE', 'PIERRE', 'PIN', 'PINET', 'PINON', 'POISSON', 'POMMIER', //
  'PONS', 'POUGET', 'PRAT', 'PUECH', 'PY', 'QUESNEL', 'RAMBAUD', 'RAVEL', //
  'RAYMOND', 'REDON', 'REMY', 'REVEL', 'RIGAUD', 'RIVIERE', 'ROBERT', //
  'ROCHE', 'ROCHER', 'ROCHETTE', 'ROMAIN', 'ROQUES', 'ROUGE', 'ROUSSET', //
  'ROUX', 'ROYER', 'SAINT MARTIN', 'SALLE', 'SALLES', 'SAMSON', //
  'SAUTRON', 'SERRE', 'SERRES', 'SERVANT', 'SOLER', 'SOULIE', 'TESSON', //
  'THIERY', 'TOUSSAINT', 'VAILLANT', 'VALETTE', 'VALLEE', 'VALLET', //
  'VERDIER', 'VERGER', 'VERGNE', 'VERNAY', 'VERNET', 'VERON', 'VIENNE', //
  'VILLARD', 'VILLENEUVE', 'VILLETTE', 'VION', 'VIVIER', //
};
