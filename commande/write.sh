#!/bin/bash

envoyer_message() {
    # Séparer l'adresse du reste du message.
    read -r adresse message <<< "$1"

    if ! printf '%s\n' "$adresse" | grep -Eq '^[^@]+@[^@]+$' || [ -z "$message" ]; then
        echo "Usage : write utilisateur@machine message" >&2
        return 1
    fi

    destinataire=$(printf '%s\n' "$adresse" | cut -d '@' -f 1)
    machine_destinataire=$(printf '%s\n' "$adresse" | cut -d '@' -f 2)

    # Trouver les sessions de cet utilisateur sur cette machine.
    sessions=$(awk -F '|' -v nom="$destinataire" -v cible="$machine_destinataire" '
        $3 == nom && $4 == cible { print $1 }
    ' donnees/sessions.txt) || return 1

    if [ -z "$sessions" ]; then
        echo "$destinataire n’est pas connecté sur $machine_destinataire" >&2
        return 1
    fi

    # Verrouiller le fichier avant de modifier la liste des messages.
    flock -x 9 || return 1

    # Enregistrer une copie du message pour chaque session trouvée.
    for session_destinataire in $sessions
    do
        id_message="M$(date +%s%N)_$$"
        printf '%s\n' "$id_message|$destinataire|$machine_destinataire|$session_destinataire|$utilisateur|nonremis|$message" \
            >> donnees/messages.txt || return 1
    done

    echo "Message enregistré pour $destinataire."
} 9>> donnees/.lock
