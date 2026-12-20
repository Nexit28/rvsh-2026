#!/bin/bash

demander_empreinte_initiale() {
    local compte="$1" mot confirmation

    read -r -s -p "Choisis le mot de passe de $compte : " mot || return 1
    printf '\n' >&2
    read -r -s -p "Confirme le mot de passe de $compte : " confirmation || return 1
    printf '\n' >&2

    if [ -z "$mot" ] || [ "$mot" != "$confirmation" ]; then
        echo "Mot de passe vide ou confirmation différente pour $compte" >&2
        return 1
    fi

    printf '%s' "$mot" | sha256sum | cut -d ' ' -f 1
}

creer_fichier_empreintes() (
    fichier="$1"
    temporaire=$(mktemp "donnees/.${fichier%.txt}.XXXXXX") || return 1
    trap 'rm -f -- "$temporaire"' EXIT

    if [ "$fichier" = "admin.txt" ]; then
        empreinte=$(demander_empreinte_initiale root) || return 1
        printf '%s\n' "$empreinte" > "$temporaire" || return 1
    else
        while IFS= read -r compte <&8 || [ -n "$compte" ]; do
            if [ -z "$compte" ] || [ "$compte" = "root" ]; then
                continue
            fi
            empreinte=$(demander_empreinte_initiale "$compte") || return 1
            printf '%s|%s\n' "$compte" "$empreinte" >> "$temporaire" || return 1
        done 8< donnees/utilisateurs.txt || return 1
    fi

    # Publie le fichier seulement après validation de toutes ses saisies.
    mv -- "$temporaire" "donnees/$fichier"
)

initialiser_donnees() (
    umask 077
    set -o pipefail

    # Le verrou empêche deux terminaux de lancer la préparation en même temps.
    exec 9>> donnees/.lock || return 1
    flock -x 9 || return 1
    : >> donnees/sessions.txt || return 1
    : >> donnees/messages.txt || return 1

    if [ -e donnees/admin.txt ] && [ -e donnees/mots_de_passe.txt ]; then
        return 0
    fi

    if [ ! -t 0 ]; then
        echo "Lance rvsh dans un terminal pour choisir les mots de passe manquants." >&2
        return 1
    fi

    echo "Préparation des comptes locaux de rvsh." >&2
    if [ ! -e donnees/admin.txt ]; then
        creer_fichier_empreintes admin.txt || return 1
    fi
    if [ ! -e donnees/mots_de_passe.txt ]; then
        creer_fichier_empreintes mots_de_passe.txt || return 1
    fi
)
