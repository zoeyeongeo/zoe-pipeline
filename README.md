# zoe-pipeline

질문 수준·컨디션과 무관하게 일정 수준 이상의 결과가 나오게 하는 개인 게임 개발용 Claude Code 플러그인.

> **현재 1.6.0**
> 1.0 — 규칙 주입·learn/build 모드·기록 템플릿이 실제 프로젝트(Unity)에서 한 바퀴 돈 상태. `/feature` 등 스킬·분석기는 이후 단계.
> 지원 엔진: Unity, Roblox (1.6.0, 최소 — 원본 위치 · 확인 수단 · 서버 권한 규칙만. 나머지 규칙은 실사용에서 더함).
> 지금 있는 것은 규칙 주입, 템플릿, 프로젝트 적용·갱신 명령(`/zoe-pipeline:init`, `/zoe-pipeline:update`), 외부 자료 대조 명령(`/zoe-pipeline:ingest`), 기능 끝 독립 리뷰 에이전트, 세션 진단 스크립트(`tools/session-stats.py`), 기능 지표 도구(`tools/feature-stats.py`), 정규식 규칙 검사 도구(`tools/rule-check.py`), Unity YAML 읽기 도구(`tools/unity-yaml.py`), 설계 게이트 전 `보는 페이지:` · 참고 칸을 확인하는 첫 강제 hook입니다. 개발 흐름 스킬(`/fix`, `/feature` 등)·컴파일 hook·분석기는 아직 없습니다 (`CAPABILITIES.md`의 ⏳ 항목).

## 설치

Claude Code 안에서 아래 두 줄을 차례로 실행합니다.

```
/plugin marketplace add zoeyeongeo/zoe-pipeline
```

```
/plugin install zoe-pipeline@zoe-local
```

Windows에서는 Git for Windows(bash)가 필요합니다. 없으면 hook이 조용히 건너뛰고 세션은 정상으로 시작합니다.

## 프로젝트에 적용

프로젝트 폴더에서 Claude Code를 열고 실행합니다.

```
/zoe-pipeline:init
```

`.claude/pipeline.json`이 만들어집니다. 그다음 `/clear`를 실행하거나 새 세션을 열면 규칙이 주입됩니다. `pipeline.json`이 없는 프로젝트는 영향을 받지 않습니다.

기본값은 learn 모드, 커밋 금지입니다. 처음부터 다른 값으로 만들려면 인자를 붙입니다.

```
/zoe-pipeline:init build on-request
```

init은 이 게임이 닮고 싶은 게임 1~3개(`references.games`)를 한 번 묻고, 프로젝트 CLAUDE.md · 메모리에 참고 프로젝트가 적혀 있으면 `references.code`로 옮겨 오자고 제안합니다. 프로젝트 `.gitignore`에 `Docs/features/*/work.md`(작업 메모, 커밋 안 함)를 넣자고도 제안만 합니다.

## 갱신

플러그인을 업데이트한 뒤 각 프로젝트에서 실행합니다. 바뀐 점(CHANGELOG 요약)을 보여 주고 승인하면 `pipeline` 버전을 올립니다. 인자를 주면 mode·commit도 바꿉니다.

```
/zoe-pipeline:update
```

```
/zoe-pipeline:update build on-request
```

| 키 | 값 | 뜻 |
|---|---|---|
| `pipeline` | `1.6.0` | 이 프로젝트가 맞춘 플러그인 버전. 설치본과 다르면 세션 시작 시 경고 |
| `mode` | `learn` / `build` | 게임플레이 코드를 누가 쓰는가의 기본값 |
| `engine` | `unity` / `roblox` | `rules/<engine>-style.md`, `rules/<engine>-assets.md`를 주입 (있는 파일만). init은 `ProjectSettings/ProjectVersion.txt`면 `unity`, Rojo 프로젝트 파일 `default.project.json`이면 `roblox` |
| `commit` | `never` / `on-request` / `steps` | 커밋 권한. `steps`는 설계 승인 뒤 기능 브랜치를 만들고 구현 단계마다 커밋 (아래 "단계 커밋") |
| `references` | `{ "games": [], "code": [] }` | 기능마다 설계 전에 보는 참고의 프로젝트 기본값. `games` 닮고 싶은 게임, `code` 구현을 볼 곳(내 참고 프로젝트 경로 · 공개 저장소 · 샘플). 비어 있어도 된다 |

## 보는 페이지 (설계 게이트)

