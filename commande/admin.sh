#!/bin/bash

# Calculer l'empreinte SHA-256 d'un mot de passe.
calculer_empreinte() {
    printf '%s' "$1" | sha256sum | cut -d ' ' -f 1
}

# Vérifier qu'un nom de compte ou de machine est utilisable :
# lettres, chiffres, _ et - seulement (donc jamais de barre | ni d'espace).
nom_valide() {
    printf '%s\n' "$1" | grep -Eq '^[A-Za-z0-9_-]+$'
}

# Supprimer d'un fichier les lignes dont le champ numéro $2 vaut $3.
# À appeler quand le verrou est pris.
supprimer_lignes() {
    local fichier="$1" champ="$2" valeur="$3" temporaire
    [ -e "$fichier" ] || return 0
    temporaire=$(mktemp donnees/.admin.XXXXXX) || return 1
    if awk -F '|' -v c="$champ" -v v="$valeur" '$c != v' "$fichier" > "$temporaire" \
        && mv -- "$temporaire" "$fichier"; then
        return 0
    fi
    rm -f -- "$temporaire"
    return 1
}

# Retirer de sessions.txt les connexions dont le processus n'existe plus
# (terminal fermé brutalement). À appeler quand le verrou est pris.
nettoyer_sessions_orphelines() {
    local temporaire ligne processus
    [ -s donnees/sessions.txt ] || return 0
    temporaire=$(mktemp donnees/.admin.XXXXXX) || return 1
    while IFS= read -r ligne; do
        processus=$(printf '%s' "$ligne" | cut -d '|' -f 2)
        if [ -n "$processus" ] && [ -d "/proc/$processus" ]; then
            printf '%s\n' "$ligne"
        fi
    done < donnees/sessions.txt > "$temporaire"
    mv -- "$temporaire" donnees/sessions.txt || { rm -f -- "$temporaire"; return 1; }
}

# Retirer toutes les connexions de ce processus quand rvsh s'arrête.
nettoyer_connexions_admin() {
    nettoyer_connexions
}

# Créer les fichiers manquants, hostroot et root, puis enregistrer l'empreinte
# de l'administrateur dans admin.txt. Argument : l'empreinte à enregistrer.
initialiser_reseau() {
    local empreinte="$1" fichier
    mkdir -p donnees || return 1
    for fichier in machines utilisateurs autorisations mots_de_passe sessions messages informations_personnelles
    do
        [ -e "donnees/$fichier.txt" ] || touch "donnees/$fichier.txt" || return 1
    done

    {
        flock -x 9 || return 1
        grep -Fxq -- "hostroot" donnees/machines.txt || echo "hostroot" >> donnees/machines.txt
        grep -Fxq -- "root" donnees/utilisateurs.txt || echo "root" >> donnees/utilisateurs.txt
        ( umask 077; printf '%s\n' "$empreinte" > donnees/admin.txt )
    } 9>> donnees/.lock
}

# Changer le mot de passe de root (stocké dans admin.txt).
changer_mot_de_passe_admin() {
    local empreinte_attendue empreinte_saisie nouvelle_empreinte
    read -r -s -p "Mot de passe actuel : " mot_de_passe_actuel || return 1
    echo
    empreinte_attendue=$(head -n 1 donnees/admin.txt 2>/dev/null)
    empreinte_saisie=$(calculer_empreinte "$mot_de_passe_actuel")
    if [ -z "$empreinte_attendue" ] || [ "$empreinte_saisie" != "$empreinte_attendue" ]; then
        echo "Mot de passe actuel incorrect" >&2
        return 1
    fi

    read -r -s -p "Nouveau mot de passe : " nouveau_mot_de_passe || return 1
    echo
    read -r -s -p "Confirme le nouveau mot de passe : " confirmation || return 1
    echo
    if [ -z "$nouveau_mot_de_passe" ]; then
        echo "Le nouveau mot de passe est vide" >&2
        return 1
    fi
    if [ "$nouveau_mot_de_passe" != "$confirmation" ]; then
        echo "Les deux saisies sont différentes" >&2
        return 1
    fi
    nouvelle_empreinte=$(calculer_empreinte "$nouveau_mot_de_passe")

    {
        flock -x 9 || return 1
        ( umask 077; printf '%s\n' "$nouvelle_empreinte" > donnees/admin.txt ) || return 1
        echo "Mot de passe modifié"
    } 9>> donnees/.lock
}

