# If you come from bash you might have to change your $PATH.
export HOST=$(uname -n)
export XDG_CONFIG_HOME=$HOME/.config
export PATH=/usr/sbin:/usr/bin:/sbin:/bin:/usr/local/bin/:/snap/bin:/usr/games
# Path to your oh-my-zsh installation.
export PATH=$PATH:$HOME/bin:$HOME/dotfiles/bin:$HOME/.config/composer/vendor/bin:$HOME/.local/bin:$HOME/dotfiles/bin
export ZSH="$HOME/.oh-my-zsh"

# ==================================================
# local specific configuration
localConf=$HOME/.local.conf
if [ -f $localConf ]; then
    # this file should not be versionned
    . $localConf
fi

# Set name of the theme to load --- if set to "random", it will
# load a random theme each time oh-my-zsh is loaded, in which case,
# to know which specific one was loaded, run: echo $RANDOM_THEME
# See https://github.com/robbyrussell/oh-my-zsh/wiki/Themes
#ZSH_THEME="robbyrussell"
# robbyrussel - git: = tyteck
ZSH_THEME="tyteck"

# Set list of themes to pick from when loading at random
# Setting this variable when ZSH_THEME=random will cause zsh to load
# a theme from this variable instead of looking in ~/.oh-my-zsh/themes/
# If set to an empty array, this variable will have no effect.
# ZSH_THEME_RANDOM_CANDIDATES=( "robbyrussell" "agnoster" )

# Uncomment the following line to use case-sensitive completion.
# CASE_SENSITIVE="true"

# Uncomment the following line to use hyphen-insensitive completion.
# Case-sensitive completion must be off. _ and - will be interchangeable.
# HYPHEN_INSENSITIVE="true"

# Uncomment the following line to disable bi-weekly auto-update checks.
# DISABLE_AUTO_UPDATE="true"

# Uncomment the following line to automatically update without prompting.
DISABLE_UPDATE_PROMPT="true"

# Uncomment the following line to change how often to auto-update (in days).
export UPDATE_ZSH_DAYS=15

# Uncomment the following line if pasting URLs and other text is messed up.
# DISABLE_MAGIC_FUNCTIONS=true

# Uncomment the following line to disable colors in ls.
# DISABLE_LS_COLORS="true"

# Uncomment the following line to disable auto-setting terminal title.
# DISABLE_AUTO_TITLE="true"

# Uncomment the following line to enable command auto-correction.
# ENABLE_CORRECTION="true"

# Uncomment the following line to display red dots whilst waiting for completion.
# COMPLETION_WAITING_DOTS="true"

# Uncomment the following line if you want to disable marking untracked files
# under VCS as dirty. This makes repository status check for large repositories
# much, much faster.
# DISABLE_UNTRACKED_FILES_DIRTY="true"

# Uncomment the following line if you want to change the command execution time
# stamp shown in the history command output.
# You can set one of the optional three formats:
# "mm/dd/yyyy"|"dd.mm.yyyy"|"yyyy-mm-dd"
# or set a custom format using the strftime function format specifications,
# see 'man strftime' for details.
# HIST_STAMPS="mm/dd/yyyy"

# Would you like to use another custom folder than $ZSH/custom?
ZSH_CUSTOM=$HOME/dotfiles/oh-my-zsh/custom/

# Which plugins would you like to load?
# Standard plugins can be found in ~/.oh-my-zsh/plugins/*
# Custom plugins may be added to ~/.oh-my-zsh/custom/plugins/
# Example format: plugins=(rails git textmate ruby lighthouse)
# Add wisely, as too many plugins slow down shell startup.
plugins=(z tyteck gitmore laradocker)

source $ZSH/oh-my-zsh.sh

# User configuration

# export MANPATH="/usr/local/man:$MANPATH"

# You may need to manually set your language environment
# export LANG=en_US.UTF-8

# Preferred editor for local and remote sessions
export EDITOR='vim'

# Compilation flags
# export ARCHFLAGS="-arch x86_64"

# History settings.
HISTFILE=~/.zsh_history
HISTCONTROL='erasedups:ignoreboth' # Erase duplicates
HISTFILESIZE=50000                 # Max size of history file
HISTIGNORE=?:??                    # Ignore one and two letter commands
HISTSIZE=50000                     # Amount of history to save
setopt appendhistory

