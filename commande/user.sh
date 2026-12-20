#!/bin/bash

modifier_fichier_user() {
    local fichier="$1" champ="$2" valeur="$3" ajout="${4-}"
    local source="$fichier" temporaire

    [ -e "$fichier" ] || source=/dev/null
    temporaire=$(mktemp donnees/.user.XXXXXX) || return 1

    # Garde les lignes dont le champ est différent de la valeur à retirer.
    if VALEUR_USER="$valeur" awk -F '|' -v champ="$champ" \
        '($champ "") != (ENVIRON["VALEUR_USER"] "")' "$source" > "$temporaire" &&
        { [ -z "$ajout" ] || printf '%s\n' "$ajout" >> "$temporaire"; } &&
        mv -- "$temporaire" "$fichier"; then
        return 0
    fi

    rm -f -- "$temporaire"
    return 1
}

gerer_utilisateur() {
    local action nom reste cible droit mot confirmation empreinte
    local -a machines
    local comptes=donnees/utilisateurs.txt
    local droits=donnees/autorisations.txt
    local mots=donnees/mots_de_passe.txt
    local usage="Usage : user {add|allow|deny|passwd|del} nom [machine...]"

    read -r action nom reste <<< "$1"
    read -r -a machines <<< "$reste"

    if [[ ! "$nom" =~ ^[[:alnum:]_.-]+$ ]] || [ "$nom" = "root" ]; then
        echo "Nom de compte invalide ou réservé" >&2
        return 1
    fi

    case "$action" in
        add) ;;
        allow|deny)
            [ -n "$reste" ] || { echo "$usage" >&2; return 1; }
            ;;
        passwd|del)
            [ -z "$reste" ] || { echo "$usage" >&2; return 1; }
            ;;
        *)
            echo "$usage" >&2
            return 1
            ;;
    esac

    # Vérifie que le compte existe avant de demander un nouveau mot de passe.
    if [ "$action" = "passwd" ] && ! grep -Fxq -- "$nom" "$comptes"; then
        echo "Utilisateur inconnu : $nom" >&2
        return 1
    fi

    # Demande un mot de passe pour add et passwd.
    if [ "$action" = "add" ] || [ "$action" = "passwd" ]; then
        read -r -s -p "Nouveau mot de passe : " mot || return 1
        echo
        read -r -s -p "Confirme le mot de passe : " confirmation || return 1
        echo

        if [ -z "$mot" ] || [ "$mot" != "$confirmation" ]; then
            echo "Mot de passe vide ou confirmation différente" >&2
            return 1
        fi

        empreinte=$(printf '%s' "$mot" | sha256sum | cut -d ' ' -f 1)
        [ -n "$empreinte" ] || return 1
    fi

    flock -x 9 || return 1

    # Vérifie à nouveau le compte une fois le verrou pris.
    if [ "$action" = "add" ]; then
        if grep -Fxq -- "$nom" "$comptes"; then
            echo "$nom existe déjà" >&2
            return 1
        fi
    elif ! grep -Fxq -- "$nom" "$comptes"; then
        echo "Utilisateur inconnu : $nom" >&2
        return 1
    fi

    for cible in "${machines[@]}"; do
        if [[ "$cible" == *'|'* ]] || ! grep -Fxq -- "$cible" donnees/machines.txt; then
            echo "Machine inconnue ou invalide : $cible" >&2
            return 1
        fi
    done

    case "$action" in
        add|allow)
            if [ "$action" = "add" ]; then
                modifier_fichier_user "$mots" 1 "$nom" "$nom|$empreinte" || return 1
            fi

            for cible in "${machines[@]}"; do
                droit="$nom|$cible"
                if ! grep -Fxq -- "$droit" "$droits"; then
                    printf '%s\n' "$droit" >> "$droits" || return 1
                fi
            done

            if [ "$action" = "add" ]; then
                printf '%s\n' "$nom" >> "$comptes" || return 1
                echo "Utilisateur $nom créé"
            else
                echo "Droits ajoutés pour $nom"
            fi
            ;;
        deny)
            for cible in "${machines[@]}"; do
                modifier_fichier_user "$droits" 0 "$nom|$cible" || return 1
            done
            echo "Droits retirés pour $nom"
            ;;
        passwd)
            modifier_fichier_user "$mots" 1 "$nom" "$nom|$empreinte" || return 1
            echo "Mot de passe de $nom modifié"
            ;;
        del)
            if [ -f donnees/sessions.txt ] &&
               cut -d '|' -f 3 donnees/sessions.txt | grep -Fxq -- "$nom"; then
                echo "Suppression refusée : une session de $nom est enregistrée" >&2
                return 1
            fi

            modifier_fichier_user "$droits" 1 "$nom" || return 1
            modifier_fichier_user "$mots" 1 "$nom" || return 1
            modifier_fichier_user donnees/informations_personnelles.txt 1 "$nom" || return 1
            modifier_fichier_user donnees/messages.txt 2 "$nom" || return 1
            modifier_fichier_user "$comptes" 0 "$nom" || return 1
            echo "Utilisateur $nom supprimé"
            ;;
    esac
} 9>> donnees/.lock
