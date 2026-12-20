# Données de rvsh

Les fichiers fournis dans le dépôt contiennent les machines, les comptes de test, leurs autorisations et les informations affichées par `finger`.

Après avoir cloné le dépôt, lance `rvsh` depuis le dossier `rvsh-2026`. Le programme crée automatiquement `sessions.txt`, `messages.txt` et `.lock` s’ils sont absents.

Au premier lancement dans un terminal, le programme te demande de choisir les mots de passe et enregistre leurs empreintes dans `mots_de_passe.txt` et `admin.txt`. Les fichiers déjà présents sont conservés.

Les empreintes de mots de passe, les sessions, les messages et le fichier de verrou restent sur la machine qui exécute le programme. Voir [comment démarrer](../README.md#démarrer-sur-ubuntu).
