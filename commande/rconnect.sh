#!/bin/bash
rconnect(){
nouvelle_machine="$1"
# Vérifie si l'argument est vide (-z = "zero length")
# Cela arrive quand l'utilisateur a tapé "rconnect" sans nom de machine
if [ -z "$nouvelle_machine" ];then
	echo "Usage :rconnect nom_machine" >&2
	return 1
fi
if [ "$nouvelle_machine" = "$machine" ];then
	echo "Tu es déja connecté sur $machine" >&2
	return 1
fi 
if grep -Fxq -- "$nouvelle_machine" donnees/machines.txt;then
	if grep -Fxq -- "$utilisateur|$nouvelle_machine" donnees/autorisations.txt || [ "$utilisateur" = "root" ];then
		pile_connexions+=("$id_session|$pid|$utilisateur|$machine|active|$date_connexion|$heure_connexion")
		ancien_id="$id_session"
		ancienne_ligne="$id_session|$pid|$utilisateur|$machine|suspendue|$date_connexion|$heure_connexion"
		machine="$nouvelle_machine"
		((numero_connexion++))
		id_session="${pid}_${numero_connexion}"
		date_connexion=$(date '+%Y-%m-%d')
		heure_connexion=$(date '+%H:%M:%S')
		# Une seule section verrouillée : la session suspendue et la nouvelle apparaissent ensemble.
		{ flock -x 9 && sed -i "/^${ancien_id}|/d" donnees/sessions.txt && echo "$ancienne_ligne" >> donnees/sessions.txt && echo "$id_session|$pid|$utilisateur|$machine|active|$date_connexion|$heure_connexion" >> donnees/sessions.txt; } 9>> donnees/.lock
		echo "Accès autorisé pour $utilisateur sur $nouvelle_machine"
	else
                echo "Accès refusé pour $utilisateur sur $nouvelle_machine" >&2
		return 1 
	fi
else
	echo "Machine inconnue : $nouvelle_machine" >&2
	return 1
fi
}
