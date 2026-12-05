#!/usr/bin/env bash
# SessionStart hook 테스트. 실행: bash tests/test-session-start.sh
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/hooks/run-hook.cmd"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
VER="$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1], encoding="utf-8"))["version"])' "$ROOT/.claude-plugin/plugin.json")"
pass=0; fail=0

check() { # 이름, 조건 결과(0=성공)
  if [ "$2" -eq 0 ]; then echo "PASS $1"; pass=$((pass+1)); else echo "FAIL $1"; fail=$((fail+1)); fi
}
run_hook() { # 프로젝트 폴더 → stdout
  CLAUDE_PLUGIN_ROOT="$ROOT" CLAUDE_PROJECT_DIR="$1" bash "$HOOK" session-start
}
# Windows python은 print가 줄바꿈을 CRLF로 바꾸고 stdin을 cp949로 읽는다 → UTF-8 바이트로 직접 읽고 쓴다
# 글자 수는 유니코드 글자로 센다 (wc -c는 바이트, Git Bash의 wc -m은 로캘에 따라 바이트를 셀 수 있음)
char_count() { python3 -c 'import sys; print(len(sys.stdin.buffer.read().decode("utf-8")))'; }
# 예산은 설치 경로 기준: 본문 속 플러그인 경로($ROOT)를 설치 경로 길이로 바꿔 센다.
# 설치 경로 C:\Users\<이름>\.claude\plugins\cache\zoe-local\zoe-pipeline\<버전> → 이름 5자 · 버전 5자로 65자
# 인자 앞 x는 Git Bash가 /c/… 인자를 C:/…로 바꾸지 않게 하려는 것
INSTALL_LEN=65
inst_count() { python3 -c 'import sys; c=sys.stdin.buffer.read().decode("utf-8"); r=sys.argv[1][1:]; print(len(c)+c.count(r)*(int(sys.argv[2])-len(r)))' "x$ROOT" "$INSTALL_LEN"; }
# additionalContext 제한은 10,000자. 넘으면 파일 경로 + 앞 2,000자 미리보기만 들어간다 → 70%를 예산으로
BUDGET=7000
# 규칙 파일의 모든 ID(### X-NNN)가 주입 본문에 줄 머리로 정확히 한 번
ID_CHECK='
import re,sys
ctx=sys.stdin.buffer.read().decode("utf-8")
ids=[m for f in sys.argv[1:] for m in re.findall(r"^### ([A-Z]-\d{3}) ", open(f,encoding="utf-8").read(), re.M)]
bad=[i for i in ids if len(re.findall(r"^"+i+r" ", ctx, re.M))!=1]
if bad or len(ids)!=48: print("  ids=%d bad=%s" % (len(ids), bad)); sys.exit(1)
'
# "- X-: 경로" 줄 → 경로 목록. 존재 확인은 bash로 한다 (테스트의 ROOT는 /c/… 형식이라 Windows python이 못 찾음)
detail_paths() { local l; while IFS= read -r l; do [[ $l =~ ^-\ [A-Z]-:\ (.+)$ ]] && printf '%s\n' "${BASH_REMATCH[1]}"; done; }
paths_ok() { # stdin: 본문, $1: 기대 개수
  local p n=0 miss=0
  while IFS= read -r p; do n=$((n+1)); [ -f "$p" ] || { echo "  없음: $p"; miss=1; }; done < <(detail_paths)
  [ "$n" -eq "$1" ] || echo "  경로 ${n}개 (기대 $1)"
  [ "$n" -eq "$1" ] && [ "$miss" -eq 0 ]
}
ctx_of() { python3 -c 'import json,sys; d=json.loads(sys.stdin.buffer.read().decode("utf-8")); sys.stdout.buffer.write(d["hookSpecificOutput"]["additionalContext"].encode("utf-8"))'; }

# 0. run-hook.cmd는 ASCII만 (cmd가 LF 줄바꿈 + 멀티바이트 문자에서 줄을 잘못 자름, 0.2.1 버그)
! LC_ALL=C grep -qP '[^\x00-\x7F]' "$HOOK"; check "run-hook.cmd ASCII 전용" $?
! grep -q $'\r' "$HOOK"; check "run-hook.cmd CR 없음 (bash 쪽이 깨지지 않게)" $?

# 1. pipeline.json 없음 → 출력 없음
mkdir -p "$TMP/none"
out="$(run_hook "$TMP/none")"
[ -z "$out" ]; check "pipeline.json 없으면 출력 없음" $?

