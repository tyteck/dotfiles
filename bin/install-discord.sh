#!/bin/bash
# This script is installing (or updating) discord from the official .deb
set -e

tmpDir=$(mktemp -d)
trap 'rm -rf "$tmpDir"' EXIT
# apt's sandbox user (_apt) must be able to read the package
chmod 755 "$tmpDir"

#
# Installing discord
#
wget -O "$tmpDir/discord.deb" "https://discord.com/api/download?platform=linux&format=deb"

sudo apt-get install -y "$tmpDir/discord.deb"
