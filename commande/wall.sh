#!/bin/bash

# wall message    : envoyer un message à toutes les connexions ouvertes.
# wall -n message : en plus, garder le message pour les comptes déconnectés.
diffuser_message() {
    local option texte avec_attente=0 compteur=0 nombre_connexions=0 nombre_attente=0
    local destinataire machine_cible session_cible compte

    read -r option texte <<< "$1"
    if [ "$option" = "-n" ]; then
        avec_attente=1
    else
        read -r texte <<< "$1"
    fi

    if [ -z "$texte" ]; then
        echo "Usage : wall [-n] message" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        # Ne pas tenir compte des connexions dont le terminal a été fermé.
        nettoyer_sessions_orphelines || return 1

        # Une ligne par connexion ouverte, y compris les connexions suspendues.
        while IFS='|' read -r destinataire machine_cible session_cible
        do
            compteur=$((compteur + 1))
            printf '%s\n' "M$(date +%s%N)_$$_$compteur|$destinataire|$machine_cible|$session_cible|$utilisateur|nonremis|$texte" \
                >> donnees/messages.txt || return 1
            nombre_connexions=$((nombre_connexions + 1))
        done < <(awk -F '|' '$3 != "root" { print $3 "|" $4 "|" $1 }' donnees/sessions.txt)

        # Avec -n : une ligne ATTENTE pour chaque compte sans aucune connexion.
        if [ "$avec_attente" -eq 1 ]; then
            while IFS= read -r compte
            do
                [ -n "$compte" ] || continue
                [ "$compte" = "root" ] && continue
                if awk -F '|' -v u="$compte" '$3 == u { trouve = 1 } END { exit !trouve }' donnees/sessions.txt; then
                    continue
                fi
                compteur=$((compteur + 1))
                printf '%s\n' "M$(date +%s%N)_$$_$compteur|$compte|*|ATTENTE|$utilisateur|nonremis|$texte" \
                    >> donnees/messages.txt || return 1
                nombre_attente=$((nombre_attente + 1))
            done < donnees/utilisateurs.txt
        fi

        echo "Message envoyé à $nombre_connexions connexion(s)."
        if [ "$avec_attente" -eq 1 ]; then
            echo "Message gardé pour $nombre_attente utilisateur(s) déconnecté(s)."
        fi
    } 9>> donnees/.lock
}
