#!/bin/bash

renseigner_informations() {
    local nom informations

    # Exemple : "farid Étudiant en informatique"
    # nom reçoit "farid" et informations reçoit le reste du texte.
    read -r nom informations <<< "$1"

    # Vérifie que le nom et les informations ont été saisis.
    if [ -z "$nom" ] || [ -z "$informations" ]; then
        echo "Usage : afinger nom_utilisateur informations" >&2
        return 1
    fi

    # Prend le verrou avant de vérifier le compte et de modifier sa fiche.
    flock -x 9 || return 1

    # Cherche le nom exact dans la liste des utilisateurs.
    if ! grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
        echo "Utilisateur inconnu : $nom" >&2
        return 1
    fi

    # Retire l'ancienne fiche de ce compte, puis ajoute la nouvelle.
    # Le 1 indique que le nom se trouve dans le premier champ.
    if modifier_fichier_user donnees/informations_personnelles.txt \
        1 "$nom" "$nom|$informations"; then
        echo "Informations de $nom enregistrées"
    else
        echo "Impossible d'enregistrer les informations de $nom" >&2
        return 1
    fi
} 9>> donnees/.lock
