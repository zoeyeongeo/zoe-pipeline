# Unity 프로젝트 폴더 구조 (제안)

> `/zoe-pipeline:init`이 새 Unity 프로젝트에 **제안**한다. 만들기는 사용자 확인 뒤. 이미 에셋이 있는 프로젝트는 옮기지 않고 계획만 낸다 — 에셋 이동은 `.meta`·참조가 걸려서 따로 작업으로 한다.
> 출처: 모험가 RPG 폴더 구조 (1.2.0, 게임 고유 이름은 일반 이름으로 바꿈). 문서 주인 · 도메인 규칙 파일은 2026-12-05 학교 사례 intake (1.3.0).

## 한눈에

```
<프로젝트>/
├─ CLAUDE.md              프로젝트 전체 규칙 · 폴더별 CLAUDE.md 안내
├─ TODO.md                범위 밖 발견 (W-005)
├─ README.md
├─ Docs/
│  ├─ CLAUDE.md           기획 요약 · 확정된 것 · 문서 관리
│  ├─ features/<기능>/    feature.md · work.md(커밋 안 함) · preview/ · eli5/ (W-010)
│  ├─ rules/              도메인 규칙 파일 (UI.md · Unit.md …, 쓰는 프로젝트만)
│  ├─ systems/            시스템 카탈로그 (work.md "영향 범위" 근거)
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

## 문서 주인

문서마다 누가 주인인지 정해 두면, 사람은 자기 몫만 읽고 검토한다. 기능 기록 템플릿(feature · work) 머리에도 같은 줄이 있다. 기능에서 사람이 판단하는 곳은 보는 페이지(`eli5/`)이고, md는 사람이 읽는다고 생각하지 않고 쓴다.

| 주인 | 문서 | 사람이 하는 일 |
|---|---|---|
| **사람 검토** | feature.md `## 결정` 절, 규칙 파일, CLAUDE.md (네 곳), 도메인 규칙 파일 | 읽고 확정한다. AI가 초안을 써도 확정은 사람 |
| **AI 관리** | feature.md 나머지(머리 칸 · 수정 파일 · 지적 · learn), work.md(커밋 안 함), TODO.md, 보고서(회고 · intake), 설명 페이지(`eli5/`) · 미리보기(`preview/`) | 필요할 때 읽는다. 내용 관리는 AI. 판단은 보는 페이지에서 |

## 도메인 규칙 파일

UI · 유닛처럼 한 도메인에만 걸리는 규칙은 `Docs/rules/<도메인>.md`에 두고, 해당 CLAUDE.md에서 "만들기 전에 참조"로 잇는다. 플러그인 규칙(W · B · C · A · G)이 아니라 프로젝트 규칙이다.

- 연결 예: `Assets/Code/CLAUDE.md`에 "UI 화면을 만들거나 고치기 전에 `Docs/rules/UI.md`를 읽는다"
- 파일 머리(`문서 주인:` 다음)에 두 줄: `문서 성격: <규칙 / 안내 / 기록>` · `읽는 시점: <어떤 작업을 할 때 여는가 한 줄>`. 루트 CLAUDE.md의 "작업 → 먼저 읽을 문서" 표(templates/CLAUDE.md)에도 같은 조건으로 한 줄
- 안내 문서(목차 · 색인처럼 찾아가기용)는 규칙을 새로 만들지 않는다. 규칙 파일과 다르면 규칙 파일을 따르고 사용자에게 알린다
- UI Toolkit을 쓰면 `templates/ui-toolkit.md`를 복사해 시작한다 (프로젝트에서 채울 칸이 있다)
- 예시 — 반복 생산 에셋(유닛 · 적 · 아이템): 템플릿 프리팹 하나를 두고 종류마다 그 **Variant**로 만든다. 폴더는 종류별로 고정 (`GameModules/Agent/Enemies/<적 종류>/`), 새 종류는 같은 모양의 폴더를 하나 더
