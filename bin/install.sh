#!/bin/bash
# This script is installing a whole machine, it can be safely run again.
# Usage : install.sh [--desktop]
set -e

case "$1" in
'' | --desktop) ;;
*)
    echo "Usage: $(basename "$0") [--desktop]" >&2
    exit 1
    ;;
esac

if [ "$(id -u)" = 0 ]; then
    echo "Run me as your normal user, not as root." >&2
    exit 1
fi

cd "$(dirname "$0")"
user=$(id -un)

# sudo without password
echo "$user ALL=(ALL) NOPASSWD: ALL" | sudo tee "/etc/sudoers.d/$user" >/dev/null
sudo chmod 440 "/etc/sudoers.d/$user"

sudo apt update
sudo apt install -y vim git rsync curl wget
sudo update-alternatives --set editor /usr/bin/vim.basic

# dotfiles come after oh-my-zsh, which creates its own .zshrc
[ -d ~/.oh-my-zsh ] || RUNZSH=no CHSH=no ./install-oh-my-zsh.sh
sudo chsh -s "$(command -v zsh)" "$user"
./install-dotfiles.sh
[ -d ~/.vim/bundle/Vundle.vim ] || ./install-vim-vundle.sh

if [ "$1" = "--desktop" ]; then
    ./install-required-tools.sh
    ./install-joplin.sh
    ./install-vscode.sh
    ./install-system-monitor.sh
fi

# new ssh key for this machine : no need to keep the old one
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -C "$user@$(uname -n)"

# the repository was cloned with https, ssh is needed to push
git remote set-url origin git@github.com:tyteck/dotfiles.git

echo "Add this key on https://github.com/settings/keys"
cat ~/.ssh/id_ed25519.pub
echo "then check it with : ssh -T git@github.com"
