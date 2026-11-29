# Cooking Anime — archivio cumulativo ricette

Esporta **le 162 ricette canoniche già presenti**, con i relativi testi
IT/EN/ES/FR/DE/PT, in un unico file JSON. Le ricette 51–162 includono
anche il sorgente italiano F3K già salvato e le definizioni complete delle preparazioni riutilizzabili (ingredienti e procedimenti), con riferimenti validati.

Comando: `python3 tool/build_cumulative_recipe_archive.py`.

Il file di output è `build/fast_track/cooking_anime_master_recipes_162.json`.
Il workflow dedicato lo pubblica come artefatto GitHub Actions.

Questo non crea nuovi ID, non scrive contenuti inventati, non sostituisce
`authoring/recipes/*.json` come fonte canonica e non certifica la qualità delle
traduzioni. Il file è un archivio unico utilizzabile per successivi batch
editoriali e controlli, con identità e versioni controllate. Eventuali modifiche
editoriali definitive andranno riportate alle fonti canoniche, quindi compilate
e validate prima della pubblicazione.
