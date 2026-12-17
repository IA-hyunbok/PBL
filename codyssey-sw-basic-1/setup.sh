#!/usr/bin/env bash
# 실행 계정·로그 디렉터리·1분 주기 cron 을 준비한다. root(sudo)로 한 번만 실행한다.
set -euo pipefail

APP_USER="${APP_USER:-agent-admin}"
LOG_DIR="${LOG_DIR:-/var/log/agent-app}"
BASE_DIR="$(cd "$(dirname "$0")" && pwd)"

if [ "$(id -u)" -ne 0 ]; then
  echo "[ERROR] sudo 로 실행하세요." >&2
  exit 1
fi

id "$APP_USER" >/dev/null 2>&1 || useradd -m -s /bin/bash "$APP_USER"
install -d -o "$APP_USER" -g "$APP_USER" -m 750 "$LOG_DIR"

if command -v crontab >/dev/null 2>&1; then
  line="* * * * * $BASE_DIR/monitor.sh >> $LOG_DIR/cron.log 2>&1"
  { crontab -u "$APP_USER" -l 2>/dev/null | grep -vF "$BASE_DIR/monitor.sh" || true; echo "$line"; } | crontab -u "$APP_USER" -
  echo "[INFO] cron registered for $APP_USER"
else
  echo "[WARNING] crontab 이 없어 자동 실행은 등록하지 않았습니다."
fi
echo "[INFO] setup done: user=$APP_USER log=$LOG_DIR"
