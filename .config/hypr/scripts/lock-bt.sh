#!/usr/bin/env bash
MAC=$(bluetoothctl devices Connected 2>/dev/null | awk '{print $2}' | head -n 1)
if [ -n "$MAC" ]; then
    NAME=$(bluetoothctl info "$MAC" 2>/dev/null | awk -F'Name: ' '/Name:/{print $2; exit}')
    DEV=$(upower -e 2>/dev/null | grep -E 'headset|audio|bose|sony|jbl|airpods' | head -n 1)
    if [ -n "$DEV" ]; then
        PCT=$(upower -i "$DEV" 2>/dev/null | awk '/percentage:/{print $2; exit}')
        echo " ${NAME:-BT} ($PCT)"
    else
        echo " ${NAME:-BT}"
    fi
else
    echo " Sin dispositivo"
fi