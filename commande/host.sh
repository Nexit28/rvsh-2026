#!/bin/bash

gerer_machine() {
    local action nom_machine reste temporaire temporaire_autorisations

    read -r action nom_machine reste <<< "$1"

    if [ -z "$nom_machine" ] || [ -n "$reste" ]; then
        echo "Usage : host {add|del} nom_machine" >&2
        return 1
    fi

    if [ "$action" = "add" ]; then
        if grep -Fxq -- "$nom_machine" donnees/machines.txt; then
            echo "La machine $nom_machine existe déjà" >&2
            return 1
        fi

        printf '%s\n' "$nom_machine" >> donnees/machines.txt || return 1
        echo "Machine $nom_machine ajoutée"

    elif [ "$action" = "del" ]; then
        if [ "$nom_machine" = "hostroot" ]; then
            echo "Impossible de supprimer hostroot" >&2
            return 1
        fi

        if ! grep -Fxq -- "$nom_machine" donnees/machines.txt; then
            echo "La machine $nom_machine n'existe pas" >&2
            return 1
        fi

        temporaire=$(mktemp donnees/.machines.XXXXXX) || return 1
        temporaire_autorisations=$(mktemp donnees/.autorisations.XXXXXX) || {
            rm -f -- "$temporaire"
            return 1
        }

        if grep -Fvx -- "$nom_machine" donnees/machines.txt > "$temporaire" &&
           awk -F '|' -v machine="$nom_machine" '$2 != machine' \
               donnees/autorisations.txt > "$temporaire_autorisations" &&
           mv -- "$temporaire_autorisations" donnees/autorisations.txt &&
           mv -- "$temporaire" donnees/machines.txt; then
            echo "Machine $nom_machine supprimée"
        else
            rm -f -- "$temporaire" "$temporaire_autorisations"
            echo "Impossible de supprimer $nom_machine" >&2
            return 1
        fi

    else
        echo "Usage : host {add|del} nom_machine" >&2
        return 1
    fi
}
