#!/bin/bash

rusers() {
cut -d '|' -f 3,4,6,7 donnees/sessions.txt
}
