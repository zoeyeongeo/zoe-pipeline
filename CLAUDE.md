# zoe-pipeline 개발 안내

이 저장소를 고치는 Claude Code가 매번 읽는다. 지시문(Claude 프로젝트에서 작성)이 spec이고, 이 파일은 지시문마다 반복되던 공통 원칙이다.
**지시문과 이 파일이 다르면 지시문이 이긴다** (그 버전만의 예외일 수 있다). 다르게 한 점은 보고에 적는다.

## 이 저장소는

- 플러그인 소스다. 플러그인 규칙(W- · C- · A- · B- · G-)은 게임 프로젝트용이고 **여기에는 적용하지 않는다** (설계 게이트 · spec/design/review 없음)
- 작업 위치는 `D:\zoe-pipeline`만. 마켓플레이스 clone · 플러그인 캐시에서 작업하지 않는다 (갱신 때 다시 받아져 커밋이 사라진다)

## 순서

테스트(`bash tests/test-session-start.sh`) → 지시문 대조 → 커밋 → push → 태그 push → `claude plugin marketplace update` → `claude plugin update`
- **push 전에 플러그인 갱신 금지**
- 커밋 · push는 사용자 확인 뒤

## 버전

- 버전 파일 4곳: `.claude-plugin/plugin.json` · `.claude-plugin/marketplace.json` · `templates/pipeline.json` · README
- push한 버전은 고치지 않고 패치 번호를 올린다. 플러그인 동작이 바뀌면 minor
- 태그는 주석 태그 `vX.Y.Z`

## 커밋

- 작성자 `zoeyeongeo <zoeyeongeo@gmail.com>`, AI 서명 줄(Co-Authored-By 등) 없음. 메시지는 영어
- 커밋 안내는 실행 가능한 한 줄 명령

## 규칙 · 주입

- 기존 규칙 ID · 심각도는 지시 없이 바꾸지 않는다
- 엔진 무관 파일(`rules/common.md` · `rules/bugs.md` · `rules/commit.md`)에 엔진 · 셸 · 도구 이름을 쓰지 않는다
- 주입 예산 7,000자 (learn + 경고, **설치 경로 기준**, 테스트가 센다). 넘으면 멈추고 보고. 보고에는 build · learn · learn + 경고의 전/후

## 사실 확인

엔진 · Claude Code · CLI 사실은 추측하지 않는다. 공식 문서 · `--help`로 확인하고 출처를 보고에 적는다.

## 기록

- intake(`/ingest` 보고서)는 저장소 · git 기록에 넣지 않는다
- 지시문 사본 · 설명 페이지는 `.local/`(git 무시)에: 지시문은 `.local/instructions/<지시문 파일 이름>`, 페이지는 `.local/explain/<버전>.html`
- 보고서 md는 사용자에게 주고 Claude 프로젝트에 보관한다. 저장소에 넣지 않는다

## 지시문 대조

작업이 끝나면 커밋 안내 전에 `instruction-check` 에이전트(`.claude/agents/instruction-check.md`, 이 저장소 전용)에 **지시문 경로와 diff 범위(직전 태그 ~ 작업 트리)만** 넘긴다. 작업 과정 설명은 넘기지 않는다.
- 결과 표를 보고서 `## 지시문 대조`에 그대로 붙인다
- **빠짐**이 있으면 커밋 안내 전에 채우거나, 못 채우는 이유를 "지시문과 다르게 한 것"에 적는다. 게이트는 아니다

## 설명 페이지

- 멈추고 물을 때: 고를 것을 쉬운 말로 (안마다 좋은 점 / 걸리는 점, 추천 첫 칸). 예/아니오 한 줄이면 생략
- 보고서를 쓴 뒤: "이번 버전 한눈에" 페이지. 바꾼 파일 3개 이하 **그리고** 주입 글자 수 변화 0이면 생략
- 주제 글은 `dev/explain-version.md`, 만드는 법은 `/eli5:eli5` (없으면 로컬 HTML 직접). md 보고서가 원본, 페이지는 보는 창

## 보고 기본형

지시문의 보고 장을 따른다. 없으면: 바꾼 파일 · 주입 글자 수 · 테스트 수(전/후) · 지시문 대조 표 · 지시문과 다르게 한 것 · 설치 뒤 확인 · 커밋 명령. 보고는 한국어.
