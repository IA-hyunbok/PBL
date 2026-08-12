# PBL — 판교 자율주행 시뮬레이션

Unity 6 + HDRP로 만든 도심 자율주행·택시 배차 시뮬레이션이다. 스플라인을 따라 달리는 차량, 전역 타이머로 도는 신호등, 승객을 찾아가 정차하는 택시 세 축으로 돌아간다.

---

## 실행 환경

| 항목 | 값 |
|---|---|
| Unity | 6000.0.68f1 |
| 렌더 파이프라인 | HDRP 17.0.4 |
| 핵심 패키지 | Splines 2.8.3, Timeline 1.8.10, Visual Scripting 1.9.7 |
| 프로젝트 루트 | `PBL/` |

Unity Hub에서 열 때 `PBL` 폴더를 지정한다. 리포지토리 루트를 열면 프로젝트로 인식하지 않는다.

---

## 처음 열 때 해야 할 설정

클론 직후 상태로 재생 버튼을 눌러도 동작하지 않는다. 세 가지를 손봐야 한다.

1. 씬을 직접 연다. 빌드 설정(`EditorBuildSettings.asset`)이 리포에 없는 `Assets/OutdoorsScene.unity`를 가리키고 있어서 씬 목록이 비어 보인다. 작업 씬은 `Assets/00_Project/02_Kakao/01_Scenes/` 아래 `02_Kakao_01_Dev_V1.unity`와 `02_Kakao_03_Dev_V3.unity` 두 개다. 이름으로는 V3가 나중 버전이지만 둘 다 같은 커밋에 올라와 있어 그 밖의 단서는 없다.
2. `Vehicle` 태그를 추가한다. 코드가 이 태그로 차량을 걸러내는데 `TagManager.asset`에 커스텀 태그가 하나도 없다. Project Settings > Tags and Layers에서 추가하지 않으면 `CompareTag` 호출 지점에서 예외가 난다.
3. 차량용·장애물용 레이어를 만든다. 전방 감지가 `vehicleLayer`와 `obstacleLayer` 두 LayerMask로 걸려 있는데 커스텀 레이어 역시 비어 있다. 레이어를 만든 뒤 프리팹 인스펙터에서 물려줘야 감지가 동작한다.

---

## 조작

| 키 | 동작 | 담당 |
|---|---|---|
| F1 | 자율주행 차량 1대 스폰 | `VehicleSpawner` |
| F2 | 배차 구역 전체 재배차 | `DispatchManager` |

교통량 차량은 키 입력과 무관하게 `TrafficSpawner`가 1.5초 간격으로 계속 뿌린다.

---

## 디렉터리

```
PBL/
├── Assets/
│   ├── 00_Model/02_Kakao/     # 3D 모델·머티리얼·텍스처 (약 800개)
│   ├── 00_Project/02_Kakao/
│   │   ├── 01_Scenes/         # 작업 씬 2개
│   │   ├── 02_Scripts/        # 아래 스크립트 표 참조
│   │   └── 03_Prefabs/        # 차량·택시·승객 프리팹
│   ├── Codyssey/object/       # 킥보드 장애물 프리팹
│   └── Settings/              # HDRP 품질 프리셋 3종
├── Packages/
└── ProjectSettings/
```

---

## 동작 구조

### 주행 — 스플라인 추종

차량은 물리로 굴러가지 않는다. `SplineContainer` 위의 진행도 `_progress`를 현재 속도만큼 밀어 올린 뒤 그 좌표를 `Rigidbody.MovePosition`으로 찍고 접선 방향으로 회전시키는 방식이라, 바퀴 물리도 조향각 계산도 들어가지 않는다.

전방 감지는 두 겹이다.

- `Raycast` — 앞차를 잡는다. 안전거리(`safetyMargin`) 안쪽이면 정지, 그 밖이면 거리에 비례해 감속한다.
- `SphereCast` — 장애물을 잡는다. 잡히면 `avoidOffset`만큼 옆으로 비켜서고 사라지면 `returnDelay` 뒤 원래 차선으로 복귀한다.

`SplineBranchTrigger`가 붙은 콜라이더를 지나면 등록된 후보 경로 중 하나를 무작위로 골라 갈아탄다. 이때 속도는 유지된다.

### 신호 — 전역 타이머

`TrafficManager` 하나가 `Time.time % cycleDuration`으로 0~1 정규화 시각을 계산해 모든 교차로에 내려보낸다. 교차로마다 타이머를 돌리지 않으니 개수가 늘어도 위상이 어긋나지 않는다.

`TrafficLightGroup`이 그 값을 네 구간으로 나눈다.

| 정규화 시각 | 가로축 | 세로축 |
|---|---|---|
| 0.0 ~ 0.3 | Green | Red |
| 0.3 ~ 0.5 | GreenWithLeft | Red |
| 0.5 ~ 0.8 | Red | Green |
| 0.8 ~ 1.0 | Red | GreenWithLeft |