사람이 판단하는 곳은 **보는 페이지**입니다. md 기록은 사람이 읽는다고 생각하지 않고 씁니다 (아래 "기능 기록"). 이펙트·UI·카메라·아트처럼 눈으로 고르는 선택은 대안마다 큰 그림 · 게임 안 맥락 · 비교 숫자가 들어간 미리보기 페이지 없이 게이트를 열지 않고(W-014, MUST), 대안이 둘 이상이거나 새 시스템이 생기거나 수정 파일이 3개 이상이거나 설계가 2차 이상으로 바뀌면 코드 이름 없이 읽히는 쉬운 설명 페이지를 만듭니다(W-015). 고르는 건 여전히 질문 한 번이고, 페이지는 기능마다 하나를 갱신합니다. 페이지를 만드는 도구가 없으면 같은 내용을 로컬 HTML 파일로 만듭니다. learn 모드에서는 설계안 없이 문제·제약·영향 범위까지만 보여 줍니다. 링크는 `feature.md`의 `보는 페이지:` 줄에 남깁니다.

작은 변경(수정 파일 4개 이하 · 새 에셋 없음)은 설명 페이지를 생략합니다. 눈으로 고르는 선택이 있으면 크기와 상관없이 미리보기 페이지는 만듭니다(W-014).

**강제 hook (1.3.0, 1.4.0)** — 질문 상자(`AskUserQuestion`)를 띄우기 직전에 `hooks/design-gate`가 진행 중인 기능(`Docs/features/*/feature.md` 또는 옛 `design.md` 중 `- [ ] 승인` 줄이 있는 것)의 `보는 페이지:` 칸을 봅니다. 링크 · 로컬 HTML 경로 · `해당 없음: <이유>` 중 하나가 아니면(비었거나 템플릿 문구 그대로) 질문을 막고 칸을 채우라고 돌려줍니다. feature.md면 `참고 감각:` · `참고 구현:` 칸도 봅니다 (글이 있거나 `해당 없음: <이유>`면 통과). 빈 칸이 여럿이면 모두 한 줄에 알려 줍니다. 진행 중인 기능이 없거나 둘 이상이면, 또는 승인된 상태면 막지 않으므로 커밋 승인 같은 다른 질문은 그대로 뜹니다. 주입 글자는 늘지 않습니다.

### 설명 스킬 (외부, 따로 설치)

쉬운 설명 페이지는 커뮤니티 플러그인 **`eli5`**(Anthropic 커뮤니티 마켓플레이스 `anthropics/claude-plugins-community`, 큰 그림 · 적은 글의 HTML 페이지)로 만듭니다. zoe-pipeline에는 들어 있지 않으니 따로 설치합니다. 터미널(PowerShell)에서 차례로 실행하고 Claude Code를 다시 시작합니다.

```powershell
claude plugin marketplace add anthropics/claude-plugins-community
```

```powershell
claude plugin install eli5@claude-community
```

Claude Code 안(터미널 CLI의 입력창)에서는 아래 두 줄로도 됩니다.

```
/plugin marketplace add anthropics/claude-plugins-community
```

```
/plugin install eli5@claude-community
```

데스크톱 앱 입력창에서는 `/plugin`을 치면 명령이 실행되지 않고 플러그인 관리 창이 열립니다. 그 창에서 마켓플레이스 `anthropics/claude-plugins-community`를 추가하고 `eli5`를 고르거나, 위 PowerShell 두 줄을 씁니다.

부르는 이름은 `/eli5:eli5 <주제>`입니다. 스킬 본문이 짧은 MIT 파일 하나라서, 마켓플레이스 대신 `eli5/skills/eli5/` 폴더를 프로젝트 `.claude/skills/eli5/`에 복사해도 되고 그때는 `/eli5 <주제>`로 부릅니다.

스킬은 주제 하나만 받으므로, 무엇을 읽고 어떤 순서로 쓰고 어디에 저장할지는 `templates/explain-topic.md`의 주제 글(게이트용 · 기능 끝용)에 담아 넘깁니다. 페이지는 `Docs/features/<기능>/eli5/index.html`에 저장하고, 아티팩트 도구가 있으면 같은 HTML을 아티팩트로도 올립니다. 스킬이 없으면 같은 주제 · 순서 · 보기 기준으로 로컬 HTML을 직접 만듭니다. 게이트가 아니어도 언제든 같은 주제로 페이지를 만들거나 갱신할 수 있습니다.

## 기능 기록 (1.4.0)

