#!/usr/bin/env bash
set -uo pipefail

app="$1"
kind="$2"
type="$3"
result="${RUNNER_TEMP:-/tmp}/native_crash_$kind.json"

timeout 180 "$app" crash "$kind"
status=$?
if [[ $status -eq 0 || $status -eq 124 ]]; then
  echo "The app did not crash on $kind: it ended with $status." >&2
  exit 1
fi
echo "The app crashed on $kind with $status."

timeout 180 "$app" check "$type" "$result"
status=$?
if [[ -f "$result" ]]; then
  cat "$result"
  echo
fi
if [[ $status -ne 0 ]]; then
  echo "Blackbox did not keep the $type crash: the check ended with $status." >&2
  exit 1
fi
echo "Blackbox kept the $type crash with its device context."
