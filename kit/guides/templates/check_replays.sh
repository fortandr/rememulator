#!/bin/zsh
# check_replays.sh [--record name...]: replays every script named in scripts/expected.txt with no window and
# compares frames, hash and changed tiles. With --record, writes a new expected line for the named scripts only.
# Deletes nothing. Each run is stopped after LIMIT seconds (macOS has no `timeout`).
cd "$(dirname "$0")/.." || exit 1
ROM="$(cat rom-path.local)"; LIMIT=${LIMIT:-300}; E=scripts/expected.txt; bad=0
run() {  # name, extra options: prints "frames|hash|tiles", or nothing on failure
  local log; log=$(mktemp)
  godot --headless --path . -- --rom "$ROM" --script "$PWD/scripts/$1.txt" ${=2} > $log 2>&1 & local pid=$! t=0
  while kill -0 $pid 2>/dev/null; do sleep 1; t=$((t+1)); [ $t -ge $LIMIT ] && { kill $pid; echo "  FAILED: stopped after $LIMIT s" >&2; }; done
  grep ERROR $log >&2 && echo "  FAILED: ERROR printed" >&2
  grep -q "effects in step true" $log || echo "  FAILED: no 'effects in step true'" >&2
  grep -E "^frames [0-9]+ hash [0-9a-f]+ changed tiles [0-9]+" $log | tail -1 | awk '{print $2"|"$4"|"$7}'
  rm -f $log
}
if [ "$1" = "--record" ]; then
  shift; [ $# -gt 0 ] || { echo "name the scripts to record"; exit 1; }
  for name in "$@"; do
    opts=$(awk -F'|' -v n="$name" '{k=$1; gsub(/ /,"",k)} k==n {o=$2; sub(/^ +/,"",o); sub(/ +$/,"",o); print o}' $E)
    got=$(run "$name" "$opts"); [ -n "$got" ] || { echo "FAILED $name: no result line"; exit 1; }
    grep -v "^$name *|" $E > $E.new; echo "$name | $opts | ${got%%|*} | ${${got#*|}%|*} | ${got##*|}" >> $E.new; mv $E.new $E
    echo "recorded $name: $got"
  done; exit 0
fi
grep -v '^#' $E | while IFS='|' read -r name opts frames hash tiles; do
  name=${name// /}; [ -n "$name" ] || continue; opts="${opts## }"; want="${frames// /}|${hash// /}|${tiles// /}"
  got=$(run "$name" "$opts")
  if [ "$got" = "$want" ]; then echo "ok        $name $got"; else echo "DIFFERENT $name found '$got' expected '$want'"; bad=1; fi
done
exit $bad