`Docs/features/<기능>/`에 파일 둘 (옛 기능의 spec · design · review는 그대로 둡니다):

| 파일 | 커밋 | 무엇 | 누가 읽나 |
|---|---|---|---|
| `feature.md` (`templates/feature.md`) | 함 | 머리 칸(상태 · 승인 · 보는 페이지 · 참고 감각 · 참고 구현 · 브랜치 · 플러그인 · 모드 · 모델 · 토큰 · 리뷰), `## 결정`(10줄 이내), `## 수정 파일`, `## 지적`(설명 없는 표), `## learn` | 훅 · 도구 · 리뷰어 · 다음 세션 AI. 결정 절만 사람 검토 |
| `work.md` (`templates/work.md`) | 안 함 | 작업 중에만 쓰는 것: 목표 · 동작(R1…) · 게임 감각 · 예외 · 참고 · 설계안 비교 · 가정 · 질문 · 구현 단계 · 완료 조건 | 작업 중인 AI |

기능 완료 조건은 파일이 있는가가 아니라 **리뷰를 했는가**입니다: reviewer를 돌렸고 🔴 0이며 feature.md 머리 칸이 채워졌을 때만 완료 (W-013).

**상태 (1.5.0)** — `상태:` 칸은 `설계 전` → `승인` → `구현 중` → `검증 대기`(시연 등 사용자 확인만 남음) → `완료`, 옆길로 `검증 실패` · `환경 대기`(에디터 꺼짐 등) · `사용자 결정 대기`. `완료`가 아니면 "끝났다"고 말하지 않습니다. work.md 완료 조건 표의 `결과` 칸은 `통과` / `실패` / `미실행: <이유>` 셋 중 하나이고 `근거` 칸이 붙습니다. 엔진 밖 빌드 통과를 엔진 컴파일 통과로 치는 것처럼 **통과로 치지 않는 것** 목록이 표 아래에 있습니다.

### 참고 — 감각과 구현

설계안을 만들기 전에 work.md `## 참고`를 채웁니다. **감각**은 다른 게임에서 어떻게 보이고 느껴지나, **구현**은 이걸 보통 어떻게 만드나(내 참고 프로젝트 → 엔진 공식 문서 · 샘플 → 공개 코드 순서). 참고 대상은 고정 목록이 아닙니다: 이번에 사용자가 말한 것 → 프로젝트 `references` → 이 기능에 맞춰 AI가 고른 것. 출처(기억 · 검색 · 사용자 자료 · 프로젝트 경로)를 붙이고, 모르면 "모름"이라고 씁니다. 공개 코드는 방식만 가져오고, 웹 검색은 기능 하나에 6번 안쪽이 기본입니다. 요약 한 줄이 feature.md 두 칸에 들어가고, 비어 있으면 설계 게이트가 훅에서 막힙니다.

### 단계 커밋 (`commit: steps`)

AI 코드가 마음에 안 들어 직접 고칠 때, AI가 바꾼 것과 내가 고친 것이 섞이지 않게 합니다. 설계 승인 뒤 `feature/<기능>` 브랜치를 만들고 구현 단계마다 그 단계 파일만 `<type>(<기능>): [step N] <요약>`으로 커밋합니다. 작업 트리에는 내가 고친 것만 남고, AI는 내가 고친 줄을 덮지 않습니다. 합치기 · push는 사용자가 합니다. 흐름은 `rules/commit.md` `commit: steps` 절, IDE에서 보는 법은 `guides/review-in-ide.md` (Rider).

### 지표 읽기

```
python tools/feature-stats.py [프로젝트 루트] [--limit N]
```

feature.md 머리와 `## 지적` 표만 읽어 상태 분포 한 줄, 기능별 표(상태 · 날짜 · 플러그인 · 모드 · 모델 · 토큰 · 🔴🟡🟢 · 사람 수정 커밋 수 — 단계 `[step N]` · 기록 `[record]` 커밋은 빼고 셈)와 규칙 ID별 표(횟수 · 마지막 기능)를 냅니다. 옛 형식 폴더는 "옛 형식 N개"로만 셉니다. 읽기 전용이고 세션에 주입되지 않습니다.

## 규칙 검사 (정규식, 1.5.0)

정규식 한 줄로 판정되는 규칙은 reviewer(LLM)보다 먼저 싼 도구가 봅니다. reviewer는 이 출력에 나온 규칙 ID를 다시 대조하지 않습니다.

```
python tools/rule-check.py [프로젝트 루트] [--rules <파일>] [--files <경로…>] [--limit N]
```

