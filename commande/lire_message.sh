#!/bin/bash

lire_messages() {
    flock -x 9 || return 1

    fichier="donnees/messages.txt"
    [ -s "$fichier" ] || return 0

    temporaire=$(mktemp donnees/.messages.XXXXXX) || return 1

    # Préparer l'affichage et une copie du fichier avec les états mis à jour.
    if ! messages_a_afficher=$(awk -F '|' -v OFS='|' \
        -v session="$id_session" -v nom="$utilisateur" -v cible="$machine" \
        -v sortie="$temporaire" '
        $2 == nom && $6 == "nonremis" && (($4 == session && $3 == cible) || $4 == "ATTENTE") {
            texte = $7
	    # Reconstituer le message qui contient des barres |.
            for (i = 8; i <= NF; i++) {
                texte = texte "|" $i
            }
            printf "Message de %s : %s\n", $5, texte
            $6 = "remis"
        }
        { print > sortie }
    ' "$fichier"); then
        rm -f -- "$temporaire"
        return 1
    fi

    if [ -z "$messages_a_afficher" ]; then
        rm -f -- "$temporaire"
        return 0
    fi

    # Enregistrer l'état remis avant d'afficher les messages.
    if ! mv -- "$temporaire" "$fichier"; then
        rm -f -- "$temporaire"
        return 1
    fi

    printf '%s\n' "$messages_a_afficher"
} 9>> donnees/.lock
