#!/usr/bin/env bash
# 앱 프로세스·포트를 점검하고 CPU·메모리·디스크 사용률을 로그에 누적한다.
# 종료 코드: 0 정상, 1 프로세스 또는 포트 이상
set -uo pipefail

APP_NAME="${APP_NAME:-agent_app.py}"
APP_PORT="${APP_PORT:-15034}"
LOG_DIR="${LOG_DIR:-/var/log/agent-app}"
LOG_FILE="$LOG_DIR/monitor.log"
CPU_LIMIT="${CPU_LIMIT:-20}"
MEM_LIMIT="${MEM_LIMIT:-10}"
DISK_LIMIT="${DISK_LIMIT:-80}"
MAX_BYTES="${MAX_BYTES:-10485760}"
KEEP_FILES="${KEEP_FILES:-10}"

# /proc/stat 을 1초 간격으로 두 번 읽어 그 사이의 사용률을 구한다.
cpu_usage() {
  local a b
  a=$(awk '/^cpu /{print $5+$6, $2+$3+$4+$5+$6+$7+$8+$9}' /proc/stat)
  sleep 1
  b=$(awk '/^cpu /{print $5+$6, $2+$3+$4+$5+$6+$7+$8+$9}' /proc/stat)
  echo "$a $b" | awk '{t=$4-$2; if (t<=0) print "0.0"; else printf "%.1f", (1-($3-$1)/t)*100}'
}

mem_usage() {
  awk '/^MemTotal/{t=$2} /^MemAvailable/{a=$2} END{printf "%.1f", (t-a)/t*100}' /proc/meminfo
}

disk_usage() {
  df -P / | awk 'NR==2{gsub("%","",$5); print $5}'
}

# 크기를 넘으면 monitor.log.1 … monitor.log.N 으로 밀고 가장 오래된 것은 덮어쓴다.
rotate_log() {
  [ -f "$LOG_FILE" ] || return 0
  [ "$(stat -c %s "$LOG_FILE")" -ge "$MAX_BYTES" ] || return 0
  local i
  for ((i = KEEP_FILES - 1; i >= 1; i--)); do
    if [ -f "$LOG_FILE.$i" ]; then mv "$LOG_FILE.$i" "$LOG_FILE.$((i + 1))"; fi
  done
  mv "$LOG_FILE" "$LOG_FILE.1"
}

warn_if_over() {
  if awk -v v="$2" -v l="$3" 'BEGIN{exit !(v>l)}'; then
    echo "[WARNING] $1 threshold exceeded ($2% > $3%)"
  fi
}

if [ ! -w "$LOG_DIR" ]; then
  echo "[ERROR] 로그 디렉터리에 쓸 수 없습니다: $LOG_DIR" >&2
  exit 1
fi

echo "====== SYSTEM MONITOR RESULT ======"
echo
echo "[HEALTH CHECK]"
status=0
pid=$(pgrep -f "python[0-9.]* .*${APP_NAME}" | head -n 1)
if [ -n "$pid" ]; then
  echo "Checking process '$APP_NAME'... [OK] (PID: $pid)"
else
  echo "Checking process '$APP_NAME'... [FAIL]"
  status=1
fi
if ss -ltnH "sport = :$APP_PORT" | grep -q .; then
  echo "Checking port $APP_PORT... [OK]"
else
  echo "Checking port $APP_PORT... [FAIL]"
  status=1
fi
if [ "$status" -ne 0 ]; then
  echo "[ERROR] health check failed" >&2
  exit 1
fi

cpu=$(cpu_usage)
mem=$(mem_usage)
disk=$(disk_usage)
echo
echo "[RESOURCE MONITORING]"
echo "CPU Usage : $cpu%"
echo "MEM Usage : $mem%"
echo "DISK Used : $disk%"
echo
warn_if_over CPU "$cpu" "$CPU_LIMIT"
warn_if_over MEM "$mem" "$MEM_LIMIT"
warn_if_over DISK "$disk" "$DISK_LIMIT"

rotate_log
printf '[%s] PID:%s CPU:%s%% MEM:%s%% DISK_USED:%s%%\n' "$(date '+%F %T')" "$pid" "$cpu" "$mem" "$disk" >> "$LOG_FILE"

echo
"$(dirname "$0")/report.sh"
echo
echo "[INFO] Log appended: $LOG_FILE"