규칙은 프로젝트 `.claude/rule-checks.json`(JSON 목록, 템플릿 `templates/rule-checks.json`은 빈 목록)에 적습니다. 항목 하나:

```json
{ "id": "C-015", "pattern": "\\bDebug\\.Log\\s*\\(", "paths": ["Assets/Code/**/*.cs"], "exclude": ["Assets/Code/**/Debugs/**"], "skip_comments": true, "message": "디버깅 로그를 남기지 않는다" }
```

`id`는 기존 규칙 ID만 (없는 ID면 도구 오류, 종료 코드 2). 심각도는 규칙 파일의 값을 읽어 MUST = 오류(종료 코드 1), 나머지 = 경고(0). 출력은 `ID  파일:줄  메시지` 한 줄씩, 넘치면 앞 20줄 + 전체 개수, 끝에 항상 "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님". 규칙 파일이 없거나 빈 목록이면 오류 없이 끝납니다. 읽기 전용이고 세션에 주입되지 않습니다. 기본 규칙 묶음은 넣지 않았습니다 — 리뷰 지적이 쌓여 "패턴으로 잡히는 규칙"이 보이면 그때 프로젝트에 넣습니다.

## 세션 진단 (느림 · 토큰)

```
python tools/session-stats.py ~/.claude/projects/<프로젝트 폴더 이름>/          # 세션 목록
python tools/session-stats.py ~/.claude/projects/<프로젝트 폴더 이름>/<세션>.jsonl # 집계
```

세션 기록을 모델 없이 집계합니다: 작업 시간(사람 대기 제외), 오래 걸린 도구 호출 · 모델 응답, 컨텍스트가 크게 뛴 호출, 서브에이전트(리뷰어) 토큰·시간, 이미지 수. feature.md의 `토큰:` 칸에는 이 출력의 합계 줄을 붙입니다.

## 기능마다 새 세션

기능 하나가 끝나면(시연 통과 · 커밋 안내 뒤) 회고 보고서와 **다음 기능은 새 세션에서** 시작합니다. 대화가 길어질수록 호출마다 다시 읽는 컨텍스트가 커져 느려지고 토큰이 늘어납니다 (1.2.0 세션 진단). 기능 기록이 파일(`Docs/features/<기능>/`)에 있어서 새 세션도 이어서 할 수 있습니다.

## Unity YAML 읽기 (읽기 전용)

클립 · 프리팹 · 씬 YAML은 수 MB라 통째로 읽으면 컨텍스트만 차지합니다. 필요한 부분만 짧은 표로 봅니다. 편집 기능은 없습니다 (에셋 수정은 에디터 · Unity CLI).

```
python tools/unity-yaml.py clip <클립.anim | 모델.fbx.meta>          # 애니메이션 이벤트: 함수 · Int/Float/String · 시각(초) · 프레임
python tools/unity-yaml.py tree <프리팹 | 씬> [--component 이름]      # 계층 · 컴포넌트, Variant면 덮어쓴 값만, 지정 컴포넌트의 직렬화 필드
python tools/unity-yaml.py refs <GUID | 에셋 경로>                    # GUID → 경로, 이 에셋을 참조하는 파일
```

`--limit N`(표 줄 수, 기본 30)을 넘으면 "N개 더"로 자릅니다. 프로젝트 루트는 파일 위치에서 찾고, 다르면 `--project`로 줍니다.

## 외부 자료 넣기

글·영상 자막·다른 저장소·메모를 넣으면 파이프라인의 기능 목록(`CAPABILITIES.md`)·규칙과 대조해, 이미 있는 것 · 새로 넣을 만한 것 · 버릴 것으로 나눈 보고서를 만듭니다. 어느 프로젝트에서나 실행할 수 있습니다 (`pipeline.json` 불필요).

```
/zoe-pipeline:ingest https://example.com/article
```

보고서는 **실행한 사람의 홈 폴더에만** 저장됩니다 (`~/.claude/zoe-pipeline/intake/`). 작업 중인 프로젝트나 이 플러그인 저장소에는 쓰지 않고, 저장 폴더가 git 저장소 안이면 저장하지 않고 대화에만 보여 줍니다. 규칙·템플릿은 바꾸지 않습니다 — 반영은 직접 합니다.

## 구조

