---
name: init
description: 현재 프로젝트에 zoe-pipeline을 처음 적용한다 (.claude/pipeline.json 생성). 사용자가 /zoe-pipeline:init 을 실행했을 때만 사용.
disable-model-invocation: true
argument-hint: "[learn|build] [never|on-request|steps]"
---

# zoe-pipeline 적용

현재 프로젝트 루트(작업 디렉터리)에 `.claude/pipeline.json`을 만들어 파이프라인을 켠다. 이미 적용된 프로젝트의 버전 올리기·값 변경은 `/zoe-pipeline:update`가 한다. 코드나 다른 설정은 건드리지 않는다 (폴더 구조 · `.gitignore`는 제안만, 만들기 · 고치기는 사용자 확인 뒤).

인자: `$ARGUMENTS`

## 순서

1. **설치된 버전 확인** — 이 스킬의 기본 디렉터리에서 `../../.claude-plugin/plugin.json`을 읽어 `version` 값을 얻는다.

2. **값 정하기** — 인자에 있으면 그 값, 없으면 기본값. 질문하지 않는다 (`references.games`만 4-1에서 묻는다).
   | 키 | 허용 값 | 기본값 |
   |---|---|---|
   | `mode` | `learn`, `build` | `learn` |
   | `commit` | `never`, `on-request`, `steps` | `never` |
   | `engine` | `unity`, `roblox` | 프로젝트에 `ProjectSettings/ProjectVersion.txt`가 있으면 `unity`. 없고 프로젝트 루트에 Rojo 프로젝트 파일 `default.project.json`이 있으면 `roblox` (보고에 감지 근거 한 줄). 둘 다 없으면 `unity`로 두고 "엔진 감지 못 함"을 알린다 |
   인자에 허용되지 않은 값이 있으면 만들지 말고 허용 값을 알려 준다.

3. **이미 있으면** — `.claude/pipeline.json`이 있으면 아무것도 바꾸지 않는다. 현재 내용을 보여 주고 "이미 적용되어 있습니다. 버전 올리기나 mode·commit 변경은 `/zoe-pipeline:update`를 쓰세요"로 끝낸다.

4. **없으면 만든다** — `.claude/` 폴더가 없으면 만들고, 아래 형식 그대로 쓴다 (키 순서 유지, 2칸 들여쓰기).
   ```json
   {
     "pipeline": "<설치 버전>",
     "mode": "<mode>",
     "engine": "<engine>",
     "commit": "<commit>",
     "references": {
       "games": [<닮고 싶은 게임>],
       "code": [<구현을 볼 곳>]
     }
   }
   ```
   - `commit: steps` = 설계 승인 뒤 기능 브랜치를 만들고 구현 단계마다 그 단계 파일만 커밋한다 (push · 합치기는 사용자). 흐름은 `rules/commit.md` `commit: steps` 절

4-1. **참고 목록 (`references`)** — 기능마다 설계 전에 보는 참고의 프로젝트 기본값이다 (기능 기록 `## 참고`. 사용자가 그때 말한 것이 늘 먼저). 플러그인에는 기본 게임 · 저장소가 없다.
   - `games` (이 게임이 닮고 싶은 게임): 비었으면 "이 게임이 닮고 싶은 게임 1~3개가 있나요? (없으면 비워 둡니다)"를 **한 번 묻고** 답을 문자열 배열로 적는다
   - `code` (구현을 볼 곳 — 내 참고 프로젝트 경로, 자주 보는 공개 저장소 · 샘플 이름): 프로젝트 CLAUDE.md · 메모리에 참고 프로젝트가 적혀 있으면 "`references.code`로 옮겨 올까요?"를 **제안만** 한다. 확인받으면 경로를 적는다
   - 답이 없으면 둘 다 빈 배열 `[]`로 두고 진행한다

