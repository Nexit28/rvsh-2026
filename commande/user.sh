#!/bin/bash

# user add nom [machine...]   : créer un compte, avec ses droits d'accès.
# user del nom                : supprimer un compte.
# user allow nom machine...   : ajouter des droits d'accès.
# user deny nom machine...    : retirer des droits d'accès.
# user passwd nom             : fixer le mot de passe d'un compte.
gerer_utilisateur() {
    local action nom reste
    read -r action nom reste <<< "$1"

    case "$action" in
        add) creer_utilisateur "$nom" "$reste" ;;
        del)
            if [ -z "$nom" ] || [ -n "$reste" ]; then
                echo "Usage : user del nom_utilisateur" >&2
                return 1
            fi
            supprimer_utilisateur "$nom"
            ;;
        allow) modifier_droits ajouter "$nom" "$reste" ;;
        deny) modifier_droits retirer "$nom" "$reste" ;;
        passwd)
            if [ -z "$nom" ] || [ -n "$reste" ]; then
                echo "Usage : user passwd nom_utilisateur" >&2
                return 1
            fi
            fixer_mot_de_passe "$nom"
            ;;
        *)
            echo "Usage : user add nom [machine...] | user del nom | user allow nom machine... | user deny nom machine... | user passwd nom" >&2
            return 1
            ;;
    esac
}

# Vérifier que chaque nom de la liste est une machine existante.
# À appeler quand le verrou est pris.
machines_existent() {
    local machine_demandee
    for machine_demandee in $1
    do
        if ! grep -Fxq -- "$machine_demandee" donnees/machines.txt; then
            echo "Machine inconnue : $machine_demandee" >&2
            return 1
        fi
    done
}

creer_utilisateur() {
    local nom="$1" machines="$2" mot_de_passe_compte confirmation_compte machine_droit

    if ! nom_valide "$nom"; then
        echo "Usage : user add nom_utilisateur [machine...]" >&2
        echo "Le nom ne contient que des lettres, chiffres, _ et -" >&2
        return 1
    fi
    if [ "$nom" = "root" ]; then
        echo "root est réservé à l'administrateur" >&2
        return 1
    fi
    for machine_droit in $machines
    do
        if ! nom_valide "$machine_droit"; then
            echo "Nom de machine invalide : $machine_droit" >&2
            return 1
        fi
    done

    # Contrôles rapides avant la saisie ; ils sont refaits sous verrou plus bas.
    if grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
        echo "L'utilisateur $nom existe déjà" >&2
        return 1
    fi
    machines_existent "$machines" || return 1

    # La saisie se fait avant de prendre le verrou.
    read -r -s -p "Mot de passe de $nom : " mot_de_passe_compte || return 1
    echo
    read -r -s -p "Confirme le mot de passe : " confirmation_compte || return 1
    echo
    if [ -z "$mot_de_passe_compte" ]; then
        echo "Le mot de passe est vide" >&2
        return 1
    fi
    if [ "$mot_de_passe_compte" != "$confirmation_compte" ]; then
        echo "Les deux saisies sont différentes" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        # Revérifier sous verrou : un autre terminal a pu modifier les fichiers.
        if grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
            echo "L'utilisateur $nom existe déjà" >&2
            return 1
        fi
        machines_existent "$machines" || return 1

        echo "$nom" >> donnees/utilisateurs.txt || return 1
        echo "$nom|$(calculer_empreinte "$mot_de_passe_compte")" >> donnees/mots_de_passe.txt || return 1
        for machine_droit in $machines
        do
            if ! grep -Fxq -- "$nom|$machine_droit" donnees/autorisations.txt; then
                echo "$nom|$machine_droit" >> donnees/autorisations.txt || return 1
            fi
        done
        echo "Utilisateur $nom créé"
    } 9>> donnees/.lock
}

