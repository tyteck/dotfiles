#!/bin/bash
# Maintainer : frederick tyteca <frederick@tyteca.net>
# This script's only goal is to prepare my dev environment
# It replaces some configuration files with symlinks to this repository :
# - .zshrc
# - .vimrc
# - .gitconfig
# - terminator
# - docker config.json
#
# bash is only used until zsh is installed, so its files are left untouched.
#
VERBOSE=false

usage() {
    echo "Usage: $(basename "$0") [-v|--verbose] [-h|--help]"
    echo "Replace configuration files in \$HOME with symlinks to ~/dotfiles."
    echo "Existing files are kept with a .bak suffix."
}

verbose() {
    if [ "$VERBOSE" = true ]; then
        echo "$*"
    fi
}

error() {
    echo "ERROR: $*" >&2
}

backup() {
    local itemToBackup=$1
    local backupItem="${itemToBackup}.bak"
    # never overwrite a previous backup
    if [ -e "$backupItem" ] || [ -L "$backupItem" ]; then
        backupItem="${itemToBackup}.$(date +%Y%m%d%H%M%S).bak"
    fi
    verbose "Backing up ${itemToBackup} => ${backupItem}"
    mv -T "$itemToBackup" "$backupItem"
}

#
# Getting params
#
while [ $# -gt 0 ]; do
    case $1 in
    '-?' | '-h' | '--help')
        usage
        exit 0
        ;;
    '-v' | '--verbose')
        VERBOSE=true
        ;;
    *)
        error "Unknown option $1"
        usage >&2
        exit 1
        ;;
    esac
    shift
done

if [ -z "$HOME" ]; then
    error "Environment variable HOME not set, I prefer to stop !"
    exit 1
fi

#
# Files I will replace with symlinks to their dotfiles equivalent.
#
dotfiles="$HOME/dotfiles"
declare -A itemsToReplace
itemsToReplace["$HOME/.config/terminator"]="$dotfiles/terminator"
itemsToReplace["$HOME/.docker/config.json"]="$dotfiles/docker/config.json"
itemsToReplace["$HOME/.vimrc"]="$dotfiles/.vimrc"
itemsToReplace["$HOME/.zshrc"]="$dotfiles/.zshrc"
itemsToReplace["$HOME/.gitconfig"]="$dotfiles/.gitconfig"

exitCode=0
for itemToReplace in "${!itemsToReplace[@]}"; do
    #
    # itemToReplace = the original item
    # targetItem = the item in the git dotfiles
    #
    targetItem=${itemsToReplace[$itemToReplace]}

    if [ ! -e "$targetItem" ]; then
        error "${targetItem} does not exist, skipping ${itemToReplace}."
        exitCode=1
        continue
    fi

    if [ -L "$itemToReplace" ] && [ "$(readlink "$itemToReplace")" = "$targetItem" ]; then
        verbose "${itemToReplace} is already linked."
        continue
    fi

    if ! mkdir -p "$(dirname "$itemToReplace")"; then
        error "Creating folder $(dirname "$itemToReplace") has failed."
        exitCode=1
        continue
    fi

    # -L is needed too : -e is false for a broken symlink
    if [ -e "$itemToReplace" ] || [ -L "$itemToReplace" ]; then
        if ! backup "$itemToReplace"; then
            error "Backup of ${itemToReplace} has failed, skipping it."
            exitCode=1
            continue
        fi
    fi

    echo "Creating symlink ${itemToReplace} => ${targetItem}"
    if ! ln -s "$targetItem" "$itemToReplace"; then
        error "Creating symlink ${itemToReplace} => ${targetItem} has failed."
        exitCode=1
    fi
done

exit $exitCode
