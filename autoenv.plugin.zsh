#!/usr/bin/env zsh

# Standarized $0 handling, following:
# https://z-shell.github.io/zsh-plugin-assessor/Zsh-Plugin-Standard
0="${${ZERO:-${0:#$ZSH_ARGZERO}}:-${(%):-%N}}"
0="${${(M)0:#/*}:-$PWD/$0}"

[ -z "$XDG_STATE_HOME" ]  && export XDG_STATE_HOME="$HOME/.local/state"

# $PMSPEC containing `f` means the plugin manager has already put functions/ on
# fpath. Some managers export PMSPEC, so a child shell inherits the claim with
# no manager loaded and the functions never resolve -- every cd then silently
# does nothing. Check fpath itself, which is what the claim is about anyway.
if [[ -z ${fpath[(r)${0:h}/functions]} ]] {
  fpath+=( "${0:h}/functions" )
}

autoload -Uz autoenv_chdir autoenv_check_and_run autoenv_check_and_exec

: ${AUTOENV_AUTH_FILE:="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/autoenv_authorized"}
: ${AUTOENV_IN_FILE:='.in'}
: ${AUTOENV_OUT_FILE:='.out'}

# Normalize file path
AUTOENV_AUTH_FILE=${AUTOENV_AUTH_FILE:A}

[[ -d ${AUTOENV_AUTH_FILE:h} ]] || command mkdir -p -- ${AUTOENV_AUTH_FILE:h}

# The file lists which envfiles may run, so only the owner may read or write it
if [[ ! -f $AUTOENV_AUTH_FILE ]]; then
  (umask 077; : >> $AUTOENV_AUTH_FILE)
fi

autoload -Uz add-zsh-hook
add-zsh-hook chpwd autoenv_chdir

OLDPWD=''
autoenv_chdir
