#!/usr/bin/env bash
# monitor.log 의 CPU·메모리 평균·최대·최소와 표본 수를 출력한다.
set -euo pipefail

LOG_FILE="${1:-${LOG_DIR:-/var/log/agent-app}/monitor.log}"

if [ ! -s "$LOG_FILE" ]; then
  echo "[ERROR] 로그가 없습니다: $LOG_FILE" >&2
  exit 1
fi

awk '
function value(key,   s) { s = $0; sub(".*" key ":", "", s); sub("%.*", "", s); return s + 0 }
function show(name, k) {
  printf "[%s]\nAverage : %.1f%%\nMaximum : %.1f%% at %s\nMinimum : %.1f%% at %s\n", name, sum[k]/n, max[k], maxAt[k], min[k], minAt[k]
}
/CPU:.*MEM:/ {
  at = substr($0, 2, 19); v["c"] = value("CPU"); v["m"] = value("MEM"); n++
  for (k in v) {
    sum[k] += v[k]
    if (n == 1 || v[k] > max[k]) { max[k] = v[k]; maxAt[k] = at }
    if (n == 1 || v[k] < min[k]) { min[k] = v[k]; minAt[k] = at }
  }
}
END {
  if (!n) { print "[ERROR] 집계할 줄이 없습니다."; exit 1 }
  print "====== STATISTICS REPORT ======"
  show("CPU", "c"); show("Memory", "m")
  printf "[Samples]\nData Points: %d samples\n", n
}' "$LOG_FILE"
