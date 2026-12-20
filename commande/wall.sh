#!/bin/bash

diffuser_message() {
    local option suite texte="$1" differe=0
    local session pid_session nom machine_cible reste
    local numero=0 envois=0 attentes=0 lot expediteur
    local -A connectes=()

    # Sépare le premier mot du texte pour reconnaître l'option -n.
    read -r option suite <<< "$1"
    if [ "$option" = "-n" ]; then
        differe=1
        texte="$suite"
    fi

    if [ -z "$texte" ]; then
        echo "Usage : wall [-n] message" >&2
        return 1
    fi

    # Partage le même verrou que write et lire_messages.
    flock -x 9 || return 1
    touch donnees/sessions.txt donnees/messages.txt || return 1

    # Prépare un identifiant pour cet envoi.
    lot="M$(date +%s%N)_$$"
    expediteur="$utilisateur"

    # Lit une ligne de sessions.txt à la fois, avec | comme séparateur.
    while IFS='|' read -r session pid_session nom machine_cible reste
    do
        [ -n "$session" ] && [ -n "$nom" ] || continue

        # Ignore une ancienne session si son processus est terminé.
        [[ "$pid_session" =~ ^[0-9]+$ && -d "/proc/$pid_session" ]] || continue

        # Mémorise le compte et ajoute une copie du message pour sa session.
        connectes["$nom"]=1
        numero=$((numero + 1))
        printf '%s\n' "${lot}_$numero|$nom|$machine_cible|$session|$expediteur|nonremis|$texte" \
            >> donnees/messages.txt || return 1
        envois=$((envois + 1))
    done < donnees/sessions.txt

    # Avec -n, ajoute un message en attente pour chaque compte sans session.
    if [ "$differe" -eq 1 ]; then
        while IFS= read -r nom
        do
            [ -n "$nom" ] && [ "$nom" != "root" ] || continue
            [ -z "${connectes[$nom]-}" ] || continue

            numero=$((numero + 1))
            printf '%s\n' "${lot}_$numero|$nom|*|ATTENTE|$expediteur|nonremis|$texte" \
                >> donnees/messages.txt || return 1
            attentes=$((attentes + 1))
        done < donnees/utilisateurs.txt

        echo "Messages en attente : $attentes"
    fi

    echo "Sessions destinataires : $envois"
} 9>> donnees/.lock