# 2. 정상 설정 → 유효한 JSON, 규칙 4개 파일 모두 포함, 경고 없음
mkdir -p "$TMP/ok/.claude"
printf '{\r\n  "pipeline": "%s",\r\n  "mode": "build",\r\n  "engine": "unity",\r\n  "commit": "on-request"\r\n}\r\n' "$VER" > "$TMP/ok/.claude/pipeline.json"
out="$(run_hook "$TMP/ok")"
ctx="$(printf '%s' "$out" | ctx_of)"; check "정상 설정: 유효한 JSON" $?
for id in "W-001" "W-012" "B-001" "C-003" "C-021" "A-003" "G-003"; do
  [[ $ctx == *$'\n'"$id "* ]]; check "정상 설정: $id 주입" $?
done
[[ $ctx == *$'\n'"W-001 MUST "*"예외: "* ]]; check "정상 설정: MUST는 규칙 전문 + 예외 줄" $?
[[ $ctx == *$'\n'"C-016 SHOULD 직렬화 노출 방식"$'\n'* ]]; check "정상 설정: SHOULD는 제목 한 줄 색인" $?
[[ $ctx != *"- 이유:"* && $ctx != *"- 강제:"* ]]; check "정상 설정: 이유·강제 칸 주입 안 함" $?
n="$(printf '%s' "$ctx" | inst_count)"
[ "$n" -le "$BUDGET" ]; check "정상 설정(build): 본문 ${n}자(설치 경로 기준) <= ${BUDGET}자" $?
printf '%s' "$ctx" | python3 -c "$ID_CHECK" "$ROOT"/rules/*.md; check "정상 설정: rules/*.md의 모든 규칙 ID가 한 번씩 (48개)" $?
printf '%s' "$ctx" | paths_ok 5; check "정상 설정: 상세 경로 5개가 실제 파일" $?
[[ $ctx == *"build — "* ]]; check "정상 설정: build 모드 문구" $?
[[ $ctx == *"쪽지시험은 사용자가 요청할 때만"* ]]; check "정상 설정: build 쪽지시험은 요청 시만" $?
[[ $ctx == *"요청할 때만 커밋"* ]]; check "정상 설정: on-request 커밋 문구" $?
[[ $ctx != *"## 경고"* ]]; check "정상 설정: 경고 없음" $?
[[ $ctx != *$'\r'* ]]; check "정상 설정: CR 제거됨" $?
[[ $ctx != *"출처:"* ]]; check "정상 설정: 주입 출력에 출처: 줄 없음" $?
grep -q "^- 출처:" "$ROOT/rules/common.md"; check "출처: 줄은 규칙 파일에 남아 있음" $?
notes_in_ctx() { # $1 본문, $2 기대 개수, $3… 규칙 파일. `출처:` 아닌 `>` 줄이 모두 본문에 있는가
  local c="$1" want="$2" f l n=0 miss=0; shift 2
  for f in "$@"; do
    while IFS= read -r l || [ -n "$l" ]; do
      l="${l%$'\r'}"
      case "$l" in "> 출처:"*) continue ;; "> "*) n=$((n+1)); [[ $c == *"${l#> }"* ]] || { echo "  없음: $l"; miss=1; } ;; esac
    done < "$f"
  done
  [ "$n" -eq "$want" ] || echo "  안내 줄 ${n}개 (기대 $want)"
  [ "$n" -eq "$want" ] && [ "$miss" -eq 0 ]
}
R="$ROOT/rules"
notes_in_ctx "$ctx" 8 "$R/common.md" "$R/bugs.md" "$R/unity-style.md" "$R/unity-assets.md" "$R/commit.md"; check "정상 설정: 파일 머리 안내 줄(출처 제외) 8개 주입" $?
src_hit=0
for spec in bugs.md:4 commit.md:4 unity-style.md:3; do
  l="$(sed -n "${spec#*:}p" "$R/${spec%%:*}")"; l="${l%$'\r'}"
  [[ $l == "> 출처:"* ]] || { echo "  ${spec}이 출처 줄이 아님: $l"; src_hit=1; }
  [[ $ctx != *"${l#> 출처: }"* ]] || { echo "  주입됨: $spec"; src_hit=1; }
done
[ "$src_hit" -eq 0 ]; check "정상 설정: 안내 출처 줄(bugs:4, commit:4, unity-style:3) 주입 안 함" $?
! grep -q "승인 필요" "$R"/*.md; check "rules/*.md에 초안 표시(승인 필요) 0개" $?
g003="$(printf '%s
' "$ctx" | grep '^G-003 ')"
[[ $g003 == *"한 줄 명령"* && $g003 == *"AI 서명 줄"*"넣지 않는다"* ]]; check "정상 설정: G-003에 한 줄 명령 · AI 서명 줄 넣지 않음" $?
[[ $g003 == *"작성자"*"user.email"*"프로젝트 CLAUDE.md"* ]]; check "정상 설정: G-003에 작성자 계정 확인" $?
[[ $ctx == *$'
'"W-001 MUST "*"설계 승인을 한 번에 묻는다"* ]]; check "정상 설정: W-001 질문+승인 한 번에" $?
[[ $ctx == *"- C- 파일 안내: 컴파일 확인(W-008)"*"script eval"* ]]; check "정상 설정: Unity 컴파일 확인 안내 주입" $?
! grep -qE 'script eval|recompile|if \(\$\?\)' "$R/common.md" "$R/commit.md"; check "common.md·commit.md에 Unity·셸 전용 내용 없음" $?
grep -q '^- 피드백(' "$ROOT/templates/spec.md"; check "templates/spec.md에 피드백( 줄" $?
[[ $ctx == *$'
'"W-014 MUST "* ]]; check "정상 설정: W-014 MUST 주입 (1.2.0 승격)" $?
[[ $ctx == *$'
'"W-015 SHOULD "* ]]; check "정상 설정: W-015 SHOULD 주입" $?
[ "$(grep -c '^### W-' "$R/common.md")" -eq 15 ]; check "common.md W 규칙 15개" $?
! grep -qE '렌더 텍스처|script eval|Artifact|아티팩트' "$R/common.md"; check "common.md에 Unity·도구 이름 없음 (W-014·W-015)" $?
awk '/^### W-015 /,/^- 출처/' "$R/common.md" | grep -qF 'learn 모드는 페이지를 만들되 설계안·답은 넣지 않는다'; check "W-015에 learn 모드 설계안 넣지 않음" $?
[[ $ctx == *"- A- 파일 안내: 미리보기(W-014)"* ]]; check "정상 설정: Unity 미리보기 안내 주입" $?
grep -q '^보는 페이지:' "$ROOT/templates/design.md"; check "templates/design.md에 보는 페이지: 줄" $?
# 1.1.1 게이트 점검: SHOULD는 제목만 주입되므로 W-014·W-015를 언제 할지는 W-001 본문(MUST)에 있어야 한다
w001="$(printf '%s\n' "$ctx" | grep '^W-001 ')"
[[ $w001 == *"묻기 전에"*"W-014 미리보기"*"대안 2개 이상"*"수정 파일 3개 이상"*"설계 2차 이상"*"W-015 설명 페이지"* ]]; check "정상 설정: W-001에 W-014·W-015 게이트 전 점검 + W-015 조건" $?
[[ $w001 == *"보는 페이지:"*"그 사실을 적는다"* ]]; check "정상 설정: W-001에 도구 없으면 보는 페이지: 칸에 기록" $?
[[ $w001 == *"게이트 답이 낸 대안과 다르면"*"구현 전에 spec · design을 답대로 고친다"* ]]; check "정상 설정: W-001에 게이트 답이 다르면 spec부터" $?
[[ $g003 == *"커밋 명령 뒤에 기록 파일"*"한 줄 더"* ]]; check "정상 설정: G-003에 커밋 명령 뒤 기록 파일은 한 줄 더" $?
awk '/^## 수정 파일/,/^## 승인/' "$ROOT/templates/design.md" | grep -qF '목록을 닫기 전에 확인: 상속·변형 데이터를 덮어쓰는가 / 공용 함수의 시그니처·반환값을 바꾸는가 / 새 에셋(소리·이펙트)을 등록하는가'; check "templates/design.md 수정 파일 칸에 체크 줄" $?
[[ $ctx == *"- A- 파일 안내: 미리보기(W-014)"*"1/60초 간격"* ]]; check "정상 설정: Unity 미리보기 안내에 1/60초 표" $?
! grep -qE 'script eval|report\.md|Artifact|아티팩트' "$R/common.md" "$R/commit.md"; check "common.md·commit.md 엔진·도구·파일 이름 없음 (1.1.1, W-007 예외 줄의 프리팹은 제외)" $?
sev="$(grep -h '^- 심각도:' "$R"/*.md | sort | uniq -c | tr -s ' ' | tr '\n' ';')"
[ "$sev" = " 16 - 심각도: MUST; 6 - 심각도: NIT; 26 - 심각도: SHOULD;" ] || { echo "  $sev"; false; }; check "심각도 개수 MUST 16 · SHOULD 26 · NIT 6 (W-014 승격 +1/-1, C-024 +1)" $?
# 1.2.0 보여 주기: W-014 MUST 본문
w014="$(printf '%s
' "$ctx" | grep '^W-014 ')"
[[ $w014 == *"미리보기가 들어간 페이지"*"없이 게이트를 열지 않는다"* ]]; check "정상 설정: W-014에 미리보기 페이지 없이 게이트를 열지 않는다" $?
[[ $w014 == *"큰 그림"*"게임 안 맥락"*"비교 숫자"* ]]; check "정상 설정: W-014에 큰 그림 · 게임 안 맥락 · 비교 숫자" $?
[[ $w014 == *"대화에 다시 읽어 들이지 않는다"* ]]; check "정상 설정: W-014에 그림을 대화에 다시 읽지 않음 (1-3 D)" $?
[[ $w001 == *"W-015 설명 페이지(설명 스킬로 만든다"* && $w001 != *"eli5"* ]]; check "정상 설정: W-001 게이트에 설명 스킬 페이지, 스킬 이름 없음 (1.2.1)" $?
awk '/^### W-015 /,/^- 출처/' "$R/common.md" | grep -qF '리뷰 결과로 갱신'; check "W-015: 기능 끝에 리뷰 결과로 갱신" $?
# 1.2.0 느림·토큰 (1-3)
w013="$(printf '%s
' "$ctx" | grep '^W-013 ')"
[[ $w013 == *"기능 끝에 한 번 + 큰 회차"*"작은 회차는 그 회차 diff 범위만"* ]]; check "정상 설정: W-013 reviewer는 기능 끝 + 큰 회차만 (B)" $?
[[ $w013 == *"새 세션"* ]]; check "정상 설정: W-013 회고 보고서는 새 세션 (C)" $?
[[ $w013 == *"tools/session-stats.py"*"직접 읽지 않음"* ]]; check "정상 설정: W-013 토큰 칸은 session-stats 출력 (E)" $?
[[ $ctx == *"- A- 파일 안내: Unity 명령 대기"*"60초"*"에디터 상태"* ]]; check "정상 설정: Unity 명령 60초 넘으면 에디터 상태 묻기 (A)" $?
[[ $ctx == *"- 플러그인 폴더: $ROOT/ "*"tools/"* ]] && [ -f "$ROOT/tools/session-stats.py" ]; check "정상 설정: 플러그인 폴더(templates·guides·tools) 주입, session-stats.py 있음" $?
grep -q '^model: inherit$' "$ROOT/agents/reviewer.md" && grep -qF '짧은 리뷰' "$ROOT/agents/reviewer.md"; check "reviewer: model 한 줄 · 짧은 리뷰 (B)" $?
grep -qF 'session-stats.py' "$ROOT/templates/review.md"; check "templates/review.md 토큰 칸에 session-stats (E)" $?
# 1.2.1 설명 스킬은 외부 eli5 (자체 스킬 삭제) · 넘기는 주제는 템플릿
[ ! -e "$ROOT/skills/eli5" ]; check "eli5: 자체 스킬 폴더 없음 (1.2.1)" $?
[[ $ctx != *"zoe-pipeline:eli5"* ]] && ! grep -rqF 'zoe-pipeline:eli5' "$R" "$ROOT/templates" "$ROOT/agents" "$ROOT/skills" "$ROOT/.claude-plugin"; check "eli5: 주입 본문 · 규칙 · 템플릿 · 매니페스트에 zoe-pipeline:eli5 없음" $?
! grep -q 'eli5' "$R/common.md"; check "eli5: common.md에 스킬 이름 없음" $?
TOP="$ROOT/templates/explain-topic.md"
[ -f "$TOP" ] && grep -qF 'templates/explain-topic.md' "$R/common.md"; check "주제 템플릿 있음, W-015가 가리킴" $?
[ "$(grep -c '^읽는 것: Docs/features/<기능>/의 ' "$TOP")" -eq 2 ] && [ "$(grep -c '세션 기록은 읽지 않는다' "$TOP")" -eq 2 ]; check "주제 템플릿: 게이트용 · 기능 끝용 모두 읽는 범위는 기능 폴더뿐" $?
grep -qF '이해하고 판단해야 하는 것만' "$TOP"; check "주제 템플릿: 이해·판단해야 하는 것만" $?
grep -qF '지금 내가 할 일' "$TOP" && grep -qF '가로 스크롤 없음' "$TOP" && grep -qF '6열 이하' "$TOP" && grep -qF '코드 블록 없음' "$TOP" && grep -qF '그림 먼저' "$TOP"; check "주제 템플릿: 맨 위 할 일 · 보기 기준" $?
[ "$(grep -c 'Docs/features/<기능>/eli5/index.html' "$TOP")" -ge 2 ] && grep -qF '아티팩트로도 올린다' "$TOP"; check "주제 템플릿: 저장 위치 eli5/ · 아티팩트도" $?
grep -qF 'eli5@claude-community' "$ROOT/README.md" && grep -qF '/eli5:eli5' "$ROOT/README.md"; check "README: 설명 스킬 설치 방법 · 부르는 이름" $?
# 1.2.1 작은 변경 가볍게
[[ $w001 == *"수정 파일 4개 이하 · 새 에셋 없음이면 생략"*"W-014는 생략 없음"* ]]; check "정상 설정: W-001에 설명 페이지 생략 조건 · W-014는 예외 아님" $?
[[ $w001 == *"승격 기준(새 파일, 공개 시그니처, SO·세이브 구조, 플레이 감각, 수정 파일 4개 이상)"* ]]; check "정상 설정: W-001 승격 기준 그대로" $?
awk '/^## 수정 파일/,/^## 승인/' "$ROOT/templates/design.md" | grep -qF '반환값 · 매개변수의 뜻을 바꾸는가 → 선언(인터페이스 · abstract) · 구현 · 주석을 함께 목록에'; check "templates/design.md: 반환값 · 매개변수 뜻 변경 체크" $?
UC="$ROOT/guides/unity-cli.md"
[ -f "$UC" ] && grep -qF 'console get -- --since <커서> --level error' "$UC" && grep -qF 'console clear' "$UC" && grep -qF 'console status' "$UC"; check "guides/unity-cli.md: 커서 저장 → 컴파일 → 에러만 조회" $?
[[ $ctx != *"unity-cli"* && $ctx != *"console get"* ]]; check "정상 설정: CLI 콘솔 가이드는 주입 안 함" $?
grep -q '^### C-024 ' "$R/unity-style.md" && ! grep -q '중첩 타입' "$R/common.md"; check "C-024 중첩 타입은 unity-style.md에만" $?
awk '/^### C-003 /,/^- 예외/' "$R/unity-style.md" | grep -qF 'C-024'; check "C-003이 C-024를 가리킴 (중첩 허용 문구 없음)" $?
LAY="$ROOT/templates/unity-layout.md"
[ -f "$LAY" ] && ! grep -qiE 'Archer|Berserker|Lancer|Mage|Monk|Golem|Goblin|Dungeon_Mine|Field_Forest|Village|kenney|Suntail|BroAudio|MagicaCloth' "$LAY"; check "unity-layout.md 있음, RPG 고유 이름 없음" $?
grep -qF 'unity-layout.md' "$ROOT/skills/init/SKILL.md"; check "init이 unity-layout.md를 제안" $?
# session-stats: 예제 JSONL에서 표를 낸다
st="$(python3 "$ROOT/tools/session-stats.py" "$ROOT/tests/fixtures/session-small.jsonl")"
[[ $st == *"| 작업 시간 | 1분 15초 |"* && $st == *"| 1 | 30초 | Bash | unity command script recompile |"* && $st == *"이미지 1장"* && $st == *"zoe-pipeline:reviewer"* ]]; check "session-stats: 예제 JSONL 표 (작업 시간 · 도구 상위 · 이미지 · 서브에이전트)" $?

# 3. 버전 불일치 + 모르는 mode → 경고, learn으로 대체
mkdir -p "$TMP/old/.claude"
printf '{ "pipeline": "0.0.9", "mode": "turbo", "engine": "unity" }' > "$TMP/old/.claude/pipeline.json"
ctx="$(run_hook "$TMP/old" | ctx_of)"
[[ $ctx == *"버전 불일치"*"0.0.9"* ]]; check "버전 불일치 경고" $?
[[ $ctx == *"/zoe-pipeline:update"* ]]; check "버전 불일치: update 안내" $?
[[ $ctx == *"turbo"* && $ctx == *"learn — "* ]]; check "모르는 mode → learn" $?
[[ $ctx == *"커밋 금지"* ]]; check "commit 키 없음 → never" $?
n="$(printf '%s' "$ctx" | inst_count)"
[ "$n" -le "$BUDGET" ]; check "learn + 경고: 본문 ${n}자(설치 경로 기준) <= ${BUDGET}자" $?
grep -q '"commit": "never"' "$ROOT/templates/pipeline.json"; check "템플릿 commit 기본값 never" $?
grep -qF '| `commit` | `never`, `on-request` | `never` |' "$ROOT/skills/init/SKILL.md"; check "init commit 기본값 never" $?

# 4. 모르는 엔진 → common/commit만, 엔진 규칙 없음
mkdir -p "$TMP/unreal/.claude"
printf '{ "pipeline": "%s", "engine": "unreal", "commit": "never" }' "$VER" > "$TMP/unreal/.claude/pipeline.json"
ctx="$(run_hook "$TMP/unreal" | ctx_of)"
[[ $ctx == *$'\n'"W-001 "* && $ctx == *$'\n'"B-001 "* && $ctx == *$'\n'"G-001 "* && $ctx != *"C-003"* && $ctx != *"A-003"* ]]; check "unreal: 공통 규칙만" $?
printf '%s' "$ctx" | paths_ok 3; check "unreal: 상세 경로 3개(W·B·G)가 실제 파일" $?
[[ $ctx == *"커밋 금지"* ]]; check "unreal: never 커밋 문구" $?
notes_in_ctx "$ctx" 2 "$R/common.md" "$R/bugs.md" "$R/commit.md"; check "unreal: 공통 파일 안내 줄 2개 주입" $?
u_hit=0
for f in "$R"/unity-*.md; do
  while IFS= read -r l; do
    l="${l%$'\r'}"; case "$l" in "> 출처:"*) ;; "> "*) [[ $ctx != *"${l#> }"* ]] || { echo "  주입됨: $l"; u_hit=1; } ;; esac
  done < "$f"
done
[ "$u_hit" -eq 0 ]; check "unreal: unity-* 안내 줄 없음" $?
[[ $ctx != *"1/60"* ]]; check "unreal: 1/60 안내 없음" $?

# 5. 경로에 공백
mkdir -p "$TMP/my project/.claude"
cp "$TMP/ok/.claude/pipeline.json" "$TMP/my project/.claude/"
run_hook "$TMP/my project" | ctx_of >/dev/null; check "경로 공백" $?

# 6. /ingest 보고서는 저장소에 들어가지 않는다
ING="$ROOT/skills/ingest/SKILL.md"
grep -q '^disable-model-invocation: true$' "$ING"; check "ingest: 사용자 실행만" $?
grep -qF '~/.claude/zoe-pipeline/intake/' "$ING"; check "ingest: 홈 폴더 저장" $?
grep -qF 'rev-parse --is-inside-work-tree' "$ING"; check "ingest: git 저장소 안이면 저장 안 함" $?
grep -qx 'intake/' "$ROOT/.gitignore"; check ".gitignore에 intake/" $?
[ -z "$(git -C "$ROOT" ls-files | grep -i '^intake/\|/intake/')" ]; check "추적 파일에 intake/ 없음" $?

# 7. 리뷰 에이전트 — 작성 대화 없이 정해진 입력만, 파일은 고치지 않음, W-013과 연결
REV="$ROOT/agents/reviewer.md"
grep -q '^name: reviewer$' "$REV"; check "reviewer: 에이전트 이름" $?
[ "$(grep -cE '^[1-4]\. (프로젝트 루트 경로|diff 범위|기능 기록 폴더|규칙 파일 경로)' "$REV")" -eq 4 ]; check "reviewer: 입력 4가지" $?
grep -qF '파일을 고치거나 만들지 않는다' "$REV"; check "reviewer: 파일 안 고침" $?
awk '/^### W-013 /,/^- 출처/' "$ROOT/rules/common.md" | grep -qF 'zoe-pipeline:reviewer'; check "W-013에 reviewer" $?

# 8. 매니페스트 설명에 아직 없는 기능(CAPABILITIES ⏳)을 적지 않는다
! grep -E '"description".*(/fix|/feature|기계적 검증)' "$ROOT/.claude-plugin/plugin.json" >/dev/null; check "plugin.json 설명에 없는 기능 없음" $?

echo "---- $pass passed, $fail failed"
[ "$fail" -eq 0 ]
