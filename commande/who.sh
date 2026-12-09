#!/bin/bash

who(){
while IFS= read -r ligne
do
	machine_lue=$(echo "$ligne" | cut -d '|' -f4)
	if [ "$machine_lue" = "$machine" ]; then
		echo "$ligne" | cut -d '|' -f3,6,7
	fi
done < donnees/sessions.txt
}
