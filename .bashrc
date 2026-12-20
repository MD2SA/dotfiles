# If not running interactively, don't do anything (leave this at the top of this file)
[[ $- != *i* ]] && return

# All the default Omarchy aliases and functions
# (don't mess with these directly, just overwrite them here!)
# /etc/omarchy.conf is written by omarchy-dev-link. When absent, force the
# package default instead of preserving a stale inherited dev-link value before
# we decide which rc file to source.
if [[ -f /etc/omarchy.conf ]]; then
  source /etc/omarchy.conf
  export OMARCHY_PATH="${OMARCHY_PATH:-/usr/share/omarchy}"
else
  export OMARCHY_PATH=/usr/share/omarchy
fi
source "$OMARCHY_PATH/default/bash/rc"

export PATH="$HOME/.local/bin:$PATH"
export PATH="$HOME/.local/share/npm/bin:$PATH"

# XDG configs
export WINEPREFIX="$XDG_DATA_HOME/wineprefixes/default"
export NPM_CONFIG_USERCONFIG="$XDG_CONFIG_HOME/npm/npmrc"
export MAVEN_OPTS="-Dmaven.repo.local=$XDG_DATA_HOME/maven/repository"
export MAVEN_ARGS="--settings $XDG_CONFIG_HOME/maven/settings.xml"
export GRADLE_USER_HOME="$XDG_DATA_HOME/gradle"
export DOCKER_CONFIG="$XDG_CONFIG_HOME"/docker
export NUGET_PACKAGES="$XDG_CACHE_HOME"/NuGetPackages
export XCOMPOSEFILE="$XDG_CONFIG_HOME"/X11/xcompose
export GNUPGHOME="$HOME/.local/share/gnupg"
export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
export WGETRC="$XDG_CONFIG_HOME/wget/wgetrc"
export CARGO_HOME="$XDG_DATA_HOME/cargo"
export PUB_CACHE="$XDG_DATA_HOME/pub-cache"
export MAVEN_USER_HOME="$XDG_DATA_HOME/maven"
export PM2_HOME="$XDG_STATE_HOME/pm2"
export NPM_CONFIG_CACHE="$XDG_CACHE_HOME/npm"
export HISTFILE="$XDG_STATE_HOME/bash/history"

# Alias
alias clip="wl-copy"
alias vim="nvim"
alias ld="lazydocker"
cpp() {
    file="$1"
    name="$(basename "${file%.*}")"
    out="/tmp/$name"

    g++ -std=gnu++20 -O2 -Wall "$file" -o "$out" && "$out"
}

# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
*":$PNPM_HOME:"*) ;;
*) export PATH="$PNPM_HOME:$PATH" ;;
esac
# pnpm end

# Add JBang to environment
alias j!=jbang
export PATH="$HOME/.jbang/bin:$PATH"

alias nh='HISTFILE=/dev/null'


# Added by Antigravity CLI installer
export PATH="$HOME/.local/bin:$PATH"
