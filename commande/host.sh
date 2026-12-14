#!/bin/bash

# host add nom_machine : ajouter une machine au réseau.
# host del nom_machine : retirer une machine du réseau.
gerer_machine() {
    local action nom reste
    read -r action nom reste <<< "$1"

    if [ -z "$nom" ] || [ -n "$reste" ] || { [ "$action" != "add" ] && [ "$action" != "del" ]; }; then
        echo "Usage : host add nom_machine | host del nom_machine" >&2
        return 1
    fi

    if [ "$action" = "add" ]; then
        ajouter_machine "$nom"
    else
        supprimer_machine "$nom"
    fi
}

ajouter_machine() {
    local nom="$1"

    if ! nom_valide "$nom"; then
        echo "Nom de machine invalide : lettres, chiffres, _ et - seulement" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        if grep -Fxq -- "$nom" donnees/machines.txt; then
            echo "La machine $nom existe déjà" >&2
            return 1
        fi

        echo "$nom" >> donnees/machines.txt || return 1
        echo "Machine $nom ajoutée"
    } 9>> donnees/.lock
}

supprimer_machine() {
    local nom="$1"

    # hostroot est la machine de l'administrateur : elle reste toujours.
    if [ "$nom" = "hostroot" ]; then
        echo "hostroot ne peut pas être supprimée" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        if ! grep -Fxq -- "$nom" donnees/machines.txt; then
            echo "Machine inconnue : $nom" >&2
            return 1
        fi

        # Ne pas tenir compte des connexions dont le terminal a été fermé.
        nettoyer_sessions_orphelines || return 1

        # Refuser si une connexion, active ou suspendue, est ouverte sur la machine.
        if awk -F '|' -v m="$nom" '$4 == m { trouve = 1 } END { exit !trouve }' donnees/sessions.txt; then
            echo "Suppression refusée : $nom a des connexions ouvertes" >&2
            return 1
        fi

        # Retirer d'abord les droits d'accès, puis la machine.
        supprimer_lignes donnees/autorisations.txt 2 "$nom" || return 1
        supprimer_lignes donnees/machines.txt 1 "$nom" || return 1
        echo "Machine $nom supprimée"
    } 9>> donnees/.lock
}
