# Données de rvsh

Les fichiers fournis dans le dépôt contiennent les machines, les comptes de test, leurs autorisations et les informations affichées par `finger`.

Après avoir cloné le dépôt, place-toi dans le dossier `rvsh-2026` et crée les fichiers vides pour démarrer avec des sessions et des messages vierges.

```bash
touch donnees/sessions.txt donnees/messages.txt
```

Pour créer `mots_de_passe.txt` et `admin.txt`, suis la [préparation des comptes de test](../README.md#préparer-les-comptes-de-test) et celle du [mode administrateur](../README.md#mode-administrateur). Chaque personne choisit ses propres mots de passe de test.

`rvsh` crée le fichier `.lock` lorsqu’il en a besoin. Les empreintes de mots de passe, les sessions, les messages et le fichier de verrou restent sur la machine qui exécute le programme.
