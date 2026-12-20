#!/bin/bash

changer_mot_de_passe() {

    read -r -s -p "Mot de passe actuel : " mot_de_passe_actuel || return 1
    echo

    empreinte_attendue=$(awk -F '|' -v nom="$utilisateur" '$1 == nom {print $2; exit}' donnees/mots_de_passe.txt)
    empreinte_saisie=$(printf '%s' "$mot_de_passe_actuel" | sha256sum | cut -d ' ' -f 1)

    if [ -z "$empreinte_attendue" ] || [ "$empreinte_saisie" != "$empreinte_attendue" ]; then
        echo "Mot de passe actuel incorrect" >&2
        return 1
    fi
    
    read -r -s -p "Nouveau mot de passe : " nouveau_mot_de_passe || return 1
    echo
    read -r -s -p "Confirme le nouveau mot de passe : " confirmation || return 1
    echo

    if [ -z "$nouveau_mot_de_passe" ]; then
        echo "Le nouveau mot de passe est vide" >&2
        return 1
    fi

    if [ "$nouveau_mot_de_passe" != "$confirmation" ]; then
        echo "Les deux saisies sont différentes" >&2
        return 1
    fi
        # Calculer l'empreinte du nouveau mot de passe.
    nouvelle_empreinte=$(printf '%s' "$nouveau_mot_de_passe" | sha256sum | cut -d ' ' -f 1)

    # Arrêter la fonction si aucune empreinte n'a été calculée.
    [ -n "$nouvelle_empreinte" ] || return 1

    # Créer un fichier temporaire pour préparer la nouvelle version du fichier.
    fichier="donnees/mots_de_passe.txt"
    temporaire=$(mktemp donnees/.mots_de_passe.XXXXXX) || return 1

    # Écrire le résultat dans le fichier temporaire.
    # mv remplace le fichier d'origine seulement si awk réussit.
    if awk -F '|' -v nom="$utilisateur" -v empreinte="$nouvelle_empreinte" '
        # Si le premier champ correspond au compte connecté, modifier sa ligne.
        $1 == nom {
            $0 = nom "|" empreinte
            nombre++
        }

        # Écrire chaque ligne, y compris celles des autres comptes.
        { print }

        # Il doit y avoir exactement une ligne pour le compte connecté.
        END {
            if (nombre != 1) exit 1
        }
    ' "$fichier" > "$temporaire" && mv -- "$temporaire" "$fichier"; then
        echo "Mot de passe modifié"
    else
        # En cas d'erreur, supprimer le fichier temporaire et quitter la fonction.
        rm -f -- "$temporaire"
        echo "Impossible de modifier le mot de passe" >&2
        return 1
    fi
}
changer_mot_de_passe_admin() {
    local mot_actuel empreinte_attendue empreinte_saisie nouveau_mot_de_passe confirmation
    read -r -s -p "Mot de passe admin actuel : " mot_actuel || return 1
    echo

    empreinte_attendue=$(cat donnees/admin.txt) || return 1
    empreinte_saisie=$(printf '%s' "$mot_actuel" | sha256sum | cut -d ' ' -f 1)

    if [ -z "$empreinte_attendue" ] || [ "$empreinte_saisie" != "$empreinte_attendue" ]; then
        echo "Mot de passe actuel incorrect" >&2
        return 1
    fi

	read -r -s -p "Nouveau mot de passe admin : " nouveau_mot_de_passe || return 1
	echo
	read -r -s -p "Confirme le nouveau mot de passe : " confirmation || return 1
	echo

	if [ -z "$nouveau_mot_de_passe" ]; then
    		echo "Le nouveau mot de passe est vide" >&2
    		return 1
	fi

	if [ "$nouveau_mot_de_passe" != "$confirmation" ]; then
    		echo "Les deux saisies sont différentes" >&2
    		return 1
	fi

	echo "Nouveau mot de passe confirmé"
	nouvelle_empreinte=$(printf '%s' "$nouveau_mot_de_passe" | sha256sum | cut -d ' ' -f 1)
	[ -n "$nouvelle_empreinte" ] || return 1

	temporaire=$(mktemp donnees/.admin.XXXXXX) || return 1

	if {
    		flock -x 9 &&
        	[ "$(cat donnees/admin.txt)" = "$empreinte_attendue" ] &&
        	printf '%s\n' "$nouvelle_empreinte" > "$temporaire" &&
        	mv -- "$temporaire" donnees/admin.txt
		} 9>> donnees/.lock; then
    		echo "Mot de passe administrateur modifié"
	else
    		rm -f -- "$temporaire"
    		echo "Impossible de modifier le mot de passe administrateur" >&2
    		return 1
	fi
}