# Lancer le mode administrateur : initialisation ou authentification,
# connexion de root sur hostroot, puis boucle de commandes.
demarrer_admin() {
    local empreinte_attendue empreinte_saisie

    if [ ! -s donnees/admin.txt ]; then
        echo "Le réseau n'est pas initialisé : choisis le mot de passe de l'administrateur."
        read -r -s -p "Nouveau mot de passe : " mot_de_passe || exit 1
        echo
        read -r -s -p "Confirme le mot de passe : " confirmation || exit 1
        echo
        if [ -z "$mot_de_passe" ]; then
            echo "Le mot de passe est vide" >&2
            exit 1
        fi
        if [ "$mot_de_passe" != "$confirmation" ]; then
            echo "Les deux saisies sont différentes" >&2
            exit 1
        fi
        initialiser_reseau "$(calculer_empreinte "$mot_de_passe")" || exit 1
        echo "Réseau initialisé."
    else
        read -r -s -p "Mot de passe administrateur : " mot_de_passe || exit 1
        echo
        empreinte_attendue=$(head -n 1 donnees/admin.txt)
        empreinte_saisie=$(calculer_empreinte "$mot_de_passe")
        if [ "$empreinte_saisie" != "$empreinte_attendue" ]; then
            echo "Mauvais mot de passe" >&2
            exit 1
        fi
    fi

    utilisateur="root"
    machine="hostroot"
    pid=$$
    numero_connexion=1
    id_session="${pid}_${numero_connexion}"
    date_connexion=$(date '+%Y-%m-%d')
    heure_connexion=$(date '+%H:%M:%S')
    pile_connexions=()
    if ! {
        flock -x 9 &&
            printf '%s\n' "$id_session|$pid|$utilisateur|$machine|active|$date_connexion|$heure_connexion" >> donnees/sessions.txt
    } 9>> donnees/.lock; then
        echo "Impossible d’enregistrer la session administrateur." >&2
        exit 1
    fi
    trap 'exit 130' INT TERM HUP
    trap nettoyer_connexions_admin EXIT
    echo "Accès autorisé pour $utilisateur sur $machine"
    boucle_admin
}

# Boucle de commandes du mode administrateur : les commandes du mode connect
# et, pour root seulement, host, user, wall et afinger.
boucle_admin() {
    local commande arguments
    while true
    do
        lire_messages
        read -r -p "$utilisateur@$machine >" commande arguments || commande="exit"
        case "$commande" in
            "") ;;
            exit) quitter_machine ;;
            rhost) rhost ;;
            who) who ;;
            rusers) rusers ;;
            rconnect) rconnect "$arguments" ;;
            su) changer_utilisateur "$arguments" ;;
            passwd) changer_mot_de_passe ;;
            finger) afficher_informations "$arguments" ;;
            write) envoyer_message "$arguments" ;;
            host|user|wall|afinger)
                if [ "$utilisateur" != "root" ]; then
                    echo "Commande réservée à root : $commande" >&2
                elif [ "$commande" = "host" ]; then
                    gerer_machine "$arguments"
                elif [ "$commande" = "user" ]; then
                    gerer_utilisateur "$arguments"
                elif [ "$commande" = "wall" ]; then
                    diffuser_message "$arguments"
                else
                    renseigner_informations "$arguments"
                fi
                ;;
            *) echo "Commande inconnue : $commande" >&2 ;;
        esac
    done
}
