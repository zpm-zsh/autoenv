#!/usr/bin/env zsh
#
# Envfiles are shell code that runs on cd, so everything around the approval
# step has to stay trustworthy: the file shown to the user must not be able to
# rewrite the terminal, the authorization file must not be world-readable, and
# directory names must reach the walk unmodified.

emulate -L zsh

local here=${0:A:h}
local plugin=${AUTOENV_TEST_PLUGIN:-${here:h}}
local -i failed=0

check() {
  local label=$1 want=$2 got=$3
  if [[ "$want" == "$got" ]]; then
    print "PASS  $label"
  else
    print "FAIL  $label -- want '$want' got '$got'"
    (( ++failed ))
  fi
}

local root=$(mktemp -d)

# Escape sequences in an unauthorized envfile must be shown inertly.
mkdir -p $root/start $root/evil
print -r -- $'echo hi\e[2J\e]0;pwned\a' > $root/evil/.in
local probe=$(mktemp)
cat > $probe <<PROBE
export XDG_STATE_HOME=\$(mktemp -d)
export AUTOENV_AUTH_FILE=\$XDG_STATE_HOME/auth
export AUTOENV_IN_FILE=.in AUTOENV_OUT_FILE=.out
fpath+=( $plugin/functions )
autoload -Uz add-zsh-hook autoenv_chdir autoenv_check_and_run autoenv_check_and_exec
add-zsh-hook chpwd autoenv_chdir
builtin cd $root/start
builtin cd $root/evil
PROBE
mkdir -p $root/nobat
print '#!/bin/sh\nexit 1' > $root/nobat/bat
chmod +x $root/nobat/bat
local out=$(PATH=$root/nobat:$PATH zsh -f -i -c "source $probe" <<< 'n' 2>&1)
local raw=no shown=no
[[ $out == *$'\e'* ]] && raw=yes
[[ $out == *'echo hi'* ]] && shown=yes
check "approval prompt shows no raw escape characters" "no" "$raw"
check "approval prompt still shows the envfile" "yes" "$shown"

# Directory names containing backslashes must not be interpreted.
local bsdir=$root/'back\nslash'
mkdir -p $bsdir
print 'export BS_RAN=yes' > $bsdir/.in
cat > $probe <<PROBE
export XDG_STATE_HOME=\$(mktemp -d)
export AUTOENV_AUTH_FILE=\$XDG_STATE_HOME/auth
export AUTOENV_IN_FILE=.in AUTOENV_OUT_FILE=.out
print -r -- "${(q)bsdir}/.in:$(sha1sum $bsdir/.in | cut -d' ' -f1)" > \$AUTOENV_AUTH_FILE
fpath+=( $plugin/functions )
autoload -Uz add-zsh-hook autoenv_chdir autoenv_check_and_run autoenv_check_and_exec
add-zsh-hook chpwd autoenv_chdir
builtin cd $root/start
builtin cd ${(q)bsdir}
print "BS_RAN=\${BS_RAN:-no}"
PROBE
out=$(zsh -f -c "source $probe" </dev/null 2>&1)
local -a lines=( ${(f)out} )
check "backslash in a directory name does not break the walk" "BS_RAN=yes" "${lines[(r)BS_RAN=*]}"

# The authorization file is created private, and left alone when it exists.
local state=$(mktemp -d)
zsh -f -c "XDG_STATE_HOME=$state; source $plugin/autoenv.plugin.zsh" </dev/null >/dev/null 2>&1
check "authorization file is created mode 600" "600" "$(stat -c %a $state/zsh/autoenv_authorized)"

chmod 640 $state/zsh/autoenv_authorized
touch -d '2001-01-01' $state/zsh/autoenv_authorized
zsh -f -c "XDG_STATE_HOME=$state; source $plugin/autoenv.plugin.zsh" </dev/null >/dev/null 2>&1
check "existing authorization file is not touched on load" "640 2001-01-01" "$(stat -c '%a %y' $state/zsh/autoenv_authorized | cut -c1-14)"

(( failed )) && exit 1
exit 0
