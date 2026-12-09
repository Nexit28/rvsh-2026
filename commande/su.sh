#!/bin/bash

changer_utilisateur() {
    nouvelle_utilisateur="$1"

    # Vérifier qu'un nom d'utilisateur a été donné.
    if [ -z "$nouvelle_utilisateur" ]; then
        echo "Usage : su nom_utilisateur" >&2
        return 1
    fi

    # Vérifier que le compte existe.
    if ! grep -Fxq -- "$nouvelle_utilisateur" donnees/utilisateurs.txt; then
        echo "Utilisateur inconnu : $nouvelle_utilisateur" >&2
        return 1
    fi

    # Vérifier que le compte a accès à la machine courante.
    if ! grep -Fxq -- "$nouvelle_utilisateur|$machine" donnees/autorisations.txt; then
        echo "Accès refusé pour $nouvelle_utilisateur sur $machine" >&2
        return 1
    fi

    if [ "$nouvelle_utilisateur" = "$utilisateur" ]; then
        echo "Tu es déjà connecté en tant que $utilisateur" >&2
        return 1
    fi

    # Demander et vérifier le mot de passe.
    read -s -p "Mot de passe : " mot_de_passe
    echo
    if [ "$mot_de_passe" != "$mot_de_passe_attendu" ]; then
        echo "Mauvais mot de passe" >&2
        return 1
    fi

    # Préparer le nom pour que sed l'écrive tel quel.
    nom_sed=$(printf '%s' "$nouvelle_utilisateur" | sed 's/[\\&/]/\\&/g')

    # Modifier le troisième champ de la session courante.
    sed -i "/^${id_session}|/s/[^|][^|]*/$nom_sed/3" donnees/sessions.txt || return 1
    
    # Mettre à jour le nom affiché dans le prompt.
    utilisateur="$nouvelle_utilisateur"
    echo "Accès autorisé pour $utilisateur sur $machine"
}