| 경로 | 내용 |
|---|---|
| `.claude-plugin/` | 플러그인 매니페스트, 마켓플레이스 정의 |
| `hooks/` | 세션 시작 시 규칙 주입(`session-start`), 설계 게이트 전 `보는 페이지:` 칸 확인(`design-gate`). `run-hook.cmd`는 Windows·Unix 겸용 실행기 |
| `rules/` | 1층 규칙. 작업(W) · 버그 패턴(B) · 코드(C) · 에셋(A) · 커밋(G). 엔진 파일은 `unity-style` · `unity-assets` · `roblox-style` |
| `agents/` | 독립 리뷰 에이전트 `reviewer` (작성 대화 없이 diff · feature.md · 규칙만 봄, work.md는 읽지 않음) |
| `skills/` | 명령. `init`(처음 적용), `update`(버전 올리기·값 변경), `ingest`(외부 자료 대조 보고서, 홈 폴더에만 저장) |
| `templates/` | 기능 기록(feature · work), learn 모드 과제지(assignment), 기본값 표, `pipeline.json`, 새 프로젝트용 CLAUDE.md 뼈대(작업 → 먼저 읽을 문서 표), 규칙 검사 설정(rule-checks, 빈 목록), Unity 폴더 구조 제안 · 문서 주인 · 도메인 규칙 파일 자리(unity-layout), 로블록스 Rojo 폴더 구조 · git 무시 대상(roblox-layout), UI Toolkit 규칙(ui-toolkit), 설명 스킬에 넘기는 주제(explain-topic), 규정 체크리스트 |
| `guides/` | 디버깅 절차(순서가 꼬이는 버그는 순서도부터, 실패했을 때 — 원인 분류 · 다시 시도 상한 · 통과시키려고 하지 않는 것), 형식 검증 정책(FORMAL_VERIFY), Unity CLI 콘솔 확인 · 에디터가 응답하지 않을 때(unity-cli), 로블록스 Rojo · Studio 연결 확인 · 정적 확인 · 응답이 없을 때(roblox-studio), Rider에서 단계 커밋 보고 고치기(review-in-ide) |
| `tools/` | 세션 진단 `session-stats.py`, 기능 지표 `feature-stats.py`, 정규식 규칙 검사 `rule-check.py`, Unity YAML 읽기 `unity-yaml.py` |
| `metrics/` | 기준선 CSV 형식 |
| `tests/` | hook · 도구 테스트 (`fixtures/`에 예제 세션 · Unity YAML · 기능 기록 · 규칙 검사 프로젝트 · Rojo 프로젝트 파일) |
| `CAPABILITIES.md` | 파이프라인이 가진 기능 목록 (P-ID). `/ingest`의 대조 기준 |
| `CHANGELOG.md` | 버전별 변경 내역 |

## 규칙 형식

모든 규칙은 ID와 아래 다섯 칸을 가집니다.

- **심각도** — `MUST` · `SHOULD` · `NIT`. 리뷰어가 아니라 규칙이 정합니다
- **규칙** — 지켜야 할 것
- **이유** — 어기면 무엇이 깨지는가
- **강제** — 문서 / 템플릿 / hook / 분석기 중 지금 동작하는 것만. 앞으로 붙일 강제는 `CAPABILITIES.md`의 "예정 강제" 표
- **예외** — 적용하지 않는 경우

세션에 주입되는 것은 MUST 규칙의 규칙·예외 줄과 나머지 규칙의 제목 한 줄 색인, 그리고 규칙 파일 경로입니다. 이유·강제 칸과 SHOULD·NIT 본문은 그 규칙이 걸리는 작업 전에 파일을 읽어 확인합니다 (hook 출력 10,000자 제한). `출처:` 줄(근거 기록)은 파일에만 있고 주입되지 않습니다.

예시 — `rules/unity-style.md`

```markdown
### C-003 유니티 클래스는 파일당 하나
- 심각도: MUST
- 규칙: MonoBehaviour/ScriptableObject 파일에는 해당 클래스만 둔다(중첩 타입은 C-024)
- 이유: 유니티는 파일명으로 스크립트를 연결한다
- 강제: 문서
- 예외: 없음
```

🔴 MUST 위반만 리뷰 게이트를 막습니다. 기능 끝에 리뷰 에이전트(`agents/reviewer.md`)가 diff · feature.md · 규칙만 보고 검토하고, 🔴 MUST 지적이 남으면 기능을 완료로 처리하지 않습니다 (W-013).

## 테스트

```
bash tests/test-session-start.sh
```

## 개발

이 저장소를 고칠 때의 절차는 `CLAUDE.md` (게임 프로젝트에는 읽히지 않음).
