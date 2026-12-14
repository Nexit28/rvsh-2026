#!/bin/bash

nettoyer_connexions() {
[ -n "$pid" ] || return 0
{ flock -x 9 && sed -i "/^[^|]*|${pid}|/d" donnees/sessions.txt; } 9>> donnees/.lock 2>/dev/null
}

quitter_machine() {
taille_pile=${#pile_connexions[@]}
{ flock -x 9 && sed -i "/^${id_session}|/d" donnees/sessions.txt; } 9>> donnees/.lock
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
{ flock -x 9 && sed -i "/^${id_session}|/d" donnees/sessions.txt && echo "$ancienne_connexion" >> donnees/sessions.txt; } 9>> donnees/.lock
echo "Retour sur : $machine" 
}