5. **폴더 구조 제안 (Unity만)** — `engine`이 `unity`이면 이 스킬의 기본 디렉터리에서 `../../templates/unity-layout.md`를 읽고, 지금 프로젝트의 `Assets/`·`Docs/` 폴더 이름만(파일 내용은 읽지 않음) 비교해 **제안만** 한다. 폴더를 만들거나 옮기지 않는다.
   - `Assets/` 아래에 직접 만든 에셋·코드가 아직 없으면: 만들 폴더 목록을 보여 주고 "만들까요?"로 묻는다. 사용자가 확인하면 빈 폴더와 CLAUDE.md 네 곳(루트 · `Docs/` · `Assets/Code/` · `Assets/GameModules/`)의 머리 줄만 만든다
   - 이미 있으면: 어떤 폴더를 어디로 옮길지와 깨질 수 있는 참조(코드 안 `"Assets/…"` 경로 문자열, `Resources` 경로, 네임스페이스, 문서 속 경로)만 표로 보고한다. 이동은 따로 작업으로 한다 (`.meta`가 같이 가야 참조가 유지된다, G-002)
   - UI Toolkit을 쓰면(`Assets/` 아래에 `.uxml` · `.uss` 파일이 있으면, 파일 이름만 확인): `../../templates/ui-toolkit.md`를 `Docs/rules/UI.md`로 복사하고 CLAUDE.md에서 "만들기 전에 참조"로 잇는 것을 **제안만** 한다 (강제 아님, 쓸지는 사용자). 아직 UI가 없으면 "UI Toolkit을 쓰게 되면 이 템플릿이 있다"고 한 줄만

5-0. **폴더 구조 제안 (로블록스만)** — `engine`이 `roblox`이면 이 스킬의 기본 디렉터리에서 `../../templates/roblox-layout.md`를 읽고, 지금 프로젝트의 `src/`·`Docs/` 폴더 이름과 `default.project.json`의 `$path` 매핑만 비교해 **제안만** 한다. 폴더를 만들거나 옮기지 않는다.
   - `src/` 아래에 직접 짠 코드가 아직 없으면: 만들 폴더 목록을 보여 주고 "만들까요?"로 묻는다. 사용자가 확인하면 빈 폴더와 CLAUDE.md 세 곳(루트 · `Docs/` · `src/`)의 머리 줄만 만든다
   - 이미 있으면: 템플릿과 다른 폴더 · 매핑만 표로 보고한다. 이동은 따로 작업으로 한다 (프로젝트 파일의 `$path`가 같이 바뀌어야 한다)
   - `.gitignore` 제안(5-1)에 템플릿 `## git 무시 대상`의 줄 중 없는 것을 함께 넣는다

5-1. **`.gitignore` 제안** — 기능 작업 메모(`Docs/features/<기능>/work.md`)는 커밋하지 않는 파일이다. 프로젝트 `.gitignore`에 `Docs/features/*/work.md` 줄이 없으면 그 한 줄을 넣자고 **제안만** 한다 (파일은 고치지 않는다)

5-2. **규칙 검사 · 줄 끝 제안** — 둘 다 **제안만** 한다 (파일은 만들거나 고치지 않는다)
   - `.claude/rule-checks.json`이 없으면: 이 스킬의 기본 디렉터리에서 `../../templates/rule-checks.json`(빈 목록)을 그 자리로 복사하자고 제안한다. 정규식으로 잡히는 규칙을 reviewer보다 먼저 보는 `tools/rule-check.py`의 설정이고, 비어 있으면 아무것도 검사하지 않는다 (형식은 README · `--help`)
   - 프로젝트 루트에 `.gitattributes`가 없으면: 줄 끝을 고정하는 한 줄(예: 코드 파일의 줄 끝 지정)을 넣자고 제안한다. 문법 · 동작은 git 공식 문서(gitattributes의 `text` · `eol`)로 확인한 뒤 쓰고, 지금 파일들의 줄 끝과 맞는 값으로 고른다 (편집 도구가 줄 끝을 바꿔 diff가 파일 전체로 잡히는 것을 막는다)

6. **보고** — 짧게:
   - 만든(또는 바꾼) 파일 경로와 값
   - "규칙은 세션 시작 시 주입됩니다. `/clear`를 실행하거나 새 세션을 여세요."
   - 나중에 모드·커밋 권한을 바꾸거나 플러그인 버전을 올리려면 `/zoe-pipeline:update`를 쓴다는 한 줄
   - 이 파일을 git에 포함할지는 사용자 판단 (커밋 권한 규칙 G-003을 따른다)
   - "기능 하나가 끝나면(시연 통과 · 커밋 안내 뒤) 다음 기능은 새 세션에서 시작하세요 — 대화가 길어질수록 매 호출 토큰이 커집니다" 한 줄
