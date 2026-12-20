#!/bin/bash

quitter_machine() {
taille_pile=${#pile_connexions[@]}
sed -i "/^${id_session}|/d" donnees/sessions.txt
if [ "$taille_pile" -eq 0 ];then
	echo "Déconnexion de : $machine"
	exit 0
fi
# Les indices commencent à 0 : le dernier vaut donc taille_pile - 1.
dernier_indice=$((taille_pile - 1))

# Récupère la connexion sauvegardée dans la dernière case du tableau.
ancienne_connexion="${pile_connexions[$dernier_indice]}"

machine=$(echo "$ancienne_connexion" |cut -d '|' -f 4)
id_session=$(echo "$ancienne_connexion" | cut -d '|' -f1)
utilisateur=$(echo "$ancienne_connexion" | cut -d '|' -f3)
date_connexion=$(echo "$ancienne_connexion" | cut -d '|' -f6)
heure_connexion=$(echo "$ancienne_connexion" | cut -d '|' -f7)

unset "pile_connexions[$dernier_indice]"
sed -i "/^${id_session}|/d" donnees/sessions.txt
echo "$ancienne_connexion" >> donnees/sessions.txt
echo "Retour sur : $machine" 
}

nettoyer_connexions() {
    echo "Nettoyage lancé"
    flock donnees/.lock sed -i "/^[^|]*|${pid}|/d" donnees/sessions.txt
}
