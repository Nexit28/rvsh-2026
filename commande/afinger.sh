#!/bin/bash

# afinger nom_utilisateur informations : renseigner ou modifier la fiche
# que l'utilisateur consulte avec finger.
renseigner_informations() {
    local nom informations
    read -r nom informations <<< "$1"

    if [ -z "$nom" ] || [ -z "$informations" ]; then
        echo "Usage : afinger nom_utilisateur informations" >&2
        return 1
    fi
    if [ "$nom" = "root" ]; then
        echo "root n'a pas de fiche d'informations" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        if ! grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
            echo "Utilisateur inconnu : $nom" >&2
            return 1
        fi

        supprimer_lignes donnees/informations_personnelles.txt 1 "$nom" || return 1
        printf '%s\n' "$nom|$informations" >> donnees/informations_personnelles.txt || return 1
        echo "Informations de $nom enregistrées"
    } 9>> donnees/.lock
}
