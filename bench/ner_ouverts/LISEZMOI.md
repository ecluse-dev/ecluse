# NER ouverts (P2-889, P2-893) : Windows, invite `cmd`, à la racine du dépôt (dart et python installés)
1. `py -m venv %USERPROFILE%\ecluse-ner && %USERPROFILE%\ecluse-ner\Scripts\activate`
2. `pip install -r bench/requirements-ner.txt && dart pub global activate melos && dart pub global run melos bootstrap`
3. `python bench/ner_ouverts/ner_ouverts.py telecharger --relever gliner2`
4. Même commande avec `--relever openai`, puis `--relever e3jsi`.
5. Relire `git diff bench/ner_ouverts/modeles.json` (révisions et SHA-256 lus chez l'éditeur).
6. `python bench/ner_ouverts/ner_ouverts.py telecharger gliner2`, puis `... telecharger openai` et `... telecharger e3jsi`
7. `python bench/ner_ouverts/ner_ouverts.py mesurer gliner2`, puis `... mesurer openai` et `... mesurer e3jsi`
8. Envoyer `bench/flou/ner_ouverts/rapport_gliner2.md`, `rapport_openai.md` et `rapport_e3jsi.md`, rien d'autre.
