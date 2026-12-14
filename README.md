# rvsh Réseau virtuel de machines

Projet LO14 de l’Université de technologie de Troyes. `rvsh` est un programme Bash qui simule un réseau de machines dans un même environnement Linux. 
## Démarrer sur Ubuntu

Le programme utilise Bash, `awk`, les outils GNU comme `sed` et `sha256sum`, ainsi que `flock` pour la messagerie. Lance les commandes depuis la racine du projet.

```bash
git clone https://github.com/Nexit28/rvsh-2026.git
cd rvsh-2026
```

Le dépôt est public. Si le projet est déjà cloné, ouvre son dossier et utilise `git pull` pour le mettre à jour.

### Préparer les comptes de test

Deux machines et deux comptes sont fournis pour les essais. Farid peut accéder à `hostroot` et `machine2`. Mohamed peut accéder à `machine2`.

À exécuter une fois par copie du projet. Ce bloc crée le fichier de sessions. Le fichier `.gitignore` du dépôt exclut déjà les données locales (empreintes, sessions, messages et verrou).

```bash
touch donnees/sessions.txt
```

Choisis ensuite un mot de passe de test pour chaque compte. Le bloc suivant ne demande que les mots de passe manquants, sans les afficher, et ajoute leurs empreintes SHA-256. Les comptes déjà configurés ne sont jamais modifiés. Le bloc fonctionne aussi si `rvsh -admin` a déjà créé un fichier de mots de passe vide.

```bash
(
    set -e -o pipefail
    umask 077
    touch donnees/mots_de_passe.txt

    for compte in farid mohamed
    do
        if grep -q -- "^$compte|" donnees/mots_de_passe.txt; then
            continue
        fi

        read -r -s -p "Mot de passe de test pour $compte : " mot_de_passe
        printf '\n'

        if [ -z "$mot_de_passe" ]; then
            echo "Choisis un mot de passe non vide." >&2
            exit 1
        fi

        empreinte=$(printf '%s' "$mot_de_passe" | sha256sum | cut -d ' ' -f 1)
        printf '%s|%s\n' "$compte" "$empreinte" >> donnees/mots_de_passe.txt
    done
)
```

Connecte-toi ensuite avec le mot de passe de Farid.

```bash
bash rvsh -connect hostroot farid
```

Le prompt `farid@hostroot >` indique le compte et la machine en cours.

## Commandes du mode connect

À saisir dans le prompt de `rvsh`.

| Commande | Fonction |
| --- | --- |
| `rhost` | Liste les machines du réseau virtuel. |
| `who` | Affiche les utilisateurs connectés sur la machine courante, avec la date et l’heure de leur connexion. |
| `rusers` | Affiche les connexions de tout le réseau, avec leur machine, leur date et leur heure. |
| `rconnect machine2` | Ouvre une connexion sur `machine2` si le compte y est autorisé. La connexion précédente reste disponible pour un retour. |
| `su mohamed` | Change de compte sur la machine courante après vérification des droits et du mot de passe du compte demandé. |
| `passwd` | Change le mot de passe du compte connecté. Le programme demande l’ancien mot de passe puis deux fois le nouveau. |
| `finger` ou `finger mohamed` | Affiche la fiche du compte courant ou celle du compte indiqué. |
| `write mohamed@machine2 Salut Mohamed` | Enregistre le message pour chaque session de Mohamed sur `machine2`. Le destinataire le voit avant son prochain prompt. |
| `exit` | Ferme la connexion courante (Ctrl+D a le même effet). Si une connexion précédente existe, le programme y revient. Sinon, il quitte `rvsh`. |

## Mode administrateur

Le mode admin se lance avec `bash rvsh -admin`. Au premier lancement, si `donnees/admin.txt` est vide, le programme initialise le réseau : il demande un mot de passe root deux fois, crée les fichiers de données, la machine `hostroot` et le compte réservé `root`. Seule l’empreinte SHA-256 est enregistrée dans `donnees/admin.txt`. Aux lancements suivants, le programme demande ce mot de passe.

