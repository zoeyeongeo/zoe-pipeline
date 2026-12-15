# CAPABILITIES — zoe-pipeline이 가진 것

`/ingest`의 대조 기준. 메커니즘만 적는다 (규칙은 rules/의 W·B·C·A·G-ID). 플러그인 파일이 바뀌면 같이 갱신한다.
상태: ✅ 동작 / 📝 문서·템플릿만 / ⏳ 예정(구축 단계)

| ID | 층 | 무엇 | 어디 | 상태 | 근거 |
|---|---|---|---|---|---|
| P-001 | 1 | SessionStart 규칙 주입 (pipeline.json 있는 프로젝트만) — MUST 규칙·예외 줄 + 나머지 제목 색인 + 상세 파일 절대 경로, 7,000자 예산 | hooks/session-start | ✅ | superpowers |
| P-002 | 1 | 규칙 ID + 심각도 + 강제 방식 형식 | rules/*.md | 📝 | 설계 8-2 |
| P-003 | 2 | 프로젝트별 설정·버전 고정 (mode, engine, commit, references — 참고 게임 · 구현을 볼 곳, 고정 기본값 없음) | templates/pipeline.json, skills/init | ✅ | 설계 8-1, 1.4.0 (references) |
| P-004 | 2 | 버전 불일치 경고 | hooks/session-start | ✅ | 설계 8-12 적용 규칙 |
| P-005 | 2 | 프로젝트 규정 체크리스트 K1~K11 | templates/project-rules-checklist.md | 📝 실험 | intake 2026-11-18 |
| P-006 | 2 | 새 프로젝트 CLAUDE.md 뼈대 | templates/CLAUDE.md | 📝 | 설계 8-8 |
| P-007 | 2 | 프로젝트 적용 명령 (pipeline.json 생성, Unity면 폴더 구조 · 문서 주인 · 도메인 규칙 파일 자리 제안, UI Toolkit이면 규칙 템플릿 제안 — 만들기는 사용자 확인 뒤) | skills/init, templates/unity-layout.md | ✅ | 사용자 요청 0.2.0, 1.2.0 (모험가 RPG 구조처럼), 1.3.0 intake 2026-12-05-school-ai-usage.md (학교 사례) |
| P-008 | 2 | 프로젝트 갱신 명령 (버전 올리기 + CHANGELOG 요약, mode·commit 변경) | skills/update | ✅ | 사용자 요청 0.5.0 |
| P-010 | 3 | Intake 명세 (요구사항 ID, 게임 감각, 가정 목록, 질문 3개 상한) — 1.4.0부터 커밋 안 하는 작업 메모 | templates/work.md | 📝 | Spec Kit, unity-ai-workflow |
| P-011 | 3 | 질문 vs 가정 기본값 표 | templates/defaults.md | 📝 | 설계 8-3 |
| P-012 | 3 | 설계 대안 + 구현 단계 담당자 · 의존 순서(같이 바꿔야 컴파일되는 묶음은 한 단계) + 수정 파일 목록 | templates/work.md, templates/feature.md(수정 파일), templates/assignment.md | 📝 | 설계 6-3, 1.3.0 intake 2026-12-05-school-ai-usage.md (학교 사례) |
| P-013 | 3 | learn / build 모드 주입 | hooks/session-start | ✅ | 설계 7장 |
| P-014 | 3 | /fix → /feature 승격 기준 E1~E5 | (설계 6-1) | ⏳ 3단계 | 설계 6-1 |
| P-015 | 3 | /fix, /feature, /bootstrap 스킬 | skills/ | ⏳ 3단계 | 질문+승인 1회 묶음을 기본 흐름으로 (2026-11-30 가드·반격 회고) |
| P-016 | 3 | 확인 증거: R-ID별 확인 방법(증명 — 코드 추적 → 예외로 형식 검증 · 시연 1회 · 측정은 예외) + 기준, 숫자 목표, 충돌 시 우선순위 | templates/work.md, W-012 | 📝 | intake 2026-11-21, 회고 2026-11-24, intake 2026-11-24 |
| P-017 | 3 | learn 모드 과제지: 결과로 확인되는 조건 · 맞물리는 지점만, 힌트 3단계(요청 시) 기록 | templates/assignment.md | 📝 | 회고 2026-11-24 (수행평가 형식) |
| P-018 | 3 | learn 모드 같이 설계: AI는 문제·제약·영향 범위만, 사용자 안 먼저 → AI가 빈 곳·대안·위험 | templates/work.md, W-004 | 📝 | 회고 2026-11-24 |
| P-019 | 3 | 쪽지시험: 기능 끝 객관식 3~5문항(이번 지적·함정·API 근거), 틀린 문항 기록 | templates/feature.md `## learn` | 📝 | 회고 2026-11-24 |
| P-034 | 3 | 보여 주기 페이지 (미리보기 · 쉬운 설명) — 눈으로 고르는 선택은 미리보기 페이지 없이 게이트를 열지 않음(W-014 MUST, 큰 그림 · 게임 안 맥락 · 비교 숫자), 복잡한 결정은 게이트 전에 자동, 그 밖에는 요청 시, 수정 파일 4개 이하 · 새 에셋 없음이면 생략(W-014는 생략 없음). 외부 `eli5` 스킬 + 넘기는 주제 템플릿. 맨 위 "지금 내가 할 일", 이해·판단해야 하는 것만, 기능마다 페이지 하나 갱신. md가 원본, 도구가 없으면 로컬 HTML | W-014, W-015, W-001, 외부 `eli5` 스킬, templates/explain-topic.md, templates/feature.md `보는 페이지:` | ✅ | 1.1.0 지시문, 1.2.0 (두 프로젝트에서 SHOULD가 작동 안 함, 사용자 피드백 2·3·6), 1.2.1 (자체 스킬 → 커뮤니티 스킬, 작은 변경 생략) |
| P-035 | 4 | 세션 진단 — 세션 기록을 모델 없이 집계 (작업 시간 · 오래 걸린 도구 · 모델 응답 · 컨텍스트 증가 · 서브에이전트 · 이미지). feature.md `토큰:` 칸의 출처 | tools/session-stats.py, W-013 | ✅ | 1.2.0 (사용자 피드백 5: 느림 · 토큰) |
| P-020 | 4 | 독립 리뷰 에이전트 (심각도·규칙 ID·확인 필요) | agents/reviewer.md, W-013 | ✅ (🔴 MUST 남으면 완료 아님) | superpowers, cs-review. 조건: 작성 대화·추론을 넘기지 않고 diff·기능 기록 폴더·규칙 경로만 준다 (intake 2026-11-21). 1.4.0: 기능 폴더에서 feature.md만 읽음(work.md 안 읽음), 출력은 feature.md `## 지적` 표(설명 열 없음) + `리뷰:` 줄 |
| P-024 | 4 | 기능 기록 feature.md 하나(머리 고정 키 줄 · 결정 10줄 · 수정 파일 · 지적 · learn) — 완료 조건은 reviewer 실행 · 🔴 0 · 머리 칸(플러그인 · 모드 · 모델 · 토큰 · 리뷰) 채움. 작업 메모 work.md는 커밋 안 함 | templates/feature.md, templates/work.md, W-013 | 📝 | 회고 2026-11-24, intake 2026-11-24 (모델명), 1.4.0 (사용자: spec · design · review를 사람이 안 읽음) |
| P-025 | 4 | 주석 판정 5문항(가치 · 무엇 반복 · 과정·독백 · 위치 · 길이) + `yap(문항 번호)` 꼬리표 — 규칙 ID는 그대로, NIT, 고칠지는 사람이 정함 | agents/reviewer.md, C-008 | 📝 | intake 2026-11-25 |
| P-036 | 4 | 첫 강제 hook (2단계 시작): 설계 게이트 질문(`AskUserQuestion`) 전에 진행 중인 기능 feature.md(또는 옛 design.md)의 `보는 페이지:` 칸 확인 (1.4.0: feature.md면 `참고 감각:` · `참고 구현:` 칸도, 빈 칸은 한 줄에 모두) — 링크 · 로컬 HTML · `해당 없음: <이유>`가 아니면 종료 코드 2로 막음, 진행 중 기능이 없거나 여럿 · 승인됨이면 통과 | hooks/design-gate, hooks/hooks.json (PreToolUse) | ✅ | intake 2026-12-05-school-ai-usage.md (학교 사례) 제안 A (W-014 · W-015 글 규칙 두 번 실패) |
| P-021 | 4 | 컴파일 hook (Unity CLI) | hooks/ | ⏳ 2단계 | 설계 8-4 |
| P-022 | 4 | 커스텀 Roslyn 분석기 | analyzers/ | ⏳ 2단계 | 설계 8-4 |
| P-023 | 4 | 범위 이탈 검사 | hooks/ | ⏳ 2단계 (지금은 W-006 문서) | intake 2026-11-18 |
| P-030 | — | 지표: 기준선 CSV 형식 | metrics/ | 📝 | 설계 8-11 |
| P-031 | — | 외부 자료 반영 보고서 `/zoe-pipeline:ingest` (비공개 — 실행한 사람의 홈 폴더 `~/.claude/zoe-pipeline/intake/`에만 저장, git 저장소 안이면 저장 안 함, 반영은 사람이) | skills/ingest | ✅ | 설계 8-12, 사용자 요청 1.0.0 (다른 사람도 쓰되 자료는 본인만) |
| P-032 | — | 디버깅 절차 (순서가 꼬이는 버그는 순서도부터 → 겹치면 형식 검증), 실패했을 때(원인 분류 · "원래 있던 문제"의 근거 · 다시 시도 상한 · 진행 중 작업 중복 시작 금지 · 통과시키려고 하지 않는 것), 한글 깨짐 | guides/debugging.md | 📝 | 기존 두 프로젝트, 1.3.0 intake 2026-12-05-school-ai-usage.md (학교 사례), 1.5.0 |
| P-039 | 3 | 참고 칸: 설계안 전에 감각(다른 게임) · 구현(내 참고 프로젝트 → 공식 문서 · 샘플 → 공개 코드) 참고, 출처 표시 · 모름 · 라이선스 · 공식 문서 우선 · 검색 6번 안쪽, 우선순위는 사용자가 말한 것 → 프로젝트 references → AI가 고른 것 | templates/work.md `## 참고`, templates/feature.md 두 칸, hooks/design-gate | ✅ | 1.4.0 (사용자: 다른 게임 · 공식 문서 참고를 항상 사용자가 먼저 말함) |
| P-040 | 2 | 단계 커밋 `commit: steps`: 승인 뒤 기능 브랜치, 구현 단계마다 그 단계 파일만 커밋, 사용자 수정은 덮지 않고 커밋 안 함, 합치기 · push는 사용자. 1.5.0: 기록 커밋 `[record]` 형식, 커밋 전 줄 끝 확인(`.gitattributes`는 init 제안), git 무시 파일은 `무시됨` | rules/commit.md G-003 · `commit: steps` 절, hooks/session-start, guides/review-in-ide.md | 📝 | 1.4.0 (사용자: AI 코드를 직접 고칠 때 무엇이 바뀌었는지 · IDE를 못 씀) |
| P-041 | — | 기능 지표 읽기 도구 (읽기 전용): 상태 분포 한 줄, 기능별(상태 · 날짜 · 플러그인 · 모드 · 모델 · 토큰 · 🔴🟡🟢 · 사람 수정 커밋 수 — 단계 · 기록 커밋 제외) · 규칙 ID별 표, 옛 형식 개수 | tools/feature-stats.py | ✅ | 1.4.0 (지표 칸을 읽는 쪽을 같이), 1.5.0 (상태 열, `[record]` · 기록 파일만 바꾼 커밋 제외) |
| P-042 | 4 | 정규식 규칙 검사 도구 (읽기 전용): 프로젝트 `.claude/rule-checks.json`(기존 규칙 ID · 정규식 · 경로 glob · 제외 · 주석 건너뛰기)으로 한 줄 패턴을 reviewer보다 먼저 본다. 심각도는 규칙 파일 값(MUST = 오류 · 종료 코드 1), 없는 ID는 도구 오류, 앞 20줄 + 전체 개수, 끝줄 "이 패턴들만 확인한 것". reviewer는 그 규칙 ID를 다시 대조하지 않음. 템플릿은 빈 목록, init은 복사 제안만 | tools/rule-check.py, templates/rule-checks.json, agents/reviewer.md, W-013 강제 칸 | ✅ | 1.5.0 (LLM 리뷰보다 싼 기계 검사 먼저) |
| P-044 | 2 | 로블록스 엔진 최소 지원: `engine: roblox` (init이 Rojo 프로젝트 파일로 감지), 엔진 규칙 파일 안내 줄(원본 = Rojo 디스크 파일 · 정적 확인 luau-lsp · selene · 확인 못 하면 환경 대기), C-025 서버 권한 · C-026 서버 전용 코드 배치, Rojo 폴더 구조 · git 무시 대상 제안, Rojo · Studio 플러그인 · Studio MCP 연결 확인 순서 · 응답이 없을 때 표 | rules/roblox-style.md, templates/roblox-layout.md, guides/roblox-studio.md, skills/init | 📝 | 1.6.0 (출시 목표 로블록스 게임 기획 완료, 파이프라인이 유니티 전용이라 막힘) |
| P-043 | 4 | 검증 어휘: feature.md `상태:` 여덟 값(설계 전 · 승인 · 구현 중 · 검증 대기 · 완료 + 검증 실패 · 환경 대기 · 사용자 결정 대기), work.md 완료 조건 `결과`(통과 / 실패 / 미실행: 이유) · `근거` 칸 · "이번에 하지 않는 것" · "통과로 치지 않는 것", 실패 원인 분류 · 다시 시도 상한(처음 + 2) · 통과시키려고 하지 않는 것, 에디터 응답 없음 원인 표 | templates/feature.md, templates/work.md, guides/debugging.md, guides/unity-cli.md, tools/feature-stats.py(상태 열 · 분포) | 📝 | 1.5.0 (RPG 실사용 2026-12-14: 시연 대기를 적을 값이 없음, 엔진 밖 빌드를 어디에 적을지 없음) |
| P-037 | — | Unity YAML 읽기 도구 (읽기 전용): 클립 이벤트 · 프리팹/씬 계층 · 컴포넌트 필드 · Variant 덮어쓴 값 · GUID 참조, 짧은 표 + "N개 더" | tools/unity-yaml.py, `unity-assets.md` 안내 줄 | ✅ | intake 2026-12-05-school-ai-usage.md (학교 사례) 제안 H (클립 YAML을 통째로 읽던 가드 타이밍 신호) |
| P-038 | — | 도메인 규칙 파일 템플릿: UI Toolkit (목업 → UXML, 토큰 2단계, 역할 분리, 고정 레이아웃 + 극단 상태 검증), 문서 주인 표시 (사람 검토 / AI 관리) | templates/ui-toolkit.md, templates/unity-layout.md, feature · work 템플릿 머리 | 📝 | intake 2026-12-05-school-ai-usage.md (학교 사례) 제안 D · I |
| P-033 | — | 형식 검증 정책 (언제 쓰고 언제 안 쓰나, 기존 확인 우선) | guides/FORMAL_VERIFY.md | 📝 | 기존 두 프로젝트, intake 2026-11-24 |

## 예정 강제 — 규칙별

rules/의 `강제` 칸에는 지금 동작하는 방식만 적는다. 구축 단계에서 붙일 강제는 여기서 관리한다 (0.6.2에 rules에서 옮김). W-001은 지금 흐름을 그대로 두어 rules에 남아 있다.
2단계 기계 검사 순서: `.editorconfig`(편집기 서식) → rule-check(정규식 한 줄, P-042) → Roslyn 분석기(P-022). 앞에서 잡히는 것은 뒤로 넘기지 않는다.

| 규칙 | 예정 강제 | P-ID |
|---|---|---|
| W-005 | 범위 검사 | P-023 ⏳ 2단계 |
| W-006 | Verify 범위 검사 (.meta, 자동 생성 파일 제외) | P-023 ⏳ 2단계 |
| W-007 | /feature 스킬 | P-015 ⏳ 3단계 |
| W-008 | 컴파일 hook | P-021 ⏳ 2단계 |
| W-010 | 스킬 | P-015 ⏳ 3단계 |
| W-012 | /feature Verify | P-015 ⏳ 3단계 |
| W-013 | /feature Retro (지표 읽기는 tools/feature-stats.py ✅) | P-015 ⏳ 3단계 |
| A-003 | 범위 검사 | P-023 ⏳ 2단계 |
| C-001 | .editorconfig → rule-check(프로젝트가 패턴을 넣으면) | ⏳ 2단계 (rule-check P-042 ✅) |
| C-002 | .editorconfig → rule-check(줄 끝 공백 · 140자 같은 한 줄 패턴) → Analyzer | P-042 ✅ · P-022 ⏳ 2단계 |
| C-003 | Analyzer ZOE003 | P-022 ⏳ 2단계 |
| C-006 · C-007 · C-009 · C-010 · C-016 · C-018 | Analyzer | P-022 ⏳ 2단계 |
| C-008 | Analyzer (두 문장 이상) | P-022 ⏳ 2단계 |
| C-011 | Analyzer (조건 개수, 접두어 형식) | P-022 ⏳ 2단계 |
| C-015 | Analyzer (`Debug.Log` 호출) | P-022 ⏳ 2단계 |
| C-020 | Analyzer (빈 Update, 문자열 애니메이터 접근) | P-022 ⏳ 2단계 |
| C-023 | Analyzer (안 쓰는 using) | P-022 ⏳ 2단계 |
