#!/bin/bash

CURRENT=$(envycontrol --query 2>/dev/null || echo "unknown")
OPTIONS="🔋 Eco (Integrated)\n⚡ Standard (Hybrid)\n🎮 Performance (NVIDIA)"

CHOICE=$(echo -e "$OPTIONS" | rofi -dmenu -i -p "GPU Mode [Current: $CURRENT]")

case "$CHOICE" in
    *"Eco"*)
        pkexec envycontrol -s integrated
        ;;
    *"Standard"*)
        pkexec envycontrol -s hybrid
        ;;
    *"Performance"*)
        pkexec envycontrol -s nvidia
        ;;
    *)
        exit 0
        ;;
esac

REBOOT=$(echo -e "Yes, Reboot Now\nNo, Later" | rofi -dmenu -i -p "Reboot required to apply mode. Reboot now?")
if [[ "$REBOOT" == "Yes, Reboot Now" ]]; then
    reboot
fi