Le prompt est `root@hostroot >`. Root a accès à toutes les machines, mais `rvsh -connect` refuse le compte `root`. Les commandes d’administration sont réservées à root : après un `su` vers un autre compte, elles sont refusées.

| Commande | Fonction |
| --- | --- |
| `host add machine3` | Ajoute une machine au réseau. |
| `host del machine3` | Supprime une machine et ses autorisations. Refusé si une session y est ouverte. `hostroot` ne peut pas être supprimée. |
| `user add alice machine2 machine3` | Crée un compte, demande son mot de passe deux fois et lui donne accès aux machines indiquées. |
| `user del alice` | Supprime un compte, ses droits, sa fiche et ses messages. Refusé s’il est connecté. |
| `user allow alice machine3` | Autorise un compte à se connecter à une ou plusieurs machines. |
| `user deny alice machine3` | Retire l’accès d’un compte à une ou plusieurs machines. |
| `user passwd alice` | Change le mot de passe d’un compte. |
| `afinger alice Texte` | Renseigne la fiche affichée par `finger alice`. |
| `wall Message` | Envoie un message à toutes les sessions ouvertes. |
| `wall -n Message` | Comme `wall`, et garde le message en attente pour les comptes sans session. Il est remis à leur prochaine connexion. |

Les commandes du mode `connect` (`rhost`, `who`, `rusers`, `rconnect`, `su`, `passwd`, `finger`, `write`, `exit`) restent utilisables. Pour root, `passwd` change le mot de passe administrateur.

## Vérifier la messagerie avec deux terminaux

1. Dans le premier terminal, depuis la racine du projet, lance `bash rvsh -connect hostroot farid`.
2. Dans le deuxième, depuis le même dossier, lance `bash rvsh -connect machine2 mohamed`.
3. Dans le prompt de Farid, tape `write mohamed@machine2 Salut Mohamed`.
4. Dans le prompt de Mohamed, tape `who`. Le message `Message de farid : Salut Mohamed` s’affiche avant le prompt suivant. Un deuxième `who` permet de vérifier qu’il a été remis une seule fois.

Tu peux aussi ouvrir une deuxième session de Mohamed sur `machine2`. Chaque session recevra sa propre copie du message. Si Mohamed ferme ses deux sessions, `write` affiche une erreur lors du prochain envoi.

## Organisation des fichiers

| Emplacement | Contenu |
| --- | --- |
| `rvsh` | Point d’entrée et boucle qui interprète les commandes. |
| `commande/` | Fonctions Bash du mode `connect`, lecture des messages et commandes du mode `admin` (`admin.sh`, `host.sh`, `user.sh`, `wall.sh`, `afinger.sh`). |
| `donnees/machines.txt`, `donnees/utilisateurs.txt`, `donnees/autorisations.txt` | Machines, comptes et droits d’accès utilisés pour les essais. |
| `donnees/informations_personnelles.txt` | Fiches d’exemple lues par `finger`. |
| `donnees/mots_de_passe.txt` et `donnees/sessions.txt` | Empreintes et sessions propres à la copie locale. |
| `donnees/admin.txt` | Empreinte du mot de passe root, propre à la copie locale. |
| `donnees/messages.txt` et `donnees/.lock` | Messages locaux et verrou utilisé pendant la lecture et l’écriture. |

Utilisez des mots de passe réservés aux essais. Les fichiers d’empreintes (dont `admin.txt`), de sessions, de messages et de verrou restent locaux : `.gitignore` les exclut du dépôt.

## Avancement de l’intégration

Les commandes des modes `connect` et `admin` ci-dessus sont disponibles dans cette version. Les essais ont couvert le retour entre deux machines, le changement de compte, la modification du mot de passe et la remise des messages dans plusieurs sessions. Pour le mode `admin`, les essais ont couvert l’initialisation, la gestion des machines et des comptes, `wall`, `afinger` et des ajouts simultanés.
