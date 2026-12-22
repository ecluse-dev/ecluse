# NER ouverts (P2-889) : Windows, invite `cmd`, à la racine du dépôt (dart et python installés)
1. `py -m venv %USERPROFILE%\ecluse-ner && %USERPROFILE%\ecluse-ner\Scripts\activate`
2. `pip install -r bench/requirements-ner.txt && dart pub global activate melos && dart pub global run melos bootstrap`
3. `python bench/ner_ouverts/ner_ouverts.py telecharger --relever gliner2`
4. `python bench/ner_ouverts/ner_ouverts.py telecharger --relever openai`
5. Relire `git diff bench/ner_ouverts/modeles.json` (révisions et SHA-256 lus chez l'éditeur).
6. `python bench/ner_ouverts/ner_ouverts.py telecharger gliner2 && python bench/ner_ouverts/ner_ouverts.py telecharger openai`
7. `python bench/ner_ouverts/ner_ouverts.py mesurer gliner2 && python bench/ner_ouverts/ner_ouverts.py mesurer openai`
8. Envoyer `bench/flou/ner_ouverts/rapport_gliner2.md` et `rapport_openai.md`, rien d'autre.
