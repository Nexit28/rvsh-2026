#!/bin/bash

afficher_informations() {
    if [ -z "$1" ]; then
        compte="$utilisateur"
    else
        compte="$1"
    fi
        # Chercher les informations du compte et les stocker dans la variable.
    # -F '|' sépare les champs. -v transmet le nom du compte à awk.
    informations=$(awk -F '|' -v nom="$compte" '
        # Dans awk, $1 désigne le premier champ de la ligne.
        $1 == nom {
            # Retirer le nom et le premier | du texte à afficher.
            sub(/^[^|]*[|]/, "")

            # Renvoyer les informations, puis arrêter la recherche.
            print
            exit
        }
    ' donnees/informations_personnelles.txt)

    # Si aucune information n'a été trouvée, arrêter la fonction.
    if [ -z "$informations" ]; then
        echo "Aucune information pour $compte" >&2
        return 1
    fi

    # Afficher les informations dans le terminal.
    echo "$informations"
}
