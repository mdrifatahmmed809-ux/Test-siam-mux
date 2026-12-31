# Siam Termux: animation + multi session (max 10)
PASSFILE="$HOME/.myterm/pass"
HISTIGNORE="*session *:off *"

_hash() { printf '%s' "$1" | sha256sum | cut -d' ' -f1; }
_setpass() {
  [ -s "$PASSFILE" ] && return
  local p; read -rsp "নতুন secret password দিন: " p; echo
  [ -n "$p" ] || return 1
  mkdir -p "$HOME/.myterm"; _hash "$p" > "$PASSFILE"
}
_check() { [ "$(_hash "$1")" = "$(cat "$PASSFILE")" ] || { echo "ভুল password"; return 1; }; }
_num() { case "$1" in [1-9]|10) return 0;; *) echo "session 1 থেকে 10"; return 1;; esac; }

# on 1 bot.py  -> session 1 এ background এ চালু
on() {
  _num "$1" && _setpass || return
  [ -f "$2" ] || { echo "লিখুন: on 1 bot.py"; return 1; }
  tmux has-session -t "=s$1" 2>/dev/null && { echo "session $1 আগে থেকেই চালু"; return 1; }
  termux-wake-lock
  tmux new-session -d -s "s$1" "python $HOME/run.py $(printf '%q' "$(realpath "$2")"); exec bash"
  echo "session $1 চালু হলো"
}
_open() { _num "$1" && _check "$2" && tmux attach -t "=s$1"; }
# off 1 password
off() { _num "$1" && _check "$2" && tmux kill-session -t "=s$1" && echo "session $1 বন্ধ"; }
sessions() { tmux ls 2>/dev/null || echo "কোনো session চালু নেই"; }
# 1session password ... 10session password
for i in 1 2 3 4 5 6 7 8 9 10; do eval "${i}session() { _open $i \"\$1\"; }"; done

_intro() {
  clear
  for line in "★  S I A M   T E R M U X  ★" "Developer by Siam vai" "Telegram: @sellerbuyer69"; do
    printf '\e[1;3%sm  ' $((RANDOM % 6 + 1))
    for ((j=0; j<${#line}; j++)); do printf '%s' "${line:j:1}"; sleep 0.04; done
    printf '\e[0m\n'
  done
  echo
}

# manual install: add package-name
add() { python -m pip install "$@"; }

run() { python ~/run.py "$@"; }

# go <command>  -> আনুমানিক Live %
go() (
  "$@" > ~/go.log 2>&1 < /dev/null &
  pid=$!; p=0
  while kill -0 $pid 2>/dev/null; do
    [ $p -lt 99 ] && p=$((p+1)); printf '\rLive %d%%' $p; sleep 1
  done
  if wait $pid; then printf '\r100%% ✅ Success\n'
  else printf '\r❌ Failed\n'; tail -n 5 ~/go.log; exit 1; fi
)

# log লুকানো থাকে, শুধু সবুজ % ; প্রশ্ন এলে Y/N
LOG="$HOME/.myterm/install.log"
_bar() {
  local f e
  printf -v f '%*s' $(($1 / 5)) ''
  printf -v e '%*s' $((20 - $1 / 5)) ''
  printf '\r\e[1;32m%s\e[0;90m%s %3d%%\e[0m' "${f// /━}" "${e// /━}" "$1"
}
dl() (
  mkdir -p ~/.myterm; st=~/.myterm/status; q=~/.myterm/answer
  : > "$LOG"; : > $st; rm -f $q; mkfifo $q; exec 4<>$q
  _bar 1; seen=0
  { apt-get update -qq && apt-get install -y -o Dpkg::Use-Pty=0 -o APT::Status-Fd=3 "$@"; } <&4 3>$st >"$LOG" 2>&1 &
  pid=$!; last=1; asked=0
  while kill -0 $pid 2>/dev/null; do
    IFS=: read -r type name pct msg <<< "$(tail -n 1 $st)"
    pct=${pct%.*}; p=0
    [ "$type" = dlstatus ] && p=$((pct * 70 / 100))
    [ "$type" = pmstatus ] && p=$((70 + pct * 29 / 100))
    [ $p -gt $last ] && last=$p
    size=$(stat -c %s "$LOG")
    if [ -f ~/.myterm/showlog ]; then tail -c +$((seen + 1)) "$LOG" | head -c $((size - seen)); seen=$size
    else _bar $last; fi
    if [ $size -ne $asked ] && tail -c 80 "$LOG" | tail -n 1 | grep -qE '(\?|\[[Yy]/[Nn]\]) *$'; then
      printf '\n'; tail -n 1 "$LOG"; printf '\n'
      read -rp "Y / N লিখে Enter: " a
      echo "${a:-N}" >&4; asked=$size
    fi
    sleep 0.5
  done
  if wait $pid; then _bar 100; echo; else printf '\n❌ হয়নি। দেখতে লিখুন: log show\n'; exit 1; fi
)
# log show -> log দেখাবে,  log hide -> আবার লুকাবে
log() {
  mkdir -p ~/.myterm
  case "$1" in
    hide) rm -f ~/.myterm/showlog; clear;;
    *) touch ~/.myterm/showlog; if [ -s "$LOG" ]; then cat "$LOG"; else echo "log খালি"; fi;;
  esac
}

pkg() {
  case "$1" in
    install|in|i) shift; local a=(); for x; do [ "$x" = -y ] || a+=("$x"); done; dl "${a[@]}";;
    *) command pkg "$@";;
  esac
}
# pip-এর % আনুমানিক
pip() {
  [ "$1" = install ] || { command pip "$@"; return; }
  [ -f ~/.myterm/showlog ] && { command pip "$@" 2>&1 | tee "$LOG"; return; }
  ( command pip "$@" --progress-bar off --no-color >"$LOG" 2>&1 </dev/null &
    pid=$!; p=1
    while kill -0 $pid 2>/dev/null; do _bar $p; [ $p -lt 99 ] && p=$((p+1)); sleep 1; done
    if wait $pid; then _bar 100; echo; else printf '\n❌ হয়নি। দেখতে লিখুন: log show\n'; exit 1; fi )
}

# home menu
_home() {
  printf '\e[1;35m╭──────────────────────────╮\n'
  local l
  for l in "nano bot.py   : code paste" "run bot.py    : চালু" "on 1 bot.py   : background" \
           "1session PASS : ভেতরে যান" "off 1 PASS    : বন্ধ" "log show/hide : log"; do
    printf '  \e[1;36m%s\e[0m\n' "$l"
  done
  printf '\e[1;35m╰──────────────────────────╯\e[0m\n'
}
clear() { command clear; _home; }

# প্রথমবার: permission-এর জন্য অপেক্ষা, তারপর download
touch ~/.hushlogin
if [ -z "$TMUX" ]; then
  for ((i=0; i<60; i++)); do ls /sdcard >/dev/null 2>&1 && break; sleep 1; done
  _intro
  if ! command -v python >/dev/null || ! command -v tmux >/dev/null || ! command -v nano >/dev/null; then
    dl python python-pip tmux nano && sleep 1
  fi
  command -v python >/dev/null && command clear
  _home
fi
PS1='\[\e[1;32m\]$ \[\e[0m\]'