# Set personal aliases, overriding those provided by oh-my-zsh libs,
# plugins, and themes. Aliases can be placed here, though oh-my-zsh
# users are encouraged to define aliases within the ZSH_CUSTOM folder.
# For a full list of active aliases, run `alias`.
#
# Example aliases
# alias zshconfig="mate ~/.zshrc"
# alias ohmyzsh="mate ~/.oh-my-zsh"

# Disable globbing on the remote path.
#alias scp='noglob scp_wrap'
#function scp_wrap {
#  local -a args
#  local i
#  for i in "$@"; do case $i in
#	(*:*) args+=($i) ;;
#	(*) args+=(${~i}) ;;
#  esac; done
#  command scp "${(@)args}"
#}

. $HOME/dotfiles/coloredMessage.sh

if [ "$HOST" = "tour-fred" ]; then
    . $HOME/dotfiles/dbAliases.sh
fi

if [ "$HOST" = "actual-laptop" ]; then
    . $HOME/dotfiles/bin/actual.zsh
fi

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"                   # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion" # This loads nvm bash_completion

# pnpm
export PNPM_HOME="/home/fred/.local/share/pnpm"
case ":$PATH:" in
*":$PNPM_HOME:"*) ;;
*) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# Claude Code : compte pro (Actualgroup, ~/.claude) ou perso (Claude Pro, ~/.claude-perso)
_claude_is_perso() {
    local dir=${PWD:A}
    case "$dir/" in
        $HOME/Personal/*) return 0 ;;
        $HOME/Projects/(perso|freebox|eedomus)/*) return 0 ;;
        $HOME/dotfiles/*) return 1 ;;
    esac
    git -C "$dir" remote get-url origin 2>/dev/null | grep -q 'perso\.github\.com'
}
claude() {
    if [ -n "$CLAUDE_CONFIG_DIR" ]; then command claude "$@"
    elif _claude_is_perso; then CLAUDE_CONFIG_DIR=$HOME/.claude-perso command claude "$@"
    else command claude "$@"
    fi
}
# Synchro des conversations : une ligne "dossier dossier_sur_minipc" par projet dans ~/.config/claude-sync
_conv_sync() {  # pull | push
    local conf=$HOME/.config/claude-sync remote here
    [[ -r $conf ]] || return 0
    remote=$(awk -v d="$PWD" '$1 == d { print $2; exit }' "$conf")
    [[ -n $remote ]] || return 0
    here=$HOME/.claude-perso/projects/${PWD//[^a-zA-Z0-9]/-}/
    local -a cmd=(rsync -rtu --chmod=D700,F600 --backup --suffix=.bak '--exclude=*.bak' -e 'ssh -o ConnectTimeout=3')
    mkdir -p "$here"
    if [[ $1 == pull ]]; then command $cmd "minipc:$remote/" "$here"
    else command $cmd "$here" "minipc:$remote/"
    fi || echo "⚠ synchro des conversations ($1) échouée" >&2
}
gilbert() {
    local rc
    _conv_sync pull
    CLAUDE_CONFIG_DIR=$HOME/.claude-perso command claude "$@"
    rc=$?
    _conv_sync push
    return $rc
}
gr() { gilbert --resume "$@"; }
claude-pro() { env -u CLAUDE_CONFIG_DIR claude "$@"; }

# Signature AMO de l'extension Shotbox (clés dans ~/.config/amo/keys.env, hors dépôt)
alias shotbox-sign='cd ~/Personal/firefox/shotbox && source ~/.config/amo/keys.env && npx web-ext sign --channel=unlisted'
alias fresh-sign='(cd ~/Projects/fresh-bridge && source ~/.config/amo/keys.env && npx web-ext sign --channel=unlisted --source-dir=extension --artifacts-dir=web-ext-artifacts)'

# Lance Claude Code sur la skill /support (args : capture, URL ou numéro du ticket)
# --force : ne pas attendre les 10 à 25 minutes après le dernier ticket résolu
sup() {
  local -a args=("${(@)argv:#--force}")
  cd ~/Projects/support || return
  (( ${#args} < $# )) || fresh attendre || return
  claude "/support ${args[*]}"
}