정지선은 `StopLine`이 맡는다. 트리거 범위에 들어온 차량에 연결된 신호등의 현재 상태를 물어보고 통과할 수 없으면 정지를 건다. 차량은 신호등의 `OnSignalChanged` 이벤트를 구독해뒀다가 초록으로 바뀌면 스스로 풀린다 — 폴링이 아니라 이벤트다.

### 배차 — 색상 매칭

`DispatchManager`가 구역(`DispatchZone`) 단위로 승객과 택시를 한 쌍씩 생성한다. 색상은 Fisher-Yates로 섞은 큐에서 하나씩 꺼내므로 같은 배차 안에서 중복되지 않는다.

택시가 승객 15m 안에 들어오면 머리 위에 같은 색 구체가 뜬다. 3m 안이면 즉시 정차하고 1.5초 뒤 승객이 사라진다.

---

## 스크립트

| 파일 | 역할 |
|---|---|
| `Self_Driving_NPCVehicleController` | 자율주행 차량 본체. 추종·회피·신호 대기·브레이크등 |
| `NPCVehicleController` | 위 클래스의 축소판. 회피와 브레이크등이 빠져 있다 |
| `Taxi_AutonomousController` | 택시. 주행 로직에 승객 픽업이 얹힌 형태 |
| `TrafficSpawner` | 오브젝트 풀 + 가중치 기반 차선 선택 |
| `VehicleSpawner` | F1 단발 스폰 |
| `SplineBranchTrigger` | 분기점에서 경로 무작위 전환 |
| `TrafficManager` | 전역 신호 주기 배포 |
| `TrafficLightGroup` | 교차로 하나의 위상 계산 |
| `TrafficLightUnit` | 신호등 하나. 머티리얼 교체 + 이벤트 발행 |
| `StopLine` | 정지선 트리거 |
| `DispatchManager` | 택시-승객 배차 |
| `Passenger` | 승객 및 매칭 표시 구체 |
| `DistanceProximitySensor` | 거리 기반 UnityEvent 트리거 |
| `LinearMover` | 선형 이동 후 애니메이션 트리거 |
| `ObjectDestroyer` | 태그 일치 오브젝트 제거 |
| `RoadSegment` | 도로 메타데이터 보관용 |

---

## 늘리는 법

| 하고 싶은 것 | 방법 |
|---|---|
| 차선 추가 | 씬에 `SplineContainer`를 만들고 `TrafficSpawner`의 `lanes`에 등록한다. `weight`가 높을수록 자주 선택된다 |
| 차종 추가 | `Self_Driving_NPCVehicleController`가 붙은 프리팹을 만들고 `pools`에 이름·프리팹·풀 크기로 넣는다. 풀은 `Awake`에서 한 번에 생성되니 크기를 넉넉히 잡는다 |
| 교차로 추가 | `TrafficLightGroup`에 가로축·세로축 신호등을 배열로 물린 뒤, `TrafficManager` 인스펙터 우클릭 > Refresh All Intersections로 자동 등록한다 |
| 장애물 추가 | 장애물 레이어를 지정하면 `SphereCast`에 걸린다. 킥보드 프리팹(`Assets/Codyssey/object/`)이 참고 사례다 |

---

## 알려진 제약

- `TrafficSpawner`가 실제로 채우는 풀은 `Self_Driving_NPCVehicleController`용 하나뿐이다. 나머지 두 개는 `Awake`에서 주석 처리돼 비어 있어서 해당 `ReturnToPool` 오버로드가 불리면 `KeyNotFoundException`이 난다.
- 택시는 신호를 지키지 않는다. `Taxi_AutonomousController.SetStopStatus`는 구현돼 있지만 `StopLine`이 NPC 차량 두 종만 검사해서 호출되지 않는다.
- `TrafficLightState.Yellow`는 enum에만 있고 어디서도 설정되지 않는다. 황색 신호가 없다.
- 브레이크등 갱신이 매 `FixedUpdate`마다 `MeshRenderer.materials`에 접근한다. 접근할 때마다 머티리얼 배열이 복제되므로 차량이 많아지면 GC 부담이 커진다.
- 소스 파일이 CP949로 저장돼 있어 GitHub 웹에서 한글 주석이 깨져 보인다. 로컬 Visual Studio에서는 정상이다.
- 각 스크립트 하단에 이전 버전이 통째로 주석으로 남아 있다.

---

## 에셋

차량 모델(K5, 스포티지, 포터, 모닝, 쏘나타 택시), 수목(SpeedTree), 도로 구조물은 `Assets/00_Model/02_Kakao/` 아래에 있다. 외부에서 들여온 에셋의 라이선스는 별도로 확인이 필요하다.
