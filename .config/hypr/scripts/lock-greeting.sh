#!/usr/bin/env bash
H=$(date +%H)
if [ "$H" -lt 12 ]; then
    echo "Buenos Dias, srluis2080 "
elif [ "$H" -lt 18 ]; then
    echo "Buenas Tardes, srluis2080 "
else
    echo "Buenas Noches, srluis2080 "
fi