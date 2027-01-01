# Config files and shortcut for my usage of linux

## Introduction
I'm working on linux (ubuntu 18.04) from multiple places (work, vps, home) and 
this is the best way (til now) I found to use same aliases/conf on every 
server/machine 

## Réinstaller une machine
> ⚠️ Pas d'Ubuntu 20.04 sur le MSI-Laptop (carte réseau non supportée, son uniquement en HDMI)

1. Créer l'utilisateur `fred` dans l'installeur, avec les droits sudo
   (Debian : laisser le mot de passe root vide).
   Sur un VPS, en root : `adduser fred && adduser fred sudo`
2. Lancer, en tant que `fred` :
   ```
   sudo apt update && sudo apt install -y git
   git clone https://github.com/tyteck/dotfiles.git ~/dotfiles
   ~/dotfiles/bin/install.sh            # serveur
   ~/dotfiles/bin/install.sh --desktop  # poste de travail
   ```
   Pas besoin de l'ancienne clé SSH : le script en crée une nouvelle.
3. Ajouter la clé affichée sur https://github.com/settings/keys, puis tester : `ssh -T git@github.com`
4. Se reconnecter pour passer sous zsh

## Dotfiles only
```
~/dotfiles/bin/install-dotfiles.sh
```
Links .zshrc, .vimrc, .gitconfig, terminator and docker config to this repository.
Existing files are kept with a `.bak` suffix. bash files are not managed (zsh only).

## VSCode settings
VSCode is a great ide, but sharing same conf from all places is much greater :).

```
if [ -f .config/Code/User/settings.json ];then mv .config/Code/User/settings.json .config/Code/User/settings.json.back;fi
ln -s ~/dotfiles/vscode_setting.json ~/.config/Code/User/settings.json

if [ -f .config/Code/User/keybindings.json ];then mv .config/Code/User/keybindings.json .config/Code/User/keybindings.json.back;fi
ln -s ~/dotfiles/vscode_keybindings.json .config/Code/User/keybindings.json

if [ -d .config/Code/User/snippets ];then mv .config/Code/User/snippets .config/Code/User/snippets.back;fi
rm -rfv ~/.config/Code/User/snippets && ln -s ~/dotfiles/vscode_snippets ~/.config/Code/User/snippets
```


## docker ps/images settings
```
ln -s ~/dotfiles/docker_config.json ~/.docker/config.json
```


## Claude Code status line
```
ln -s ~/dotfiles/claude/statusline.sh ~/.claude/statusline.sh
```
Puis dans `~/.claude/settings.json` :
```json
"statusLine": { "type": "command", "command": "~/.claude/statusline.sh", "padding": 0, "refreshInterval": 10 }
```
