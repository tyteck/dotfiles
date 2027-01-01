#!/bin/bash
# This script is installing tools I'm using every day

## PHP and all required tools
sudo apt update -y &&
    sudo apt-get install -y ansible supervisor curl wget plocate htop jq fonts-firacode gnome-tweaks php-cli php-curl php-xml php-mbstring screen terminator tree vim gnome-browser-connector &&
    sudo apt-get remove -y apache2 libreoffice-base-core thunderbird

# installing composer
"$(dirname "$0")/install-composer.sh"

sudo apt autoremove -y
