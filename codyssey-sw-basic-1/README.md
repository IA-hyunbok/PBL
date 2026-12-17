# SW기초 미션 1 — 리눅스 서버 관제 자동화

코디세이 QA 화면에서 저장소 조회와 사전평가를 시험하려고 올린 코드입니다. 이 저장소의 Unity 프로젝트와는 관계가 없습니다.

## 파일

| 파일 | 하는 일 |
|---|---|
| `setup.sh` | 실행 계정 `agent-admin`, 로그 디렉터리, 1분 주기 cron 준비(sudo 필요) |
| `monitor.sh` | 프로세스·포트 점검, CPU·메모리·디스크 사용률 기록, 임계값 경고, 로그 회전 |
| `report.sh` | `monitor.log` 의 평균·최대·최소·표본 수 출력 |

## 실행

```bash
sudo ./setup.sh
sudo -u agent-admin ./monitor.sh
sudo -u agent-admin ./report.sh
```

`APP_NAME`, `APP_PORT`, `LOG_DIR`, `CPU_LIMIT`, `MEM_LIMIT`, `DISK_LIMIT`, `MAX_BYTES`, `KEEP_FILES` 환경 변수로 기본값을 바꿀 수 있습니다.

- 프로세스나 포트가 이상하면 종료 코드 1로 끝나고 로그를 남기지 않습니다.
- 로그가 10MB 를 넘으면 `monitor.log.1` 부터 최대 10개까지 보관합니다.

## 확인한 결과

Ubuntu 22.04 컨테이너에서 실행했습니다. 미션이 제공하는 앱 대신 15034 포트를 여는 같은 이름의 간단한 Python 프로세스를 썼습니다. cron 은 등록까지만 확인했습니다.

```text
[HEALTH CHECK]
Checking process 'agent_app.py'... [OK] (PID: 567)
Checking port 15034... [OK]

[RESOURCE MONITORING]
CPU Usage : 24.3%
MEM Usage : 18.0%
DISK Used : 18%

[WARNING] CPU threshold exceeded (24.3% > 20%)
[WARNING] MEM threshold exceeded (18.0% > 10%)
```

```text
[2026-12-17 02:18:11] PID:567 CPU:24.5% MEM:18.0% DISK_USED:18%
[2026-12-17 02:18:12] PID:567 CPU:23.8% MEM:18.0% DISK_USED:18%
[2026-12-17 02:18:13] PID:567 CPU:24.3% MEM:18.0% DISK_USED:18%
```
