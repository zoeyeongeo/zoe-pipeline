# Unity 프로젝트 폴더 구조 (제안)

> `/zoe-pipeline:init`이 새 Unity 프로젝트에 **제안**한다. 만들기는 사용자 확인 뒤. 이미 에셋이 있는 프로젝트는 옮기지 않고 계획만 낸다 — 에셋 이동은 `.meta`·참조가 걸려서 따로 작업으로 한다.
> 출처: 모험가 RPG 폴더 구조 (1.2.0, 게임 고유 이름은 일반 이름으로 바꿈).

## 한눈에

```
<프로젝트>/
├─ CLAUDE.md              프로젝트 전체 규칙 · 폴더별 CLAUDE.md 안내
├─ TODO.md                범위 밖 발견 (W-005)
├─ README.md
├─ Docs/
│  ├─ CLAUDE.md           기획 요약 · 확정된 것 · 문서 관리
│  ├─ features/<기능>/    spec.md · design.md · review.md · preview/ (W-010)
│  ├─ systems/            시스템 카탈로그 (design.md "영향 범위" 근거)
│  └─ Guides/             사람이 읽는 안내 (선택)
└─ Assets/
   ├─ Code/               직접 짠 코드 (도메인별 폴더)
   │  ├─ CLAUDE.md        코드 규칙: 역할 분담 · 컴파일 확인 · 설계 관례 · 컨벤션 예외 · 구조 요약
   │  ├─ Agents/          Characters/ · Enemies/ · FSM/ · Stats/
   │  ├─ Combats/         ...도메인마다 폴더 하나
   │  ├─ CoreSystem/      이벤트 버스 등 공용 기반
   │  ├─ UIs/
   │  ├─ <도메인>/Editor/  그 도메인의 에디터 확장 (있으면)
   │  └─ Tests/EditMode/  테스트 (쓰는 프로젝트만)
   ├─ GameModules/        직접 만든 에셋 (Code와 같은 도메인 이름)
   │  ├─ CLAUDE.md        에셋 규칙: 원칙 · 방법 · 금지 · 에셋 위치 · Unity CLI
   │  ├─ Agent/           Characters/<캐릭터 종류>/ · Enemies/<적 종류>/
   │  ├─ Effects/         이펙트 종류별 (타격 · 발소리 · 화면 흔들림 ...)
   │  ├─ Items/           Data/ · Prefabs/ · Materials/ · Meshes/ · Sprites/
   │  ├─ UI/
   │  └─ World/
   ├─ _Graphics/          외부에서 가져온 그래픽 (애니메이션 · 캐릭터 · 환경 팩)
   ├─ _Audio/             외부에서 가져온 소리 팩
   ├─ Scenes/             GameScenes/ · Areas/<지역>/ · TestScenes/
   ├─ Settings/           URP · Input · Build Profiles
   └─ Resources/          코드에서 이름으로 읽는 것만 (경로가 곧 키라 옮기지 않는다)
```

## 나누는 기준

| 폴더 | 들어가는 것 | 들어가지 않는 것 |
|---|---|---|
| `Assets/Code/` | 직접 짠 `.cs`, 어셈블리 정의(쓰면) | 에셋 |
| `Assets/GameModules/` | 직접 만든 SO · 프리팹 · 머티리얼 · 데이터 | 코드, 외부 팩 원본 |
| `Assets/_Graphics/`, `_Audio/` | 외부 팩 원본 (밑줄로 맨 위 정렬) | 직접 고친 것 → GameModules로 복사 |
| `Docs/features/<기능>/` | 기능 하나의 기록 | 여러 기능이 쌓이는 단일 로그 |

- 도메인 이름은 `Code/`와 `GameModules/`에서 같게 둔다 (코드와 그 코드가 쓰는 에셋을 같이 찾게, G-002)
- CLAUDE.md는 **루트 · `Docs/` · `Assets/Code/` · `Assets/GameModules/`** 네 곳. 루트 CLAUDE.md는 짧게 두고 폴더별 파일을 안내한다
- 외부 패키지가 자기 폴더를 요구하면 그 위치를 따른다 (옮기지 않음)
- 어셈블리 정의를 쓰면 `Code/`(런타임) · `Code/**/Editor`(에디터) · `Code/Tests/EditMode`(테스트)로 나눈다