supprimer_utilisateur() {
    local nom="$1"

    if [ "$nom" = "root" ]; then
        echo "root ne peut pas être supprimé" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        if ! grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
            echo "Utilisateur inconnu : $nom" >&2
            return 1
        fi

        # Ne pas tenir compte des connexions dont le terminal a été fermé.
        nettoyer_sessions_orphelines || return 1

        # Refuser si le compte a une connexion, active ou suspendue.
        if awk -F '|' -v u="$nom" '$3 == u { trouve = 1 } END { exit !trouve }' donnees/sessions.txt; then
            echo "Suppression refusée : $nom est connecté" >&2
            return 1
        fi

        # Retirer toutes les traces du compte, y compris ses messages en attente.
        supprimer_lignes donnees/autorisations.txt 1 "$nom" || return 1
        supprimer_lignes donnees/mots_de_passe.txt 1 "$nom" || return 1
        supprimer_lignes donnees/informations_personnelles.txt 1 "$nom" || return 1
        supprimer_lignes donnees/messages.txt 2 "$nom" || return 1
        supprimer_lignes donnees/utilisateurs.txt 1 "$nom" || return 1
        echo "Utilisateur $nom supprimé"
    } 9>> donnees/.lock
}

modifier_droits() {
    local action="$1" nom="$2" machines="$3" machine_droit temporaire

    if [ -z "$nom" ] || [ -z "$machines" ]; then
        echo "Usage : user allow nom_utilisateur machine... | user deny nom_utilisateur machine..." >&2
        return 1
    fi
    if [ "$nom" = "root" ]; then
        echo "root a déjà accès à toutes les machines" >&2
        return 1
    fi
    for machine_droit in $machines
    do
        if ! nom_valide "$machine_droit"; then
            echo "Nom de machine invalide : $machine_droit" >&2
            return 1
        fi
    done

    {
        flock -x 9 || return 1

        if ! grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
            echo "Utilisateur inconnu : $nom" >&2
            return 1
        fi
        machines_existent "$machines" || return 1

        for machine_droit in $machines
        do
            if [ "$action" = "ajouter" ]; then
                if ! grep -Fxq -- "$nom|$machine_droit" donnees/autorisations.txt; then
                    echo "$nom|$machine_droit" >> donnees/autorisations.txt || return 1
                fi
            else
                temporaire=$(mktemp donnees/.admin.XXXXXX) || return 1
                if awk -F '|' -v u="$nom" -v m="$machine_droit" '!($1 == u && $2 == m)' \
                    donnees/autorisations.txt > "$temporaire" \
                    && mv -- "$temporaire" donnees/autorisations.txt; then
                    :
                else
                    rm -f -- "$temporaire"
                    return 1
                fi
            fi
        done

        if [ "$action" = "ajouter" ]; then
            echo "Droits ajoutés pour $nom"
        else
            echo "Droits retirés pour $nom"
        fi
    } 9>> donnees/.lock
}

fixer_mot_de_passe() {
    local nom="$1" mot_de_passe_compte confirmation_compte

    if [ "$nom" = "root" ]; then
        echo "Le mot de passe de root se change avec passwd" >&2
        return 1
    fi

    read -r -s -p "Nouveau mot de passe de $nom : " mot_de_passe_compte || return 1
    echo
    read -r -s -p "Confirme le mot de passe : " confirmation_compte || return 1
    echo
    if [ -z "$mot_de_passe_compte" ]; then
        echo "Le mot de passe est vide" >&2
        return 1
    fi
    if [ "$mot_de_passe_compte" != "$confirmation_compte" ]; then
        echo "Les deux saisies sont différentes" >&2
        return 1
    fi

    {
        flock -x 9 || return 1

        if ! grep -Fxq -- "$nom" donnees/utilisateurs.txt; then
            echo "Utilisateur inconnu : $nom" >&2
            return 1
        fi

        supprimer_lignes donnees/mots_de_passe.txt 1 "$nom" || return 1
        echo "$nom|$(calculer_empreinte "$mot_de_passe_compte")" >> donnees/mots_de_passe.txt || return 1
        echo "Mot de passe de $nom modifié"
    } 9>> donnees/.lock
}
