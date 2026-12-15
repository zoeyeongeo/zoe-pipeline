# CHANGELOG

> `/ingest` 보고서(intake)는 저장소에 두지 않는다. 실행한 사람의 홈 폴더(`~/.claude/zoe-pipeline/intake/`)에만 저장되고, 반영할 때 결론만 여기 남긴다.

## 1.6.0 — 2026-12-15

로블록스 엔진 최소 지원. `engine: roblox`면 로블록스 안내 줄과 새 규칙 두 개가 주입된다. 나머지 로블록스 규칙은 실사용에서 같은 지적이 두 번 나올 때 더한다 (설계 8-9). 유니티 프로젝트의 주입 본문은 1.5.0과 같다.

- 엔진 값: `pipeline.json` `engine`에 `roblox`. init은 `ProjectSettings/ProjectVersion.txt`가 없고 프로젝트 루트에 Rojo 프로젝트 파일 `default.project.json`이 있으면 `roblox` (감지 근거를 보고). hook은 그대로 (`rules/<engine>-style.md` · `-assets.md` 중 있는 파일만 읽음)
- 규칙: `rules/roblox-style.md` 신규 (한 파일 — 규칙이 둘뿐이라 assets 짝은 규칙이 생길 때). 머리 안내 줄 셋(주입): 원본은 Rojo가 매핑한 디스크 Luau 파일 · Studio에만 있는 것은 Studio MCP / 컴파일 없음, 정적 확인은 luau-lsp · selene / Studio · MCP · `rojo serve`가 꺼지면 `환경 대기`. **C-025** MUST 클라이언트에서 온 값은 서버에서 검사(타입 · 범위 · 소유 · 빈도), 점수 · 재화 · 보상 판정은 서버. **C-026** SHOULD 서버 전용 코드는 클라이언트가 읽는 곳에 두지 않음
- 템플릿: `templates/roblox-layout.md` 신규 (주입 안 됨) — Rojo `src/server` · `src/client` · `src/shared` → ServerScriptService · StarterPlayerScripts · ReplicatedStorage, CLAUDE.md 세 곳, 문서 주인, git 무시 대상(`rojo init` 목록 + `Docs/features/*/work.md`). init 5-0이 제안만
- 가이드: `guides/roblox-studio.md` 신규 (주입 안 됨) — 연결 확인 순서(`rojo serve` → Studio 플러그인 → Studio MCP), 정적 확인 명령(luau-lsp · selene · StyLua, 옵션 일부 확인 필요), 여러 플레이어 확인(Server & Clients), 통과로 치지 않는 것 두 줄, 응답이 없을 때 표 네 행. work.md 조사 첫머리에 로블록스 연결 확인 한 줄
- 엔진 무관 정리: W-011 출처 순서 "코드·Rider → Unity 문서 → Unity 스킬" → "코드·IDE → 엔진 공식 문서 → 엔진 스킬" (SHOULD라 주입은 제목만 → 유니티 주입 변화 없음)
- 테스트: 290 → 330개 (엔진 무관 파일 금지어에 Roblox · Luau · Rojo · Studio · RemoteEvent, 유니티 주입 1.5.0과 비교, init 감지 fixture `tests/fixtures/roblox/`)
- 주입 글자 수 (설치 경로 기준): unity 변화 0 — build 6,354자, learn 6,776자, learn + 경고 6,974자, steps 6,369자. roblox — build 4,921자, learn 5,343자, learn + 경고 5,541자
- 기존 프로젝트: 유니티는 플러그인 업데이트 후 `/zoe-pipeline:update` (버전만). 로블록스는 `/zoe-pipeline:init`

## 1.5.0 — 2026-12-14

완료 전 상태(검증 대기 · 환경 대기 등)와 검증 판정(통과 · 실패 · 미실행)을 기록에 고정. 정규식 규칙 검사 도구 rule-check 추가 — reviewer보다 먼저 싸게. 실패 처리 · 에디터 응답 없음 안내, reviewer에 테스트 끄기 · Editor 경계 확인. steps 흐름의 줄 끝 · 무시 파일 · 기록 커밋 보완.

