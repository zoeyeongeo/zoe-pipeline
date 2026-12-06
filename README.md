# zoe-pipeline

질문 수준·컨디션과 무관하게 일정 수준 이상의 결과가 나오게 하는 개인 게임 개발용 Claude Code 플러그인.

> **현재 1.2.1**
> 1.0 — 규칙 주입·learn/build 모드·기록 템플릿이 실제 프로젝트(Unity)에서 한 바퀴 돈 상태. `/feature` 등 스킬·분석기는 이후 단계.
> 지금 있는 것은 규칙 주입, 템플릿, 프로젝트 적용·갱신 명령(`/zoe-pipeline:init`, `/zoe-pipeline:update`), 외부 자료 대조 명령(`/zoe-pipeline:ingest`), 기능 끝 독립 리뷰 에이전트, 세션 진단 스크립트(`tools/session-stats.py`)입니다. 개발 흐름 스킬(`/fix`, `/feature` 등)·검증 hook·분석기는 아직 없습니다 (`CAPABILITIES.md`의 ⏳ 항목).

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
| `pipeline` | `1.2.1` | 이 프로젝트가 맞춘 플러그인 버전. 설치본과 다르면 세션 시작 시 경고 |
| `mode` | `learn` / `build` | 게임플레이 코드를 누가 쓰는가의 기본값 |
| `engine` | `unity` | `rules/<engine>-style.md`, `rules/<engine>-assets.md`를 주입 |
| `commit` | `never` / `on-request` | 커밋 권한 |

## 보는 페이지 (설계 게이트)

기능 기록(spec · design · review md)이 원본이고, 판단할 때는 md를 열지 않아도 되게 **보는 페이지** 하나를 함께 둡니다. 이펙트·UI·카메라·아트처럼 눈으로 고르는 선택은 대안마다 큰 그림 · 게임 안 맥락 · 비교 숫자가 들어간 미리보기 페이지 없이 게이트를 열지 않고(W-014, MUST), 대안이 둘 이상이거나 새 시스템이 생기거나 수정 파일이 3개 이상이거나 설계가 2차 이상으로 바뀌면 코드 이름 없이 읽히는 쉬운 설명 페이지를 만듭니다(W-015). 고르는 건 여전히 질문 한 번이고, 페이지는 기능마다 하나를 갱신합니다. 페이지를 만드는 도구가 없으면 같은 내용을 로컬 HTML 파일로 만듭니다. learn 모드에서는 설계안 없이 문제·제약·영향 범위까지만 보여 줍니다. 링크는 `design.md`의 `보는 페이지:` 줄에 남깁니다.

작은 변경(수정 파일 4개 이하 · 새 에셋 없음)은 설명 페이지를 생략합니다. 눈으로 고르는 선택이 있으면 크기와 상관없이 미리보기 페이지는 만듭니다(W-014).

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

## 세션 진단 (느림 · 토큰)

```
python tools/session-stats.py ~/.claude/projects/<프로젝트 폴더 이름>/          # 세션 목록
python tools/session-stats.py ~/.claude/projects/<프로젝트 폴더 이름>/<세션>.jsonl # 집계
```

세션 기록을 모델 없이 집계합니다: 작업 시간(사람 대기 제외), 오래 걸린 도구 호출 · 모델 응답, 컨텍스트가 크게 뛴 호출, 서브에이전트(리뷰어) 토큰·시간, 이미지 수. review.md의 토큰 칸에는 이 출력을 붙입니다.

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
| `hooks/` | 세션 시작 시 규칙 주입. `run-hook.cmd`는 Windows·Unix 겸용 실행기 |
| `rules/` | 1층 규칙. 작업(W) · 버그 패턴(B) · 코드(C) · 에셋(A) · 커밋(G) |
| `agents/` | 독립 리뷰 에이전트 `reviewer` (작성 대화 없이 diff · spec · design · 규칙만 봄) |
| `skills/` | 명령. `init`(처음 적용), `update`(버전 올리기·값 변경), `ingest`(외부 자료 대조 보고서, 홈 폴더에만 저장) |
| `templates/` | 기능 기록(spec · design · review), learn 모드 과제지(assignment), 기본값 표, `pipeline.json`, 새 프로젝트용 CLAUDE.md 뼈대, Unity 폴더 구조 제안(unity-layout), 설명 스킬에 넘기는 주제(explain-topic), 규정 체크리스트 |
| `guides/` | 디버깅 절차, 형식 검증 정책(FORMAL_VERIFY), Unity CLI 콘솔 확인(unity-cli) |
| `tools/` | 세션 진단 스크립트 `session-stats.py` |
| `metrics/` | 기준선 CSV 형식 |
| `tests/` | hook 테스트 |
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

🔴 MUST 위반만 리뷰 게이트를 막습니다. 기능 끝에 리뷰 에이전트(`agents/reviewer.md`)가 diff · spec · design · 규칙만 보고 검토하고, 🔴 MUST 지적이 남으면 기능을 완료로 처리하지 않습니다 (W-013).

## 테스트

```
bash tests/test-session-start.sh
```