- 상태 어휘: feature.md `상태:` 여덟 값 — `설계 전` → `승인` → `구현 중` → `검증 대기`(시연 등 사용자 확인만 남음) → `완료`, 옆길 `검증 실패` · `환경 대기` · `사용자 결정 대기`. `완료`가 아니면 "끝났다"고 말하지 않음, 멈출 때 보고는 상태 값 + 원인 분류 한 줄. 머리 키 이름 · 위치 그대로, 설계 게이트 훅은 상태 칸을 읽지 않아 판정 그대로
- 검증 판정: work.md 완료 조건 표 `결과` = `통과` / `실패` / `미실행: <이유>`, `근거` 칸 추가, 표 위 "이번에 하지 않는 것", 표 아래 "통과로 치지 않는 것" 여섯 줄 (엔진 밖 빌드 통과는 `미실행: 에디터 꺼짐 (대신 <명령> 오류 0)`). 시연 행은 `미실행: 사용자 확인 대기`로 둠. feature.md 결정 절에 검증 근거 한 줄
- 규칙 검사 도구: `tools/rule-check.py` 신규 (읽기 전용, 표준 라이브러리만) — 프로젝트 `.claude/rule-checks.json`의 기존 규칙 ID · 정규식 · 경로 glob · 제외 · 주석 건너뛰기. 심각도는 규칙 파일 값(MUST = 오류, 종료 코드 1), 없는 ID는 도구 오류(2), 앞 20줄 + 전체 개수, 끝줄 "이 패턴들만 확인한 것". `templates/rule-checks.json`은 빈 목록(기본 규칙 묶음 없음), init은 복사 제안만. reviewer는 출력의 규칙 ID를 다시 대조하지 않음. 리뷰 전 한 번은 W-013 강제 칸 · steps 흐름 절에만 (주입 안 됨). CAPABILITIES P-042, 2단계 순서 `.editorconfig` → rule-check → Roslyn
- 실패 처리: `guides/debugging.md` "실패했을 때" — 원인 분류 여섯, "원래 있던 문제"의 근거, 다시 시도 처음 + 2, 진행 중 작업 중복 시작 · 시간 초과 재전송 금지, 통과시키려고 하지 않는 것. "한글이 깨져 보일 때" 한 단락. reviewer에 테스트 삭제 · 건너뛰기 · 검사 끄기 / 빈 catch / 캐시 · 설정 초기화 확인
- 읽는 시점: 도메인 규칙 파일 머리에 `문서 성격:` · `읽는 시점:`, 프로젝트 CLAUDE.md 템플릿에 "작업 → 먼저 읽을 문서" 표, 안내 문서는 규칙을 새로 만들지 않음, 이어 하기에서 옛 기록은 그때 기준(코드와 다르면 코드)
- Unity 환경: `guides/unity-cli.md` "에디터가 응답하지 않을 때" 원인 구분 표(연결 안 됨 · 느림 · Safe Mode · 멈춤), 명령이 안 보인다 ≠ 설치 안 됨, 연결됐다 ≠ 검증됐다. work.md 조사 첫머리에 연결 확인 한 번. 미리보기 그림을 못 만든 사유는 `보는 페이지:` 괄호에
- Editor 경계 · 참고: reviewer에 `#if UNITY_EDITOR` · `UnityEditor` API · `[Conditional]` 확인 한 줄. work.md `## 참고` — 프로젝트 `references.games`가 이 기능과 안 맞으면 이유 한 줄 + AI가 고른 것으로
- steps 흐름: 기록 커밋 `docs(<기능>): [record] <Summary>`, 단계 커밋 전 줄 끝 확인(`.gitattributes`는 init 제안), feature.md 수정 파일 구분 `무시됨`. feature-stats: 상태 열 · 상태 분포 한 줄, 사람 수정 커밋에서 `[record]`와 그 전 형식의 기록 커밋(기록 폴더 · `.md`만 바꾼 커밋)을 뺌
- 테스트: 237 → 290개
- 주입 글자 수 (설치 경로 기준): 변화 0 — build 6,354자, learn 6,776자, learn + 경고 6,974자, commit: steps build 6,369자
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`. 옛 기록은 고치지 않는다

## 1.4.0 — 2026-12-10

기능 기록을 사람용(보는 페이지)과 기계용(feature.md)으로 나눔. 완료 조건은 파일이 아니라 리뷰 실행. 설계 게이트가 참고 칸(다른 게임의 감각 · 공식 문서 · 공개 코드의 구현)도 확인. `commit: steps`로 구현 단계마다 커밋해 사람이 IDE에서 개입하기 쉽게.

- 기능 기록: `templates/feature.md` 신규 (커밋) — 머리 고정 키 줄(상태 · 승인 · 보는 페이지 · 참고 감각 · 참고 구현 · 브랜치 · 플러그인 · 모드 · 모델 · 토큰 · 리뷰), `## 결정`(10줄 이내, 사람 검토), `## 수정 파일`, `## 지적`(설명 열 없음, 처리 칸), `## learn`. `templates/work.md` 신규 (커밋 안 함) — 목표 · 동작 · 게임 감각 · 예외 · 참고 · 설계안 · 가정 · 질문 · 구현 단계 · 완료 조건 · 파이프라인 메모. `templates/spec.md` · `design.md` · `review.md` 삭제 (옛 프로젝트의 커밋된 기록은 그대로)
- W-013 (MUST 그대로): "review.md가 없으면 완료 아님" → "reviewer를 돌렸고 🔴 0이며 feature.md 머리 칸이 채워졌을 때만 완료". 규칙 글 508 → 470자. W-001 · W-006 · W-010 · W-014 · W-015 · B-003 · C-008 · learn 모드 문구의 spec/design/review 참조를 feature.md / work.md로
- 설계 게이트 훅: feature.md(`- [ ] 승인`)와 옛 design.md를 합쳐 "정확히 하나" 조건. feature.md면 `참고 감각:` · `참고 구현:`도 `보는 페이지:`와 같은 기준으로 확인 (글 · `해당 없음: <이유>` 통과), 빈 칸은 한 줄에 모두
- 참고 칸: work.md `## 참고` — 감각(다른 게임) · 구현(⓪ 사용자 자료 ① 내 참고 프로젝트 ② 공식 문서 · 샘플 ③ 공개 코드). 우선순위는 사용자가 말한 것 → 프로젝트 `references` → AI가 고른 것, 고정 기본값 없음. 출처 표시 · "모름" · 공개 코드는 방식만(라이선스) · 공식 문서 우선 · 웹 검색 6번 안쪽. `templates/pipeline.json`에 `references: { games: [], code: [] }`, init이 games를 묻고 code 옮겨 오기를 제안
- 단계 커밋: `commit` 값 `steps` 추가 (기본 `never` 그대로). G-003에 한 줄 + `rules/commit.md` `commit: steps` 흐름 절(주입 안 됨): 승인 뒤 `feature/<기능>` 브랜치, 단계마다 그 단계 파일만 `<type>(<기능>): [step N] <Summary>`, 사용자 수정은 덮지 않고 커밋 안 함, 합치기 · push는 사용자. `guides/review-in-ide.md` 신규 (Rider 공식 문서 링크)
- 지표 도구: `tools/feature-stats.py` 신규 (읽기 전용) — 기능별 · 규칙 ID별 표, 사람 수정 커밋 수, 옛 형식 개수, `--limit`
- reviewer: 기능 폴더에서 feature.md만 읽음(work.md 안 읽음), 출력은 feature.md `## 지적` 표 + `리뷰:` 줄 + 대화용 설명. 주석 판정 5문항을 reviewer로 옮김
- `/zoe-pipeline:init` · `update`: `steps`, `references`, `.gitignore`에 `Docs/features/*/work.md` 제안
- 테스트: 175 → 237개
- 주입 글자 수 (설치 경로 기준): build 6,372 → 6,354자, learn 6,793 → 6,776자, learn + 경고 6,991 → 6,974자 (commit: steps build 6,369자 — 줄인 만큼 안에서)
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update` (references 추가 · `.gitignore` 제안)

## 1.3.1 — 2026-12-06

플러그인 동작 변화 없음 (규칙 · 훅 · 템플릿 · 도구 · 에이전트 그대로, 주입 글자 수 변화 0). 이 저장소를 고칠 때의 안내만 더한다.

- 저장소 개발 안내 `CLAUDE.md` 신규 — 지시문마다 반복되던 공통 원칙(작업 위치 · 순서 · 버전 4곳 · 작성자 · 주입 예산 · 사실 확인 · 기록). 플러그인 규칙은 이 저장소에 적용하지 않는다. 지시문과 다르면 지시문이 이긴다. 플러그인 루트의 CLAUDE.md는 게임 프로젝트에 읽히지 않는다 (Claude Code plugins 문서)
- 지시문 대조 에이전트 `.claude/agents/instruction-check.md` 신규 (저장소 전용, 플러그인 `agents/`가 아님) — 지시문 경로와 diff 범위만 받아 항목마다 반영됨 / 다르게 함 / 빠짐 / 확인 필요
- 버전 설명 페이지 주제 글 `dev/explain-version.md` 신규 — 멈출 때 · 보고서 뒤, 생략 조건, 저장 `.local/explain/`. `.gitignore`에 `.local/`
- 테스트: 159 → 175개. CLAUDE.md 핵심 항목 · 개인 경로 없음, 대조 에이전트 입력 · 결과 · 읽기 전용 · 플러그인 agents/에 없음, 주제 글, `.local/`, 새 파일 글이 주입 본문에 없음, 주입 글자 수 1.3.0과 같음
- 주입 글자 수 (설치 경로 기준): build 6,372자 · learn 6,793자 · learn + 경고 6,991자 (1.3.0과 같음)

## 1.3.0 — 2026-12-06

학교 사람들의 AI 사용법 대조(intake 2026-12-05) 제안 A~I 중 E를 뺀 8개. 규칙 48 → 49개 (B-003 추가), 기존 규칙 ID · 심각도 그대로. 첫 강제 hook으로 2단계(기계적 검증)를 시작한다.

- A 첫 강제 hook: `hooks/design-gate` — PreToolUse · 매처 `AskUserQuestion`. 진행 중인 기능(`Docs/features/*/design.md` 중 `- [ ] 승인` 줄이 있는 것)이 하나면 `보는 페이지:` 칸을 보고, 링크 · 로컬 HTML 경로 · `해당 없음: <이유>`가 아니면 종료 코드 2 + 고칠 방법 한 줄로 질문을 막는다. 진행 중인 기능이 없거나 둘 이상 · 승인됨 · design.md 없음이면 통과 (커밋 승인 같은 다른 질문은 그대로). 근거: Claude Code hooks 문서 "Exit code 2"(stderr가 이유로 감), "Matcher patterns"(문자 · 숫자 · `_`만이면 정확한 도구 이름). W-014 · W-015 강제 칸에 hook 추가, `templates/design.md` 칸 안내를 `해당 없음: <이유>`로
- B 시도 흔적 되돌리기: B-003 (SHOULD) — 여러 번 시도해서 고쳤거나 시연 2회 이상이면 끝내기 전에 기능 전체 diff를 보고 상관없던 시도 흔적을 되돌리고 review.md에 적는다. `bugs.md` 머리의 "모두 MUST" 문구를 뺌
- C 구현 단계 순서: `templates/design.md` — 의존되는 것이 먼저, 같이 바꿔야 컴파일되는 묶음은 한 단계 + "함께 바꿔야 컴파일", 순환은 같은 단계, 에셋은 필요해지는 코드 단계 뒤. `templates/assignment.md` 과제 순서도 같은 기준
- D 문서 주인: spec · design · review 템플릿 머리와 `templates/unity-layout.md`에 사람 검토 / AI 관리. 주입 순서는 설정 → 경고 → 파일 안내 → MUST → 색인 (확인만, 바꾸지 않음)
- F 기능마다 새 세션: W-013 끝 안내를 "회고 보고서와 다음 기능은 새 세션에서"로 넓힘 (+10자), README · init 보고에도 한 줄
- G 디버깅: `guides/debugging.md`에 순서가 꼬이는 버그(비동기 · 이벤트 · 상태 전환)는 함수 · 이벤트 단위 순서도부터, 사건이 겹치면 `FORMAL_VERIFY.md`
- H Unity YAML 읽기: `tools/unity-yaml.py` 신규 (읽기 전용, 편집 없음) — `clip`(이벤트 시각 · 함수 · Int/Float/String, `.anim` · 모델 `.meta`), `tree`(계층 · 컴포넌트 · `--component` 직렬화 필드, Variant는 덮어쓴 값만 · 중첩 프리팹 fileID도 이름으로), `refs`(GUID ↔ 경로, 참조하는 파일). 표는 `--limit`(기본 30)에서 잘라 "N개 더". Unity 안내 줄 한 줄 (`unity-assets.md`)
- I UI Toolkit: `templates/ui-toolkit.md` 신규 (주입 안 됨) — 목업 → UXML, 절대 경로 참조, 색 토큰 2단계, 컴포넌트 클래스 재사용, Controller / View / Component / ViewModel, 이름 상수, 내용에 따라 안 변하는 레이아웃, 극단 상태 검증, 프로젝트 칸 · 버전 확인 표시. `templates/unity-layout.md`에 도메인 규칙 파일 자리(`Docs/rules/`, Variant 예시), `/zoe-pipeline:init`이 UI Toolkit 프로젝트에 제안만
- 안 함: E(reviewer 싼 모델 시험, 사용자 결정 대기), 7(다른 사람 오케스트레이션 플러그인), 17(주기적 정리), YAML 편집, UI Toolkit 강제
- 테스트: 103 → 159개. design-gate 막힘 · 통과 경우, B-003, 순서 네 줄 · 문서 주인 줄, 새 세션 안내, unity-yaml(fixture `tests/fixtures/unity/`, 편집 명령 없음), ui-toolkit 프로젝트 고유 내용 없음. 규칙 ID 48 → 49, 안내 줄 8 → 9, SHOULD 26 → 27
- 주입 글자 수 (설치 경로 기준): unity build 6,265자 → 6,372자, learn 6,686자 → 6,793자, learn + 경고 6,884자 → 6,991자
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 1.2.1 — 2026-12-05

자체 eli5 스킬을 빼고 커뮤니티 `eli5` 스킬을 쓴다 (1.2.0 지시 수정분 미반영). 첫 실사용(반격 히트스톱, 코드 4파일 약 15줄에 문서가 작업 절반) 메모 3개. 규칙 ID · 심각도 그대로.

- 설명 스킬: `skills/eli5/` 삭제. 페이지는 커뮤니티 `eli5`(`/plugin install eli5@claude-community`, `/eli5:eli5 <주제>`)로 만들고, 넘기는 주제(읽는 범위 · 순서 · 보기 기준 · 저장 위치 `Docs/features/<기능>/eli5/`)는 `templates/explain-topic.md`. 스킬이 없으면 같은 형식의 로컬 HTML. `common.md`에는 스킬 이름 없음
- 작은 변경: 수정 파일 4개 이하 · 새 에셋 없음이면 설명 페이지 생략 (W-001 · W-015, 게이트 · 대안은 그대로, W-014 미리보기는 생략 없음, /fix 승격 기준 그대로)
- 짝 선언: `templates/design.md` 체크 줄에 반환값 · 매개변수 뜻 변경 → 선언 · 구현 · 주석을 함께 목록에
- Unity CLI: `guides/unity-cli.md` 신규 — 있는 명령만, 커서 저장 → `unity recompile` → `console get -- --since <커서> --level error`, `console clear` 금지 (CLI 1.0.1 내장 스킬로 확인), 도메인 리로드 끊김은 정상
- 테스트: 93 → 103개. 자체 eli5 스킬 검사 4개를 주제 템플릿 검사로 바꾸고, W-001 eli5 검사를 스킬 이름 없음 검사로 바꿈
- 주입 글자 수 (설치 경로 기준): unity build 6,231자 → 6,265자, learn 6,652자 → 6,686자, learn + 경고 6,850자 → 6,884자

## 1.2.0 — 2026-12-02

포트폴리오 프로젝트 사용자 피드백 6개 + 1.1.1 지시문 반영. 1.1.1은 내지 않았다 (실행 중 멈춤, 내용은 이 버전에 합침). 규칙 47 → 48개 (C-024 추가), W-014 SHOULD → MUST.

- 느림 · 토큰: `tools/session-stats.py` 신규 — 세션 기록을 모델 없이 집계 (작업 시간 · 오래 걸린 도구 · 모델 응답 · 컨텍스트 증가 · 서브에이전트 · 이미지). 진단(세션 3개): Unity 명령 대기가 도구 시간의 65~95%, cache read 세션당 2,000만~3,000만, 시작 컨텍스트 81~85k. 고침: Unity 명령 60초 넘으면 에디터 상태 묻기(`unity-assets.md` 안내 줄), reviewer는 기능 끝 + 큰 회차만 · 작은 회차는 그 회차 diff만(W-013, `agents/reviewer.md` 짧은 리뷰 · `model:` 한 줄), 회고 보고서는 새 세션에서, 그림은 대화에 다시 읽지 않음(W-014), 토큰 칸은 스크립트 출력(W-013, `templates/review.md`)
- 보여 주기: `/zoe-pipeline:eli5` 신규 — 기능 폴더만 읽고 페이지 하나(맨 위 "지금 내가 할 일", 이해·판단해야 하는 것만, 가로 스크롤 없음 · 표 6열 이하 · 코드 블록 없음 · 그림 먼저). W-014 MUST: 미리보기 페이지(큰 그림 · 게임 안 맥락 · 비교 숫자) 없이 게이트를 열지 않음. W-015: 게이트 전 자동 · 그 밖에는 요청 시 · 기능 끝에 리뷰 결과로 갱신
- 폴더 구조: `templates/unity-layout.md` 신규 (모험가 RPG 구조, 게임 고유 이름 뺌). `/zoe-pipeline:init`이 Unity 프로젝트에 제안만 (만들기는 사용자 확인 뒤, 기존 프로젝트는 이동 계획만)
- 중첩 타입: C-024 (SHOULD) 신규 — 클래스·구조체 안에 타입을 두지 않음. C-003의 "그 중첩 클래스" 허용 문구를 빼고 C-024를 가리킴
- 1.1.1 합침: W-001 게이트 전 W-014 · W-015 점검(조건 4개, 도구 없으면 `보는 페이지:`에 기록), 게이트 답이 대안과 다르면 구현 전에 spec · design부터. W-006은 "멈추고 보고"가 이미 있어 그대로, `templates/design.md` 수정 파일 칸에 체크 줄. Unity 안내 줄에 1/60초 표. G-003 커밋 명령 뒤 기록 파일은 한 줄 더
- hook: 템플릿 · 가이드 경로 줄을 `플러그인 폴더:` 한 줄로 (tools/ 포함, 경로 세 번 → 한 번)
- 테스트: 63 → 93개. 위 항목 본문 검사, eli5 · unity-layout · C-024 · session-stats 예제 JSONL(`tests/fixtures/`), 심각도 개수, 예산은 설치 경로 길이로 셈. common.md 엔진 무관 검사에서 `프리팹`은 뺌 (W-007 예외 줄에 원래 있음)
- 주입 글자 수 (설치 경로 기준): unity build 5,445자 → 6,231자, learn 5,862자 → 6,648자, learn + 경고 6,850자
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 1.1.0 — 2026-11-30

가드 피드백(build 모드 두 번째 기능) 회고를 읽은 사용자 피드백 2개 반영 — 고를 것·읽을 것은 보여 주기. 규칙 45 → 47개 (W 13 → 15), 기존 규칙 ID·심각도 그대로.

- 추가: W-014 (SHOULD) 보이는 선택은 보여 주고 고르게 한다 — 눈으로 판단하는 선택은 대안마다 미리보기를 한 페이지에 나란히(추천안 첫 칸), 움직이는 연출은 연속 프레임, 고르기는 질문 한 번, 못 만들면 이유를 적고 글로. Unity 방법은 `rules/unity-assets.md` 머리 안내 줄(렌더 텍스처 → PNG, 파일은 `Docs/features/<기능>/preview/`)
- 추가: W-015 (SHOULD) 복잡한 결정은 쉬운 설명 페이지로 — 대안 2개 이상 / 새 시스템 / 수정 파일 3개 이상 / 설계 2차 이상이면 코드 이름 없는 페이지 하나를 기능마다 갱신. md가 원본, 도구가 없으면 로컬 HTML, learn 모드는 설계안·답 없이 문제·제약·영향 범위까지
- 추가: `templates/design.md` 머리 줄 `보는 페이지: <링크 또는 로컬 HTML 경로> (W-015, 없으면 "해당 없음")`
- 테스트: W-014·W-015 SHOULD 주입, common.md W 15개, common.md에 Unity·도구 이름 없음, W-015 learn 설계안 없음, Unity 미리보기 안내 주입, design.md 보는 페이지 줄, 규칙 ID 45 → 47, 안내 줄 6 → 7 (56 → 63개)
- 주입 글자 수 (설치 경로 기준): unity build 5,241자 → 5,449자, learn 5,658자 → 5,866자
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 1.0.1 — 2026-11-30

규칙·hook·템플릿·스킬·에이전트 내용은 1.0.0과 같다.

- 바뀜: `plugin.json` 설명에서 아직 없는 기능(크기별 흐름 /fix·/feature, 기계적 검증)을 빼고 지금 있는 것만 적음 — 규칙 주입, learn/build 모드, 기능 기록 템플릿, 독립 리뷰 에이전트, 외부 자료 대조(/ingest)
- 테스트: plugin.json 설명에 ⏳ 기능(/fix, /feature, 기계적 검증) 없음 (55 → 56개)
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 1.0.0 — 2026-11-30

첫 안정 버전. 규칙·hook·템플릿 내용은 0.6.5와 같다 (규칙 45개, ID·심각도 그대로). 추가는 `/zoe-pipeline:ingest`와 리뷰 에이전트.

- 1.0 기준: 규칙이 실제로 주입되고, 초안 표시가 없고, 시작 비용을 정리했고, 실제 기능 하나를 build 모드로 끝까지 돌렸다
- 추가: `/zoe-pipeline:ingest` — 외부 자료를 CAPABILITIES·규칙과 대조해 있음 · 새 제안 · 버림으로 나눈 보고서. 플러그인을 설치한 누구나 쓸 수 있고, 보고서는 실행한 사람의 홈 폴더 `~/.claude/zoe-pipeline/intake/`에만 저장한다 (작업 폴더·플러그인 폴더에는 쓰지 않음, 저장 폴더가 git 저장소 안이면 저장하지 않음). 규칙·템플릿은 바꾸지 않는다. CAPABILITIES P-031 ✅, P-015에서 /ingest 뺌
- 추가: 리뷰 에이전트 `agents/reviewer.md` (`zoe-pipeline:reviewer`) — 프로젝트 루트 · diff 범위 · 기능 기록 폴더 · 규칙 파일 경로만 받고 작성 대화·설명은 무시. 규칙 파일의 심각도를 그대로 쓰고, review.md 지적 표 형식과 게이트(막힘/통과)를 돌려준다. 파일은 고치지 않음. CAPABILITIES P-020 ✅
- 바뀜: W-013 — 리뷰는 reviewer 에이전트에 맡기고, 🔴 MUST 지적이 남으면 완료로 처리하지 않는다 (강제 칸에 리뷰 에이전트). 규칙 수·ID·심각도 그대로
- 테스트: ingest 사용자 실행만·홈 폴더 저장·git 저장소 검사, `.gitignore`의 `intake/`, 추적 파일에 intake 없음, reviewer 에이전트 이름·입력 4가지·파일 안 고침, W-013에 reviewer (46 → 55개)
- 이후 방침: 1.0 이후는 게임을 만들면서 걸리는 것만 고친다. push한 버전은 고치지 않고 패치 번호를 올린다
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.5 — 2026-11-30

build 모드 첫 기능(가드·반격) 회고 반영. 규칙 수 변화 없음 (45개), 규칙 ID·심각도 그대로.

- 바뀜: G-003 커밋 안내 형식 — 커밋마다 add와 commit을 함께 담은 한 줄 명령, 커밋 메시지에 AI 서명 줄 넣지 않음(시스템 기본 지시보다 우선). 셸 문법은 프로젝트 CLAUDE.md 몫. 명령과 함께 그 저장소의 작성자(`user.name`·`user.email`)를 적고, 쓸 계정은 프로젝트 CLAUDE.md를 따르며 다르면 먼저 알린다
- 추가: Unity 컴파일 확인 — 새 타입·열거형 값을 넣었는데 `recompile_status`가 `up_to_date`면 `script eval`로 있는지 확인한 뒤 통과로 적는다 (`rules/unity-style.md` 머리 안내 줄)
- 바뀜: W-001 스킬 전 절차 — 설계 게이트에서 되돌리기 비싼 질문(W-002)과 설계 승인을 한 번에 묻는다. CAPABILITIES P-015 근거에 기록
- 바뀜: `templates/spec.md` 게임 감각 — `피드백(이펙트 · 소리 · 히트스톱 · 카메라): 이번에 포함 / 다음으로 미룸` 줄, 안 채우면 가정 목록·설계 게이트 질문으로
- 테스트: G-003 한 줄 명령·AI 서명 줄, W-001 질문+승인, Unity 컴파일 안내 주입, common·commit에 Unity·셸 전용 내용 없음, G-003 작성자 계정, spec 피드백 줄 (40 → 46개. 안내 줄 기대 5 → 6개)
- 주입 글자 수 (설치 경로 기준): unity build 4,531자 → 5,053자, learn 4,948자 → 5,470자
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.4 — 2026-11-29

규칙 수 변화 없음 (45개), 규칙 내용·ID·심각도 그대로.

- 바뀜: 규칙 파일 머리 안내 줄(`>` 줄, 출처 제외)을 주입에 포함 — 0.6.3에서 빠졌던 B·C·A·G 파일 안내 5줄 (설치 경로 기준 unity build 4,079자 → 4,531자, learn 4,500자 → 4,952자)
- 바뀜: A-004 시행 확정, 초안 표시 제거 — `출처:` 줄을 `0.1.0 제안, 2026-11-28 시행 결정`으로
- 테스트: 안내 줄 포함·안내 출처 줄 제외·unreal에서 unity-* 안내 없음·rules/*.md에 `승인 필요` 0개 (35 → 40개)
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.3 — 2026-11-29

규칙 수 변화 없음 (45개), 규칙 파일 내용·ID·심각도 그대로. 주입 형태만 바뀜.

- 바뀜: SessionStart 주입을 10,000자 제한 아래로 — MUST 전문 + 나머지 색인, 상세는 rules/ 파일 (RPG build 기준 12,865자 → 3,999자. 0.3.0부터 제한을 넘어 규칙 대부분이 앞 2,000자 미리보기 밖에 있었음)
- 테스트: 본문 7,000자 이하(유니코드 글자 수), rules/*.md 규칙 ID 45개가 한 번씩, 상세 경로가 실제 파일, MUST 예외 줄·SHOULD 제목 색인·이유/강제 칸 없음 (27 → 35개)
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.2 — 2026-11-28

프롬프트 감사(prompt-audit) 반영. 규칙 수 변화 없음 (45개), 규칙 ID 유지.

- 유지: W-001 — 지금 흐름(/fix·/feature, 스킬 전 손 절차, 승격 기준) 그대로. 강제 칸의 `(3단계) 스킬`도 이 판정에 따라 남김
- 바뀜: commit 기본값을 모든 곳에서 `never`로 — hook이 pipeline.json에 `commit`이 없을 때 쓰던 `on-request`를 `never`로 (템플릿·init은 이미 `never`)
- 바뀜: 로드맵 줄을 규칙에서 `CAPABILITIES.md`로 — rules의 `강제` 칸에는 지금 동작하는 방식만 남기고, `(2단계) Analyzer`·`(3단계) /feature` 같은 예정 강제는 "예정 강제 — 규칙별" 표로 옮김 (W-001 제외). README 규칙 형식 설명·예시도 맞춤
- 바뀜: `출처:` 줄은 규칙 파일에 남기고, `hooks/session-start`가 주입할 때만 걸러 냄
- 바뀜: W-010 · G-003 특정 사례 문구를 일반 규칙으로 — W-010 "기존 대형 로그(특정 파일명)" → "여러 기능의 기록이 한 파일에 쌓이는 기존 단일 로그", G-003 이유 "출시 준비 중인 프로젝트 보호" → 커밋·push는 되돌리기 어렵고 언제 남길지는 사용자가 정한다
- 바뀜: W-011 엔진 API 사실은 추측하지 않고 확인한다: 코드·Rider → Unity 문서 → (있으면) Unity 스킬 (Unity 공식 플러그인 의존 문구 삭제)
- 테스트: 주입 출력에 `출처:` 줄 없음 · 파일에는 남음, commit 키 없음 → never, 템플릿·init commit 기본값 never (22 → 27개)
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.1 — 2026-11-27

0.6.0 build 모드 쪽 정리. 규칙 수 변화 없음 (45개).

- 바뀜: `templates/review.md` 머리를 두 줄로 — `플러그인 / 모델 / 모드`, `토큰: 메인 / 리뷰 에이전트`(사용자가 세션 사용량을 보고 적고, 모르면 "미측정"). 지표를 플러그인 버전 × 모델로 나눠 보고 기능당 토큰을 남긴다. 작성자 칸은 `작성자(AI/나)`. W-013 채울 칸에도 반영
- 추가: P-024 review.md 필수 + 머리 줄, P-025 주석 판정 5문항 + `yap` 꼬리표 (P-020 리뷰 에이전트에서 떼어 냄 — 에이전트 없이 템플릿에서 동작)
- 바뀜: 쪽지시험은 learn 모드에서만 기능 끝에 낸다. build는 빠르게 개발하는 모드라 사용자가 요청할 때만. learn도 배울 게 없는 배선·반복 작업뿐인 기능은 생략할 수 있고, 생략하면 review.md에 이유 한 줄. `templates/review.md`의 힌트·쪽지시험 칸에 "learn 모드에서만", hook 문구 반영
- 바뀜: 시연 대상 "과제 필수 항목" → "필수 동작 (learn: 과제 필수 항목)" — build 모드에서도 맞는 말로. W-012, `templates/spec.md`
- 보류: 토큰 자동 집계 스크립트
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.6.0 — 2026-11-26

첫 `/feature`(RPG 공격 입력 버퍼, 2026-11-23~24)에서 드러난 문제를 고친다: learn 모드가 "정답을 문장으로" 주게 되고 플레이 확인이 과했고, 리뷰가 파일로 남지 않아 지표가 사라졌다. 규칙 44개 → 45개.

- 추가: `templates/assignment.md` 과제지 (P-017) — learn 모드 `[나]` 단계는 결과로 확인되는 조건·맞물리는 지점만 주고, 클래스·멤버 이름·시그니처·순서·함정은 주지 않는다. 힌트는 요청할 때만 3단계(방향 → API·코드 위치 → 코드 일부)
- 바뀜: `templates/design.md` learn 모드는 같이 설계 (P-018) — AI는 문제·제약·영향 범위만, 사용자가 먼저 안을 내고 AI가 빈 곳·대안 1개·위험을 짚는다. "사용자 안 / 바뀐 점 / 이유" 기록. W-004 예외에 반영
- 바뀜: W-012 확인 방법을 측정·화면·사람 → 증명(코드 추적 기본, 형식 검증은 사건이 겹치는 곳만) · 시연(한 번) · 측정(예외)으로. R-ID마다 측정 행을 두던 방식은 없앤다. `templates/spec.md` 완료 조건 표와 시연 순서 칸
- 추가: W-013 기능 끝에 review.md가 없으면 완료 아님 (MUST). 기존 W-008(완료 주장 전 증거)과 목적이 달라 새 규칙으로 둔다
- 바뀜: `templates/review.md` — 머리에 `모델:`(리뷰에 모델명을 남겨 지표를 모델별로 나눠 본다), 지적을 표(단계·심각도·규칙 ID·파일·작성자)로, `## 힌트 사용`, `## 설명해 보세요` → `## 쪽지시험`(객관식 3~5문항, P-019), `## 파이프라인 메모`
- hook: learn 모드 문구를 같이 설계 · 과제지 · 힌트 단계 · 쪽지시험으로, build 모드의 "설명해 보세요"를 쪽지시험으로
- 바뀜: C-021 새로 쓴 주석도 말하는 동작이 코드에 있는지 리뷰에서 확인 (주석에는 컴파일러가 없어 리뷰가 유일한 방어선)
- 추가: 주석 판정 5문항(가치 · 무엇 반복 · 과정·독백 · 위치 · 길이)과 `yap(문항 번호)` 꼬리표 — `templates/review.md` 지적 형식, C-008 판정이 이를 가리킨다. 규칙 ID는 그대로 두고 꼬리표로 주석 지적을 버전·모델별로 모아 센다
- 추가: `guides/FORMAL_VERIFY.md` (P-033) — 두 프로젝트 사본을 옮기고 "기존 테스트 우선" → "기존 확인(시연 · 코드 추적 · 있으면 자동 테스트) 우선"
- 보류: `agents/reviewer.md`(3단계 리뷰 에이전트 — 그때 5문항을 옮긴다), `/feature` 스킬 learn 분기(3단계 스킬이 아직 없음 — 다음 기능은 손으로 이 형식대로), `.editorconfig`·Roslyn 분석기(주석 길이 상한·Yap 문구 검사 포함)·"다 썼어" 컴파일 절차(2단계), `Docs/features/` 커밋 여부
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update`

## 0.5.0 — 2026-11-21

intake 2026-11-21 (Fable 5.2 화제작 50개 영상) 반영. 규칙 43개 → 44개.

- 추가: W-012 플레이 확인은 방법까지 정한다 — 게임 감각 요구사항은 측정 / 화면 / 사람 중 확인 방법과 기준을 정하고, 사운드·손맛은 AI가 "확인함"으로 처리하지 않는다 (P-016)
- `templates/spec.md`: 게임 감각은 숫자로 쓰라는 안내, `## 우선순위 (충돌 시)`, 완료 조건의 플레이 확인을 R-ID별 표(확인 방법 · 기준 · 결과)로
- `CAPABILITIES.md`: P-016 추가, P-020에 "리뷰어에게 작성 대화를 넘기지 않는다" 조건 메모
- 보류: 관리자·서브에이전트 분업(3단계 /feature 설계 때), 로직은 코드로(UnityEvent·비주얼 스크립팅 금지 후보, RPG 확인 필요)
- 추가: `/zoe-pipeline:update` (P-008) — 설치 버전과 다르면 CHANGELOG를 버전별로 요약해 보여 주고, 승인 시 `pipeline` 버전을 올린다. 인자로 mode·commit도 바꾼다. 설치본이 더 오래됐으면 바꾸지 않는다 (사용자 요청: "새 버전 적용이 init인 건 이상하다")
- 바뀜: `/zoe-pipeline:init`은 처음 적용만 한다. 이미 있으면 아무것도 바꾸지 않고 update를 안내한다
- hook: 버전 불일치 경고에 `/zoe-pipeline:update` 안내 추가
- 테스트: W-012 주입, update 안내 확인 추가
- 기존 프로젝트: 플러그인 업데이트 후 `/zoe-pipeline:update` (0.5.0부터 init은 버전을 올리지 않는다)

## 0.4.0 — 2026-11-20

RPG 기준선 재분류(설계 8-11). RPG 리뷰 지적 46건을 기준선으로 기록하고(`metrics/baseline-rpg.csv`, 비공개), 두 번 이상 나온 UNMAPPED를 규칙으로 올림. 규칙 38개 → 43개.

- 추가: B-001 bool 방향 확인, B-002 거리 비교 기준 하나로 (새 파일 `rules/bugs.md`, 엔진과 무관하게 주입)
- 추가: C-021 동작을 바꾸면 주석도 같이, C-022 초기화가 실패해도 정리 경로는 안전하게, C-023 쓰지 않는 코드 제거
- hook: `bugs.md` 주입, 규칙 ID 안내에 `B-` 추가. 테스트에 B-001 · C-021 주입 확인 추가
- 기준선 CSV는 규칙 추가 전 기준으로 둔다 (UNMAPPED 그대로)
- `.gitignore`: 프로젝트 기준선 `metrics/baseline-*.csv`는 저장소에 두지 않는다 (템플릿만)
- 기존 프로젝트: `/zoe-pipeline:init`으로 0.4.0으로 올리면 적용

## 0.3.0 — 2026-11-18

모험가 RPG `Assets/Code/CLAUDE.md`(코드 컨벤션·최적화·커밋·디버깅)와 `.claude/skills/cs-review` 검토 항목을 전역 규칙으로 이식. 규칙 31개 → 38개.

- 채움: C-001 이름, C-002 서식, C-011 Assert·로그 메시지 형식 (`[RPG 이식]` 빈칸 해소)
- 구체화: C-004(구독 함수 쌍), C-005(`[field: FormerlySerializedAs]`, 윗줄에 따로), C-006(summary 문구·위치), C-007(Unity 메시지 포함), C-008("-다" 한 문장), C-013(구체 타입 의존 시 이유)
- 추가: C-014 주석 언어·필드 주석, C-015 로그 수준·디버깅 로그 금지, C-016 직렬화 노출 방식, C-017 이벤트 통지·폴링 금지, C-018 프레임 함수 조회 금지, C-019 매 프레임 할당 금지, C-020 프레임 함수 위치·애니메이터 해시
- 커밋: G-001 type 목록을 RPG에 맞춤(`asset` 제거, 제목 대문자), G-002 `.meta` 동반·생성물 제외, G-003 never일 때 파일 묶음·`git add` 명령 안내
- guides/debugging.md: RPG 절차(인스펙터 값 먼저 의심, learn 모드의 임시 로그 방식)와 유니티 함정 목록
- RPG에만 해당해서 옮기지 않은 것: 네임스페이스 루트 `Code.*`, `ModuleOwner`·`IndexedAsset` 이름 예외, BT 그래프 타입 문자열, 에디터 백킹 필드 접근, 모듈·FSM 설계 관례
- 기존 프로젝트: `/zoe-pipeline:init`으로 0.3.0으로 올리면 적용

## 0.2.1 — 2026-11-18

- 수정: Windows에서 SessionStart hook이 실패해 규칙이 주입되지 않던 문제. `run-hook.cmd`의 한글 REM 주석 때문에 cmd가 LF 줄을 잘못 잘라 `exit /b 1`(또는 255)로 끝났다. 주석을 ASCII로 바꾸고, 테스트에 "run-hook.cmd ASCII 전용" 검사 추가
- 발견: RPG 첫 적용 때 세션 안 Claude가 hook을 직접 실행해 진단
- 0.1.0, 0.2.0을 Windows에서 쓰면 규칙이 주입되지 않는다 → `/zoe-pipeline:init`으로 0.2.1로 올릴 것

## 0.2.0 — 2026-11-18

- `/zoe-pipeline:init` 추가 (P-007): 현재 프로젝트에 `.claude/pipeline.json`을 만든다. 인자로 mode·commit 지정, 이미 있으면 덮어쓰지 않고 버전 올리기만 제안
- 출처: 사용자 요청 ("적용도 딸깍으로")
- 적용된 프로젝트는 `/zoe-pipeline:init`을 다시 실행하면 0.2.0으로 올릴 수 있다. 규칙 변경 없음

## 0.1.0 — 2026-11-18 (초안)

구축 1단계 뼈대.

- 플러그인 매니페스트 + 로컬 마켓플레이스
- SessionStart hook: `.claude/pipeline.json`이 있는 프로젝트에만 규칙·모드·커밋 권한 주입, 버전 불일치 경고 (P-001, P-003, P-004, P-013)
- rules: common(W-001~011), unity-style(C-001~013), unity-assets(A-001~004), commit(G-001~003)
  - C-001, C-002, C-011은 RPG 컨벤션 이식 전 빈칸
  - A-004(.meta 직접 편집 금지)는 초안 제안, 승인 필요
- templates: spec, design(수정 파일 목록 포함), review, defaults, pipeline.json, CLAUDE.md 뼈대, 규정 체크리스트
- 반영한 intake: 2026-11-18 외부 영상 검토 — A 규정 체크리스트, B 범위 이탈 검사(지금은 W-006 문서, 검사는 2단계)

### 설계 문서와 다른 점 (확인 필요)
- 규칙 ID 접두사를 파일별로 나눔: W(작업) · C(코드) · A(에셋) · G(커밋). 설계 문서는 C-ID만 언급
- pipeline.json에 `commit` 칸 추가 (`never` | `on-request`) — 설계의 "커밋 권한은 프로젝트 설정"을 구체화
