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
# 규칙 파일의 모든 ID(### X-NNN)가 주입 본문에 줄 머리로 정확히 한 번. 인자: 기대 개수, 규칙 파일…
ID_CHECK='
import re,sys
ctx=sys.stdin.buffer.read().decode("utf-8")
ids=[m for f in sys.argv[2:] for m in re.findall(r"^### ([A-Z]-\d{3}) ", open(f,encoding="utf-8").read(), re.M)]
bad=[i for i in ids if len(re.findall(r"^"+i+r" ", ctx, re.M))!=1]
if bad or len(ids)!=int(sys.argv[1]): print("  ids=%d bad=%s" % (len(ids), bad)); sys.exit(1)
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
printf '%s' "$ctx" | python3 -c "$ID_CHECK" 49 "$ROOT"/rules/{common,bugs,unity-style,unity-assets,commit}.md; check "정상 설정: unity 규칙 파일의 모든 규칙 ID가 한 번씩 (49개)" $?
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
notes_in_ctx "$ctx" 9 "$R/common.md" "$R/bugs.md" "$R/unity-style.md" "$R/unity-assets.md" "$R/commit.md"; check "정상 설정: 파일 머리 안내 줄(출처 제외) 9개 주입" $?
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
grep -q '^- 피드백(' "$ROOT/templates/work.md"; check "templates/work.md에 피드백( 줄" $?
[[ $ctx == *$'
'"W-014 MUST "* ]]; check "정상 설정: W-014 MUST 주입 (1.2.0 승격)" $?
[[ $ctx == *$'
'"W-015 SHOULD "* ]]; check "정상 설정: W-015 SHOULD 주입" $?
[ "$(grep -c '^### W-' "$R/common.md")" -eq 15 ]; check "common.md W 규칙 15개" $?
! grep -qE '렌더 텍스처|script eval|Artifact|아티팩트' "$R/common.md"; check "common.md에 Unity·도구 이름 없음 (W-014·W-015)" $?
awk '/^### W-015 /,/^- 출처/' "$R/common.md" | grep -qF 'learn 모드는 페이지를 만들되 설계안·답은 넣지 않는다'; check "W-015에 learn 모드 설계안 넣지 않음" $?
[[ $ctx == *"- A- 파일 안내: 미리보기(W-014)"* ]]; check "정상 설정: Unity 미리보기 안내 주입" $?
grep -q '^보는 페이지:' "$ROOT/templates/feature.md"; check "templates/feature.md에 보는 페이지: 줄" $?
# 1.1.1 게이트 점검: SHOULD는 제목만 주입되므로 W-014·W-015를 언제 할지는 W-001 본문(MUST)에 있어야 한다
w001="$(printf '%s\n' "$ctx" | grep '^W-001 ')"
[[ $w001 == *"묻기 전에"*"W-014 미리보기"*"대안 2개 이상"*"수정 파일 3개 이상"*"설계 2차 이상"*"W-015 설명 페이지"* ]]; check "정상 설정: W-001에 W-014·W-015 게이트 전 점검 + W-015 조건" $?
[[ $w001 == *"보는 페이지:"*"그 사실을 적는다"* ]]; check "정상 설정: W-001에 도구 없으면 보는 페이지: 칸에 기록" $?
[[ $w001 == *"게이트 답이 낸 대안과 다르면"*"구현 전에 기록을 답대로 고친다"* ]]; check "정상 설정: W-001에 게이트 답이 다르면 기록부터" $?
[[ $g003 == *"커밋 명령 뒤에 기록 파일"*"한 줄 더"* ]]; check "정상 설정: G-003에 커밋 명령 뒤 기록 파일은 한 줄 더" $?
awk '/^## 수정 파일/,/^## 지적/' "$ROOT/templates/feature.md" | grep -qF '목록을 닫기 전에 확인: 상속·변형 데이터를 덮어쓰는가 / 공용 함수의 시그니처·반환값을 바꾸는가 / 새 에셋(소리·이펙트)을 등록하는가'; check "templates/feature.md 수정 파일 칸에 체크 줄" $?
[[ $ctx == *"- A- 파일 안내: 미리보기(W-014)"*"1/60초 간격"* ]]; check "정상 설정: Unity 미리보기 안내에 1/60초 표" $?
! grep -qE 'script eval|report\.md|Artifact|아티팩트' "$R/common.md" "$R/commit.md"; check "common.md·commit.md 엔진·도구·파일 이름 없음 (1.1.1, W-007 예외 줄의 프리팹은 제외)" $?
sev="$(grep -h '^- 심각도:' "$R"/*.md | sort | uniq -c | tr -s ' ' | tr '\n' ';')"
[ "$sev" = " 17 - 심각도: MUST; 6 - 심각도: NIT; 28 - 심각도: SHOULD;" ] || { echo "  $sev"; false; }; check "심각도 개수 MUST 17 · SHOULD 28 · NIT 6 (W-014 승격 +1/-1, C-024 +1, B-003 +1, 1.6.0 C-025 · C-026 +1 · +1)" $?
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
grep -qF 'session-stats.py' "$ROOT/templates/feature.md"; check "templates/feature.md 토큰 칸에 session-stats (E)" $?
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
awk '/^## 수정 파일/,/^## 지적/' "$ROOT/templates/feature.md" | grep -qF '반환값 · 매개변수의 뜻을 바꾸는가 → 선언(인터페이스 · abstract) · 구현 · 주석을 함께 목록에'; check "templates/feature.md: 반환값 · 매개변수 뜻 변경 체크" $?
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
grep -qF '| `commit` | `never`, `on-request`, `steps` | `never` |' "$ROOT/skills/init/SKILL.md"; check "init commit 기본값 never" $?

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

# 9. 1.3.0 첫 강제 hook: 설계 게이트 전 `보는 페이지:` 칸 (A)
GATE_HJ="$ROOT/hooks/hooks.json"
python3 -c '
import json,sys
h=json.load(open(sys.argv[1],encoding="utf-8"))["hooks"]["PreToolUse"]
assert len(h)==1 and h[0]["matcher"]=="AskUserQuestion"
c=h[0]["hooks"][0]; assert c["type"]=="command" and c["command"].endswith("run-hook.cmd\" design-gate")
' "$GATE_HJ"; check "design-gate: PreToolUse · AskUserQuestion · command 훅" $?
! LC_ALL=C grep -qP '[^\x00-\x7F]' "$GATE_HJ"; check "hooks.json ASCII 전용" $?
GP="$TMP/gate"; mkdir -p "$GP/.claude" "$GP/Docs/features/a"; printf '{}' > "$GP/.claude/pipeline.json"
gate() { # $1 design.md 내용 → 종료 코드, stderr는 $TMP/gate.err
  printf '%s' "$1" > "$GP/Docs/features/a/design.md"
  printf '{"tool_name":"AskUserQuestion","tool_input":{}}' | CLAUDE_PROJECT_DIR="$GP" bash "$HOOK" design-gate 2> "$TMP/gate.err" >/dev/null
}
design_with() { printf '# a\n보는 페이지: %s\n\n## 승인\n- [ ] 승인 (날짜: )\n' "$1"; }
tpl_page="$(grep '^보는 페이지:' "$ROOT/templates/feature.md")"
gate "$(printf '# a\n%s\n\n## 승인\n- [ ] 승인 (날짜: )\n' "$tpl_page")"; [ $? -eq 2 ]; check "design-gate: 템플릿 문구 그대로 → 막힘(2)" $?
grep -qF '`보는 페이지:` 칸을 채운 뒤 다시 물으세요: 링크 · 로컬 HTML 경로 · `해당 없음: <이유>`' "$TMP/gate.err" && [ "$(grep -c '' "$TMP/gate.err")" -eq 1 ]; check "design-gate: 막을 때 고칠 방법 한 줄 (stderr)" $?
for v in "" "해당 없음" "해당 없음: <이유>" "TBD"; do
  gate "$(design_with "$v")"; [ $? -eq 2 ]; check "design-gate: \"$v\" → 막힘" $?
done
gate "$(printf '# a\n\n## 승인\n- [ ] 승인 (날짜: )\n')"; [ $? -eq 2 ]; check "design-gate: 칸 줄 없음 → 막힘" $?
for v in "https://claude.ai/public/artifacts/x" "[설명](https://example.com/p)" "Docs/features/a/eli5/index.html" 'Docs\features\a\preview\index.HTM' "해당 없음: 숫자만 바꾸는 작은 변경" "해당 없음 - 눈으로 고를 것 없음"; do
  gate "$(design_with "$v")"; check "design-gate: \"$v\" → 통과" $?
done
gate "$(design_with "" | sed 's/- \[ \] 승인/- [x] 승인/')"; check "design-gate: 승인된 design.md → 통과" $?
gate "$(design_with "" | tr -d '\r' | sed 's/^- \[ \] 승인.*$//')"; check "design-gate: 승인 줄 없는 design.md → 통과" $?
rm -f "$GP/Docs/features/a/design.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GP" bash "$HOOK" design-gate; check "design-gate: design.md 없음 → 통과" $?
mkdir -p "$GP/Docs/features/b"; design_with "" > "$GP/Docs/features/a/design.md"; design_with "" > "$GP/Docs/features/b/design.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GP" bash "$HOOK" design-gate; check "design-gate: 진행 중 기능 둘 이상 → 통과" $?
rm -rf "$GP/Docs/features/b"; printf '# a\r\n보는 페이지: \r\n- [ ] 승인\r\n' > "$GP/Docs/features/a/design.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GP" bash "$HOOK" design-gate 2>/dev/null; [ $? -eq 2 ]; check "design-gate: CRLF design.md도 막힘" $?
printf '{}' | CLAUDE_PROJECT_DIR="$TMP/none" bash "$HOOK" design-gate; check "design-gate: pipeline.json 없는 프로젝트 → 통과" $?
mkdir -p "$TMP/my gate/.claude" "$TMP/my gate/Docs/features/x"; printf '{}' > "$TMP/my gate/.claude/pipeline.json"; design_with "" > "$TMP/my gate/Docs/features/x/design.md"
printf '{}' | CLAUDE_PROJECT_DIR="$TMP/my gate" bash "$HOOK" design-gate 2>/dev/null; [ $? -eq 2 ]; check "design-gate: 경로 공백에서도 동작" $?
grep -qF '`해당 없음: <이유>`' "$ROOT/templates/feature.md"; check "templates/feature.md 보는 페이지 칸에 해당 없음: <이유> 형식" $?

# 10. 1.3.0 B-003 · 구현 단계 순서 · 문서 주인 · 새 세션 (B · C · D · F)
ctx_ok="$(run_hook "$TMP/ok" | ctx_of)"
[[ $ctx_ok == *$'\n'"B-003 SHOULD 시도 흔적 되돌리기"$'\n'* ]]; check "B-003: SHOULD 제목 한 줄로 주입" $?
[ "$(grep -l '^### B-003 ' "$R"/*.md)" = "$R/bugs.md" ]; check "B-003: bugs.md에만" $?
awk '/^### B-003 /,/^- 출처/' "$R/bugs.md" | grep -qF '시연 회차가 2번 이상' && awk '/^### B-003 /,/^- 출처/' "$R/bugs.md" | grep -qF 'feature.md 결정 절에 적는다'; check "B-003: 본문 (시연 2회 이상 · feature.md 결정 절 기록)" $?
! grep -qE 'Unity|유니티|script eval|Artifact|아티팩트' "$R/bugs.md"; check "bugs.md 엔진 · 도구 이름 없음" $?
DES="$ROOT/templates/work.md"
awk '/^## 구현 단계/,/^## 완료 조건/' "$DES" > "$TMP/steps"
grep -qF '의존되는 것이 먼저 (타입 참조 · 상속 · 인터페이스 구현 · 호출)' "$TMP/steps" && grep -qF '"함께 바꿔야 컴파일" 표시' "$TMP/steps" && grep -qF '순환이면 같은 단계' "$TMP/steps" && grep -qF '에셋 작업은 그것이 필요해지는 코드 단계 뒤' "$TMP/steps"; check "templates/work.md 구현 단계 순서 네 줄" $?
grep -qF 'work.md 구현 단계와 같은 기준' "$ROOT/templates/assignment.md"; check "templates/assignment.md 과제 순서 기준" $?
[ "$(sed -n 2p "$ROOT/templates/feature.md")" = "문서 주인: 결정 절은 사람 검토 · 나머지는 AI 관리" ] && [ "$(sed -n 2p "$ROOT/templates/work.md")" = "문서 주인: AI 관리 · 커밋하지 않음" ]; check "feature · work 템플릿 머리에 문서 주인 줄 (1.4.0)" $?
grep -q '^## 문서 주인' "$LAY" && grep -qF '**사람 검토**' "$LAY" && grep -qF '**AI 관리**' "$LAY"; check "unity-layout.md 문서 주인 표" $?
[[ $(printf '%s\n' "$ctx_ok" | grep '^W-013 ') == *"회고 보고서와 다음 기능은 새 세션에서"* ]]; check "W-013: 다음 기능은 새 세션 안내 (F)" $?
grep -qF '다음 기능은 새 세션에서' "$ROOT/skills/init/SKILL.md" && grep -qF '다음 기능은 새 세션에서' "$ROOT/README.md"; check "init · README: 다음 기능은 새 세션 안내" $?
grep -qF '순서도부터' "$ROOT/guides/debugging.md" && grep -qF 'FORMAL_VERIFY.md' "$ROOT/guides/debugging.md"; check "guides/debugging.md: 순서가 꼬이는 버그는 순서도 → FORMAL_VERIFY (G)" $?

# 11. 1.3.0 Unity YAML 읽기 도구 (H)
UY="$ROOT/tools/unity-yaml.py"; FX="$ROOT/tests/fixtures/unity"
uy() { python3 "$UY" "$@"; }
o="$(uy clip "$FX/Assets/Attack.anim")"
[[ $o == *"| 0.25 | 7.5 | CueTrigger | 1 | 0 |"* && $o == *"| 0.55 | 16.5 | HitTrigger | 0 | 1.5 | heavy |"* && $o == *"30 fps"* ]]; check "unity-yaml clip: 이벤트 시각 · 함수 · Int · Float · String" $?
o="$(uy clip "$FX/Assets/Model.fbx.meta")"
[[ $o == *"Swing"* && $o == *"| 0.5 | 20 | HitTrigger | 2 |"* ]]; check "unity-yaml clip: 모델 가져오기 설정 클립 (정규화 시각 → 프레임)" $?
o="$(uy tree "$FX/Assets/Base.prefab" --component mover)"
[[ $o == *"- Root [Transform, Mover]"*"  - Hand (꺼짐) [Transform]"* ]]; check "unity-yaml tree: 계층 · 컴포넌트 · 스크립트 이름" $?
[[ $o == *"| speed | 2.5 |"* && $o == *"| hand | → Hand (Transform) |"* && $o == *"| clip | → Assets/Attack.anim |"* ]]; check "unity-yaml tree --component: 직렬화 필드 값 · 참조 풀기" $?
o="$(uy tree "$FX/Assets/Variant.prefab")"
[[ $o == *"Variant 원본 Assets/Base.prefab"* && $o == *"| Root | Mover | speed | 4 |"* && $o == *"| Root | GameObject | m_Name | Root_Big |"* && $o != *"컴포넌트 제거"* ]]; check "unity-yaml tree: Variant는 덮어쓴 값만 따로" $?
o="$(uy refs "$FX/Assets/Base.prefab")"
[[ $o == *"bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb1 → Assets/Base.prefab — 참조하는 파일 1개"* && $o == *"| Assets/Variant.prefab | 3 |"* ]]; check "unity-yaml refs: 경로 → GUID · 참조하는 파일" $?
o="$(uy refs aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa1 --project "$FX")"
[[ $o == *"→ Assets/Attack.anim"* && $o == *"| Assets/Base.prefab | 1 |"* ]]; check "unity-yaml refs: GUID → 경로" $?
o="$(uy tree "$FX/Assets/Base.prefab" --component mover --limit 2)"
[[ $o == *"… 3개 더"* ]]; check "unity-yaml: --limit 넘으면 N개 더" $?
o="$(uy 2>&1)"; [[ $o == *"clip"*"tree"*"refs"* ]]; check "unity-yaml: 인자 없으면 사용법" $?
! grep -qE "open\([^)]*['\"][wa]|\.write\(|os\.(remove|rename|replace|unlink)|shutil" "$UY"; check "unity-yaml: 파일 쓰기 · 편집 명령 없음" $?
! uy edit "$FX/Assets/Base.prefab" >/dev/null 2>&1; check "unity-yaml: edit 같은 하위 명령 없음" $?
[[ $ctx_ok == *"- A- 파일 안내: YAML(클립 · 프리팹 · 씬)은 통째로 읽지 말고 tools/unity-yaml.py로"* ]]; check "정상 설정: Unity 안내 줄에 YAML 도구" $?
[[ $(run_hook "$TMP/unreal" | ctx_of) != *"unity-yaml"* ]]; check "unreal: YAML 도구 안내 없음" $?

# 12. 1.3.0 UI Toolkit 템플릿 · 도메인 규칙 파일 (I)
UT="$ROOT/templates/ui-toolkit.md"
[ -f "$UT" ] && grep -qF 'project://database/Assets/' "$UT" && grep -qF '팔레트' "$UT" && grep -qF 'btn btn--primary' "$UT" && grep -qF 'ViewModel' "$UT" && grep -qF '상수' "$UT"; check "ui-toolkit.md: 절대 경로 · 토큰 2단계 · 컴포넌트 클래스 · 역할 분리 · 이름 상수" $?
grep -qF '빈 목록 ↔ 가득 찬 목록' "$UT" && grep -qF '가장 짧은 문구 ↔ 가장 긴 문구' "$UT" && grep -qF '켜기 ↔ 끄기' "$UT" && grep -qF '버튼 상태' "$UT"; check "ui-toolkit.md: 극단 상태 검증 목록" $?
grep -qF 'W-014' "$UT" && grep -qF '버전 확인' "$UT"; check "ui-toolkit.md: 목업 → UXML(W-014) · 버전 확인 표시" $?
bad_path="$(grep -o 'Assets/[^` )<>]*' "$UT" | grep -v '^Assets/\.\.\.' | while read -r a; do grep -F "$a" "$UT" | grep -qE '<예: [^>]*'"${a//./\\.}" || echo "$a"; done)"
[ -z "$bad_path" ] || echo "  $bad_path"; [ -z "$bad_path" ]; check "ui-toolkit.md: 구체 경로는 채울 칸 예시뿐 (프로젝트 고유 경로 없음)" $?
grep -q '^| 팝업 · 모달 처리 방식 | `<[^>]*>` |$' "$UT"; check "ui-toolkit.md: 팝업 라이브러리는 채울 칸" $?
! grep -qiE 'Archer|Berserker|Golem|Goblin|Suntail|BroAudio|MagicaCloth|King|Dungeon' "$UT" "$LAY"; check "ui-toolkit.md · unity-layout.md: 프로젝트 고유 이름 없음" $?
grep -q '^## 도메인 규칙 파일' "$LAY" && grep -qF '만들기 전에 참조' "$LAY" && grep -qF 'Variant' "$LAY"; check "unity-layout.md: 도메인 규칙 파일 자리 · Variant 예시" $?
grep -qF 'templates/ui-toolkit.md' "$ROOT/skills/init/SKILL.md" && grep -qF '제안만' "$ROOT/skills/init/SKILL.md"; check "init: UI Toolkit 템플릿 제안 (강제 아님)" $?
[[ $ctx_ok != *"ui-toolkit"* ]]; check "정상 설정: UI Toolkit 템플릿은 주입 안 함" $?

# 13. 1.3.1 저장소 개발 안내 (플러그인 동작 변화 없음)
DEV_MD="$ROOT/CLAUDE.md"
[ -f "$DEV_MD" ] && [ "$(grep -c '' "$DEV_MD")" -le 60 ]; check "CLAUDE.md: 저장소 루트에 있음, 60줄 이내" $?
grep -qF 'D:\zoe-pipeline' "$DEV_MD" && grep -qF 'zoeyeongeo <zoeyeongeo@gmail.com>' "$DEV_MD" && grep -qF '7,000자' "$DEV_MD" && grep -qF '설치 경로 기준' "$DEV_MD"; check "CLAUDE.md: 작업 위치 · 작성자 · 7,000자 예산(설치 경로 기준)" $?
grep -qF 'plugin.json' "$DEV_MD" && grep -qF 'marketplace.json' "$DEV_MD" && grep -qF 'templates/pipeline.json' "$DEV_MD" && grep -qF '4곳' "$DEV_MD"; check "CLAUDE.md: 버전 파일 4곳" $?
grep -qF '여기에는 적용하지 않는다' "$DEV_MD" && grep -qF 'instruction-check' "$DEV_MD" && grep -qF '지시문이 이긴다' "$DEV_MD"; check "CLAUDE.md: 규칙 적용 안 함 · 지시문 대조 · 지시문이 이긴다" $?
grep -qF 'push 전에 플러그인 갱신 금지' "$DEV_MD"; check "CLAUDE.md: push 전에 플러그인 갱신 금지" $?
PRIV_CHECK='
import re,sys
t=open(sys.argv[1],encoding="utf-8").read()
paths=sorted(set(p for p in re.findall(r"[A-Za-z]:[\\/][^\s`)]*",t) if p!="D:"+chr(92)+"zoe-pipeline"))
names=re.findall(r"(?i)russi|kim-jinho|Users[\\/]|RPG|포트폴리오|portfolio|UnityGame",t)
if paths or names: print("  ",paths,names); sys.exit(1)
'
python3 -c "$PRIV_CHECK" "$DEV_MD"; check "CLAUDE.md: D:\zoe-pipeline 밖 개인 경로 · 계정 이름 · 게임 프로젝트 이름 없음" $?
IC="$ROOT/.claude/agents/instruction-check.md"
[ -f "$IC" ] && grep -q '^name: instruction-check$' "$IC" && grep -q '^model: inherit$' "$IC"; check "instruction-check: 저장소 .claude/agents/에 있음, model inherit" $?
[ "$(grep -cE '^[12]\. (지시문 파일 경로|diff 범위)' "$IC")" -eq 2 ]; check "instruction-check: 받는 것 두 개 (지시문 경로 · diff 범위)" $?
grep -qF '**반영됨**' "$IC" && grep -qF '**다르게 함**' "$IC" && grep -qF '**빠짐**' "$IC" && grep -qF '**확인 필요**' "$IC"; check "instruction-check: 결과 네 종류" $?
grep -qF '파일을 고치거나 만들지 않는다' "$IC" && grep -qF '읽기 전용 git 명령' "$IC" && ! grep -qE '^tools:.*(Write|Edit)' "$IC"; check "instruction-check: 파일 쓰기 없음 · git 읽기만" $?
[ ! -e "$ROOT/agents/instruction-check.md" ] && [ "$(ls "$ROOT/agents")" = "reviewer.md" ]; check "instruction-check: 플러그인 agents/에는 없음 (reviewer만)" $?
EV="$ROOT/dev/explain-version.md"
[ -f "$EV" ] && grep -qF '지금 내가 할 일' "$EV" && grep -qF '바꾼 파일 3개 이하 **그리고** 주입 글자 수 변화 0' "$EV"; check "dev/explain-version.md: 지금 내가 할 일 · 생략 조건" $?
grep -qF '가로 스크롤 없음' "$EV" && grep -qF '6열 이하' "$EV" && grep -qF '코드 블록 없음' "$EV" && grep -qF '그림 먼저' "$EV" && grep -qF '.local\explain\' "$EV"; check "dev/explain-version.md: 보기 기준 · 저장 위치 .local/explain" $?
grep -qx '.local/' "$ROOT/.gitignore" && [ -z "$(git -C "$ROOT" ls-files | grep '^\.local/')" ]; check ".gitignore에 .local/, 추적 파일에 없음" $?
DEV_LEAK='
import re,sys
ctx=sys.stdin.buffer.read().decode("utf-8")
bad=[]
for f in sys.argv[1:]:
    for l in open(f,encoding="utf-8").read().splitlines():
        s=re.sub(r"^([-#>|*\d.\s]+)","",l).strip()
        if len(s)>=15 and s in ctx: bad.append(s[:40])
if bad: print("  주입됨:",bad); sys.exit(1)
'
for c in ok old unreal; do run_hook "$TMP/$c" | ctx_of; printf '\n'; done | python3 -c "$DEV_LEAK" "$DEV_MD" "$IC" "$EV"; check "CLAUDE.md · dev/ · .claude/agents/ 글이 주입 본문에 없음" $?
mkdir -p "$TMP/learn/.claude"
printf '{ "pipeline": "%s", "mode": "learn", "engine": "unity" }' "$VER" > "$TMP/learn/.claude/pipeline.json"
nb="$(run_hook "$TMP/ok" | ctx_of | inst_count)"; nl="$(run_hook "$TMP/learn" | ctx_of | inst_count)"; nw="$(run_hook "$TMP/old" | ctx_of | inst_count)"
[ "$nb" -le 6372 ] && [ "$nl" -le 6793 ] && [ "$nw" -le 6991 ] || echo "  build $nb · learn $nl · learn + 경고 $nw"; [ "$nb" -le 6372 ] && [ "$nl" -le 6793 ] && [ "$nw" -le 6991 ]; check "주입 글자 수 1.3.1 이하 (build $nb ≤ 6,372 · learn $nl ≤ 6,793 · learn + 경고 $nw ≤ 6,991)" $?

# 14. 1.4.0 기능 기록 나누기 · 참고 칸 · 단계 커밋
FT="$ROOT/templates/feature.md"; WT="$ROOT/templates/work.md"
hk_ok=0
for k in "상태:" "- [ ] 승인" "보는 페이지:" "참고 감각:" "참고 구현:" "브랜치:" "플러그인:" "모드:" "모델:" "토큰:" "리뷰:"; do
  awk '/^## /{exit} {print}' "$FT" | grep -q "^${k//[/\\[}" || { echo "  머리 줄 없음: $k"; hk_ok=1; }
done
[ "$hk_ok" -eq 0 ]; check "feature.md: 머리 키 줄 전부 (첫 ## 앞)" $?
[ "$(grep -cE '^## (결정|수정 파일|지적|learn)$' "$FT")" -eq 4 ] && grep -qF '10줄 이내' "$FT"; check "feature.md: 묶음(머리 + 결정 · 수정 파일 · 지적 · learn) · 결정 10줄 안내" $?
grep -q '^| # | 심각도 | 규칙 ID | 파일:줄 | 작성자 | 처리 |$' "$FT" && ! grep -q '고치는 법 |' "$FT"; check "feature.md: 지적 표에 설명 열 없음" $?
grep -qF '`해당 없음`' "$FT"; check "feature.md: 해당 없는 묶음은 해당 없음 한 단어" $?
w_ok=0
for h in "## 목표" "## 동작" "## 게임 감각" "## 예외 상황" "## 완료 조건" "## 가정 목록" "## 질문" "## 설계안" "## 구현 단계" "## 참고" "### 감각" "### 구현"; do
  grep -q "^$h" "$WT" || { echo "  없음: $h"; w_ok=1; }
done
grep -q '^- 피드백(' "$WT" && grep -qF '증명 / 시연 / 측정' "$WT" || w_ok=1
[ "$w_ok" -eq 0 ]; check "work.md: 옮긴 항목 전부 + 참고 절" $?
awk '/^## 참고/,/^## 문제/' "$WT" > "$TMP/ref"
grep -qF '⓪ 사용자가 말한 자료 ① `references.code`의 내 참고 프로젝트 ② 엔진 공식 문서' "$TMP/ref" && grep -qF '③ 공개된 게임 · 오픈소스 코드' "$TMP/ref"; check "work.md 참고: 구현 찾는 순서 ⓪①②③" $?
grep -qF '`기억` / `검색(링크)` / `사용자 자료` / `프로젝트 경로`' "$TMP/ref" && grep -qF '"모름"' "$TMP/ref" && grep -qF '라이선스' "$TMP/ref" && grep -qF '공식 문서가 공개 코드보다 우선' "$TMP/ref" && grep -qF '6번 안쪽' "$TMP/ref" && grep -qF 'E4' "$TMP/ref" && grep -qF '"다른 게임 참고해서"' "$TMP/ref"; check "work.md 참고: 출처 · 모름 · 라이선스 · 공식 문서 우선 · 검색 상한 · E4 · 시연 뒤 추가" $?
grep -qF '**사용자가 말한 것**' "$TMP/ref" && grep -qF '`references` (`games` · `code`)' "$TMP/ref" && grep -qF '이 기능에 맞춰 AI가 고른 것' "$TMP/ref" && grep -qF '"`references`에 넣을까요?"' "$TMP/ref"; check "work.md 참고: 우선순위 1 · 2 · 3 + references에 넣을까요? 묻기" $?
[ "$(sed -n 2p "$WT")" = "문서 주인: AI 관리 · 커밋하지 않음" ]; check "work.md: 커밋 안 함 주인 줄" $?
[ ! -e "$ROOT/templates/spec.md" ] && [ ! -e "$ROOT/templates/design.md" ] && [ ! -e "$ROOT/templates/review.md" ]; check "옛 템플릿 셋(spec · design · review) 없음" $?
! grep -rniE '아주르|세키로|sekiro|blade_bot|RPG_2025|DobakYongsa' "$ROOT/rules" "$ROOT/hooks" "$ROOT/templates" "$ROOT/tools" "$ROOT/agents" "$ROOT/skills"; check "고정 참고 대상 없음 (규칙 · 훅 · 템플릿 · 도구에 특정 게임 · 저장소 이름 없음)" $?
grep -qF '<게임 이름>' "$FT" && grep -qF '<게임 이름>' "$WT"; check "템플릿 참고 예시는 자리 표시" $?
python3 -c '
import json,sys
d=json.load(open(sys.argv[1],encoding="utf-8"))
assert d["commit"]=="never" and d["references"]=={"games":[],"code":[]}
' "$ROOT/templates/pipeline.json"; check "pipeline.json: references(games · code 빈 배열) · commit 기본값 never" $?
IN="$ROOT/skills/init/SKILL.md"
grep -qF '닮고 싶은 게임 1~3개' "$IN" && grep -qF '**한 번 묻고**' "$IN" && grep -qF '`references.code`로 옮겨 올까요?' "$IN" && grep -qF 'Docs/features/*/work.md' "$IN"; check "init: games 묻기 · code 옮겨 오기 제안 · .gitignore 제안" $?
grep -qF '`steps`' "$ROOT/skills/update/SKILL.md" && grep -qF 'references' "$ROOT/skills/update/SKILL.md"; check "update: steps 값 · references 추가" $?
TOP="$ROOT/templates/explain-topic.md"
grep -qF '따른 참고 한 줄' "$TOP" && grep -qF '단계 커밋 목록: 단계 번호 · 요약 · 바뀐 파일 수' "$TOP"; check "explain-topic: 설계안별 참고 한 줄 · 단계 커밋 목록" $?
# 리뷰어
REV="$ROOT/agents/reviewer.md"
grep -qF '**feature.md만** 읽는다' "$REV" && grep -qF '`work.md`(작업 메모)는 열지 않는다' "$REV" && grep -q '^| # | 심각도 | 규칙 ID | 파일:줄 | 작성자 | 처리 |$' "$REV" && grep -q '^리뷰: 🔴 <n> · 🟡 <n> · 🟢 <n>$' "$REV"; check "reviewer: feature.md만 읽음 · 지적 표 · 리뷰: 줄" $?
grep -qF '지우면 코드만으로 알 수 없는 정보가 사라지는가' "$REV" && grep -qF 'agents/reviewer.md' "$R/unity-style.md"; check "주석 판정 5문항은 reviewer.md에, C-008이 가리킴" $?
# W-013
w013="$(printf '%s\n' "$ctx_ok" | grep '^W-013 ')"
[[ $w013 == "W-013 MUST "*"zoe-pipeline:reviewer"*"돌렸고"*"🔴 MUST 지적이 0"*"feature.md 머리 칸(플러그인 · 모드 · 모델 · 토큰 · 리뷰)"*"완료로 처리"* ]]; check "W-013: MUST · reviewer · 🔴 0 · 머리 칸 세 조건" $?
w13len="$(awk '/^### W-013 /,/^- 이유/' "$R/common.md" | grep '^- 규칙:' | python3 -c 'import sys; print(len(sys.stdin.buffer.read().decode("utf-8").strip())-len("- 규칙: "))')"
[ "$w13len" -le 508 ] || echo "  W-013 ${w13len}자"; [ "$w13len" -le 508 ]; check "W-013 규칙 글자 수 1.3.1(508자) 이하: ${w13len}자" $?
for c in ok old learn; do run_hook "$TMP/$c" | ctx_of; printf '\n'; done > "$TMP/allctx"
! grep -qE 'review\.md|spec\.md|design\.md' "$TMP/allctx"; check "주입 본문에 review.md · spec.md · design.md 없음" $?
# 단계 커밋
grep -qF '`steps`면 구현 단계마다 커밋한다' "$R/commit.md" && grep -q '^## `commit: steps` 흐름' "$R/commit.md" && grep -qF '`<type>(<기능>): [step N] <Summary>`' "$R/commit.md" && grep -qF 'feat(parry-window): [step 2]' "$R/commit.md"; check "commit.md: steps 설명 · 흐름 절 · 메시지 형식 예시" $?
! grep -qiE 'rider|unity|유니티|powershell|bash' "$R/commit.md" "$R/bugs.md" "$R/common.md"; check "common.md · commit.md · bugs.md에 엔진 · 셸 · IDE 이름 없음 (1.6.0: W-011 출처 순서도 엔진 무관으로)" $?
mkdir -p "$TMP/stepsp/.claude"; printf '{ "pipeline": "%s", "mode": "build", "engine": "unity", "commit": "steps" }' "$VER" > "$TMP/stepsp/.claude/pipeline.json"
sctx="$(run_hook "$TMP/stepsp" | ctx_of)"
[[ $sctx == *"단계마다 그 단계 파일만 커밋 (rules/commit.md steps 절)"* && $sctx != *"## 경고"* ]]; check "steps: 커밋 문구 주입, 경고 없음" $?
ns="$(printf '%s' "$sctx" | inst_count)"; [ "$ns" -le 6372 ]; check "steps(build): 본문 ${ns}자 <= 1.3.1 build 6,372자 (8장 줄은 줄인 만큼 안에서만)" $?
IDE="$ROOT/guides/review-in-ide.md"
[ -f "$IDE" ] && [ "$(grep -c '^## [1-4]\. ' "$IDE")" -eq 4 ] && grep -qF 'Compare with Current' "$IDE" && grep -qF 'Annotate with Git Blame' "$IDE" && grep -qF '"고쳤어"' "$IDE" && [ "$(grep -o 'https://www.jetbrains.com/help/rider/' "$IDE" | wc -l)" -ge 4 ]; check "guides/review-in-ide.md: 네 항목 · 공식 문서 링크" $?
[[ $sctx != *"review-in-ide"* ]]; check "steps: IDE 안내는 주입 안 함" $?
# 게이트: feature.md
GF="$TMP/gatef"; mkdir -p "$GF/.claude" "$GF/Docs/features/a"; printf '{}' > "$GF/.claude/pipeline.json"
feat_with() { printf '# a\n상태: 설계 전\n- [ ] 승인 (날짜: )\n보는 페이지: %s\n참고 감각: %s\n참고 구현: %s\n\n## 결정\n' "$1" "$2" "$3"; }
fgate() { printf '%s' "$1" > "$GF/Docs/features/a/feature.md"; printf '{}' | CLAUDE_PROJECT_DIR="$GF" bash "$HOOK" design-gate 2> "$TMP/gatef.err" >/dev/null; }
P="https://x/p"; S="<게임 이름>(패리) — 기억"
fgate "$(cat "$FT")"; [ $? -eq 2 ] && grep -qF '`보는 페이지:` · `참고 감각:` · `참고 구현:`' "$TMP/gatef.err" && [ "$(grep -c '' "$TMP/gatef.err")" -eq 1 ]; check "design-gate feature.md: 템플릿 그대로 → 막힘, 빈 칸 셋을 한 줄에" $?
fgate "$(feat_with "" "게임(느낌) — 기억" "매뉴얼 — 검색")"; [ $? -eq 2 ] && grep -qF '`보는 페이지:` 칸을 채운 뒤 다시 물으세요: 링크 · 로컬 HTML 경로' "$TMP/gatef.err"; check "design-gate feature.md: 보는 페이지만 빔 → 1.3.0 메시지" $?
for v in "" "<게임(느낌) — 출처>" "해당 없음" "해당 없음:"; do
  fgate "$(feat_with "$P" "$v" "매뉴얼 — 검색")"; [ $? -eq 2 ] && grep -qF '`참고 감각:`' "$TMP/gatef.err" && ! grep -qF '`참고 구현:`' "$TMP/gatef.err"; check "design-gate feature.md: 참고 감각 \"$v\" → 막힘" $?
  fgate "$(feat_with "$P" "게임(느낌) — 기억" "$v")"; [ $? -eq 2 ] && grep -qF '`참고 구현:`' "$TMP/gatef.err"; check "design-gate feature.md: 참고 구현 \"$v\" → 막힘" $?
done
for v in "" "해당 없음" "해당 없음: <이유>" "TBD"; do
  fgate "$(feat_with "$v" "게임(느낌) — 기억" "매뉴얼 — 검색")"; [ $? -eq 2 ]; check "design-gate feature.md: 보는 페이지 \"$v\" → 막힘" $?
done
fgate "$(printf '# a\n- [ ] 승인\n참고 감각: x\n참고 구현: y\n')"; [ $? -eq 2 ]; check "design-gate feature.md: 보는 페이지 줄 없음 → 막힘" $?
for v in "https://claude.ai/public/artifacts/x" "[설명](https://example.com/p)" "Docs/features/a/eli5/index.html" 'Docs\features\a\preview\index.HTM' "해당 없음 - 눈으로 고를 것 없음"; do
  fgate "$(feat_with "$v" "게임(느낌) — 기억" "매뉴얼 — 검색")"; check "design-gate feature.md: 보는 페이지 \"$v\" → 통과" $?
done
fgate "$(feat_with "" "" "" | sed 's/^- \[ \] 승인.*$//')"; check "design-gate feature.md: 승인 줄 없음 → 통과" $?
mkdir -p "$TMP/my gatef/.claude" "$TMP/my gatef/Docs/features/x"; printf '{}' > "$TMP/my gatef/.claude/pipeline.json"; feat_with "" "" "" > "$TMP/my gatef/Docs/features/x/feature.md"
printf '{}' | CLAUDE_PROJECT_DIR="$TMP/my gatef" bash "$HOOK" design-gate 2>/dev/null; [ $? -eq 2 ]; check "design-gate feature.md: 경로 공백에서도 동작" $?
fgate "$(feat_with "$P" "게임(느낌) — 기억" "공식 매뉴얼 시간 배율 장 — 검색")"; check "design-gate feature.md: 세 칸 글 → 통과" $?
fgate "$(feat_with "해당 없음: 눈으로 고를 것 없음" "해당 없음: 세이브 구조만" "해당 없음: Foo.cs와 같은 모양")"; check "design-gate feature.md: 해당 없음: 이유 → 통과" $?
printf '# a\r\n- [ ] 승인\r\n보는 페이지: %s\r\n참고 감각: \r\n참고 구현: x\r\n' "$P" > "$GF/Docs/features/a/feature.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GF" bash "$HOOK" design-gate 2>/dev/null; [ $? -eq 2 ]; check "design-gate feature.md: CRLF도 막힘" $?
fgate "$(feat_with "" "" "" | sed 's/- \[ \] 승인/- [x] 승인/')"; check "design-gate feature.md: 승인됨 → 통과" $?
# 옛 design.md는 참고 칸 없이 통과, feature.md + design.md 동시 진행 → 둘 이상 → 통과
rm -f "$GF/Docs/features/a/feature.md"; mkdir -p "$GF/Docs/features/old"
printf '# old\n보는 페이지: %s\n- [ ] 승인\n' "$P" > "$GF/Docs/features/old/design.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GF" bash "$HOOK" design-gate; check "design-gate: 옛 design.md는 참고 칸 없이 통과" $?
feat_with "" "" "" > "$GF/Docs/features/a/feature.md"
printf '{}' | CLAUDE_PROJECT_DIR="$GF" bash "$HOOK" design-gate; check "design-gate: feature.md 하나 + 옛 design.md 하나 진행 중 → 둘 이상 → 통과" $?
grep -qF 'Docs/features/*/feature.md' "$ROOT/hooks/design-gate" && grep -qF 'Docs/features/*/design.md' "$ROOT/hooks/design-gate"; check "design-gate: feature.md · 옛 design.md 둘 다 찾음" $?
# feature-stats
FS="$ROOT/tools/feature-stats.py"; FF="$ROOT/tests/fixtures/features"
o="$(python3 "$FS" "$FF")"
[[ $o == *"feature.md 3개 · 옛 형식 1개"* && $o == *"| parry-window | 완료 | 2026-12-11 | 1.4.0 | build | 작성 claude-opus-5-5 / 리뷰 claude-opus-5-5 | 메인 1.2M / 리뷰 210k | 0 | 2 | 1 | - |"* && $o == *"| save-slot | 완료 | 2026-12-12 | 1.4.0 | learn |"*"| 1 | 0 | 0 | - |"* ]]; check "feature-stats: 기능별 표 · 옛 형식 개수" $?
[[ $o == *"| C-016 | 2 | save-slot |"* && $o == *"| C-008 | 1 | parry-window |"* && $o == *"| UNMAPPED | 1 | parry-window |"* ]]; check "feature-stats: 규칙 ID별 표 (UNMAPPED · yap 꼬리표)" $?
o="$(python3 "$FS" "$FF" --limit 1)"; [ "$(grep -c '… 2개 더' <<< "$o")" -eq 2 ]; check "feature-stats: --limit 넘으면 N개 더" $?
! grep -qE "open\([^)]*['\"][wa]|\.write\(|os\.(remove|rename|replace|unlink|makedirs|mkdir)|shutil|\"(commit|add|push|checkout|reset|merge)\"" "$FS"; check "feature-stats: 파일 쓰기 · git 쓰기 명령 없음" $?
GR="$TMP/gitfx"; cp -r "$FF" "$GR"
( cd "$GR" && git init -q && git config user.name t && git config user.email t@t && git add -A && git commit -qm "chore: Init" \
  && git checkout -qb feature/parry-window && echo 1 > a.txt && git add a.txt && git commit -qm "feat(parry-window): [step 1] Add timer" \
  && echo 2 >> a.txt && git commit -qam "feat(parry-window): [step 2] Add window" \
  && echo 3 >> a.txt && git commit -qam "fix: Tweak window length" \
  && echo r >> Docs/features/parry-window/feature.md && git commit -qam "docs(parry-window): [record] Record review" \
  && echo o >> Docs/features/parry-window/feature.md && echo o >> NOTES.md && git add NOTES.md && git commit -qam "docs(parry-window): Record demo pass" \
  && git checkout -q - ) >/dev/null 2>&1
o="$(python3 "$FS" "$GR")"; [[ $o == *"| parry-window |"*"| 0 | 2 | 1 | 1 |"* ]] || echo "$o" | grep parry; [[ $o == *"| parry-window |"*"| 0 | 2 | 1 | 1 |"* ]]; check "feature-stats: 사람 수정 커밋 수 (단계 2 + 사람 1 + [record] 1 + 옛 기록 커밋 1 → 1)" $?
grep -qF 'feature-stats.py' "$ROOT/README.md" && awk '/^### W-013 /,/^- 출처/' "$R/common.md" | grep '^- 강제:' | grep -qF 'feature-stats.py' && [[ $(cat "$TMP/allctx") != *"feature-stats"* ]]; check "feature-stats: README · W-013 강제 칸에 이름, 주입 안 됨" $?

# 15. 1.5.0 검증 어휘 · 규칙 검사 도구 · 실패 처리
# 1장 상태 어휘 · 검증 판정
st_ok=0
for v in "설계 전" "승인" "구현 중" "검증 대기" "완료" "검증 실패" "환경 대기" "사용자 결정 대기"; do
  awk '/^<!--/,/^-->/' "$FT" | grep '^- 상태:\|^  - ' | grep -qF "$v" || { echo "  상태 값 없음: $v"; st_ok=1; }
done
[ "$st_ok" -eq 0 ]; check "feature.md: 상태 값 여덟 개가 머리 주석에" $?
grep -qF '`완료`가 아닌 상태를 대화 · 보고에서 "끝났다"고 말하지 않는다' "$FT" && grep -qF '`상태 값 + 원인 분류 한 줄`' "$FT"; check "feature.md: 완료 아니면 끝났다고 말하지 않음 · 멈출 때 보고 형식" $?
awk '/^## 완료 조건/,/^## 파이프라인 메모/' "$WT" > "$TMP/done"
grep -q '^| R-ID | 방법 | 기준 | 결과 | 근거 |$' "$TMP/done" && grep -qF '`통과` / `실패` / `미실행: <이유>`' "$TMP/done" && grep -q '^이번에 하지 않는 것: ' "$TMP/done"; check "work.md 완료 조건: 결과 세 값 · 근거 칸 · 이번에 하지 않는 것" $?
[ "$(awk '/통과로 치지 않는 것/,/서로 대신함\)$/' "$TMP/done" | grep -c '^ - ')" -eq 6 ] && grep -qF '`미실행: 에디터 꺼짐 (대신 <명령> 오류 0)`' "$TMP/done"; check "work.md 완료 조건: 통과로 치지 않는 것 여섯 줄 (엔진 밖 빌드 포함)" $?
grep -qF '체크 줄 셋은 아래 표와 같은 값으로' "$TMP/done" && grep -qF '`미실행: 사용자 확인 대기`' "$TMP/done"; check "work.md 완료 조건: 체크 줄은 표와 같은 값 · 시연 행은 AI가 통과로 안 채움" $?
o="$(python3 "$FS" "$FF")"
[[ $o == *"상태: 완료 2 · 검증 대기 1"* && $o == *"| 기능 | 상태 | 날짜 |"* && $o == *"| dash-step | 검증 대기 | 2026-12-13 |"* ]]; check "feature-stats: 상태 열 · 상태 분포 한 줄" $?
rm -rf "$GF/Docs/features/old"  # 위 옛 design.md 경우를 치워 진행 중 기능을 하나로
for v in "구현 중" "검증 대기" "환경 대기"; do
  fgate "$(feat_with "" "" "" | sed "s/^상태: .*/상태: $v/")"; [ $? -eq 2 ]; check "design-gate: 상태 \"$v\" + 승인 전 + 빈 칸 → 1.4.0과 같이 막힘" $?
  fgate "$(feat_with "" "" "" | sed "s/^상태: .*/상태: $v/; s/- \[ \] 승인/- [x] 승인/")"; check "design-gate: 상태 \"$v\" + 승인됨 → 1.4.0과 같이 통과" $?
done
! grep -q '상태:' "$ROOT/hooks/design-gate"; check "design-gate: 상태 칸은 읽지 않음 (승인 체크 줄 기준 그대로)" $?
# 2장 rule-check
RC="$ROOT/tools/rule-check.py"; RF="$ROOT/tests/fixtures/rule-check"
o="$(python3 "$RC" "$RF")"; e=$?
[ $e -eq 1 ] && [[ $o == *"C-003  Assets/Code/Enemy.cs:6  유니티 클래스는 파일당 하나"* && $o == *"C-015  Assets/Code/Enemy.cs:3  "* && $o == *"C-015  Assets/Code/Player.cs:8  디버깅 로그를 남기지 않는다"* && $o == *"전체 3개 — 오류 1 · 경고 2"* ]]; check "rule-check: MUST = 오류(종료 1) · SHOULD = 경고, ID  파일:줄  메시지" $?
[[ $o != *"DebugPanel"* ]]; check "rule-check: exclude 경로 제외" $?
[[ $o != *"Player.cs:5"* && $o != *"Player.cs:6"* && $o != *"Player.cs:7"* ]]; check "rule-check: skip_comments — 줄 주석 · 블록 주석 건너뜀" $?
[ "$(printf '%s\n' "$o" | tail -1)" = "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님" ]; check "rule-check: 끝에 항상 한 줄" $?
o="$(python3 "$RC" "$RF" --files Assets/Code/Player.cs)"; e=$?
[ $e -eq 0 ] && [[ $o == *"Player.cs:8"* && $o != *"Enemy.cs"* ]]; check "rule-check: --files · 경고만이면 종료 0" $?
RT="$TMP/rc"; mkdir -p "$RT/.claude" "$RT/src"
printf '[{"id":"C-015","pattern":"LOG\\\\(","paths":"src/*.cs","message":"m"}]' > "$RT/.claude/rule-checks.json"
for i in $(seq 1 25); do echo "LOG($i);"; done > "$RT/src/a.cs"
o="$(python3 "$RC" "$RT")"; e=$?
[ $e -eq 0 ] && [ "$(printf '%s\n' "$o" | grep -c '^C-015  ')" -eq 20 ] && [[ $o == *"전체 25개 — 오류 0 · 경고 25 (앞 20줄만)"* ]]; check "rule-check: 20줄 자르기 + 전체 개수" $?
printf 'ok();\n' > "$RT/src/a.cs"; o="$(python3 "$RC" "$RT")"; e=$?
[ $e -eq 0 ] && [ "$o" = "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님" ]; check "rule-check: 통과면 지적 출력 없이 마지막 한 줄만" $?
printf '[]' > "$RT/.claude/rule-checks.json"; o="$(python3 "$RC" "$RT")"; e=$?
[ $e -eq 0 ] && [ "$o" = "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님" ]; check "rule-check: 빈 목록 → 오류 없이 끝" $?
rm "$RT/.claude/rule-checks.json"; o="$(python3 "$RC" "$RT")"; e=$?
[ $e -eq 0 ] && [[ $o == *"규칙 정의 파일 없음"* ]]; check "rule-check: 규칙 정의 파일 없음 → 오류 없이 끝" $?
printf '[{"id":"Z-999","pattern":"x","paths":"src/*.cs"}]' > "$RT/.claude/rule-checks.json"; o="$(python3 "$RC" "$RT")"; e=$?
[ $e -eq 2 ] && [[ $o == *"규칙 파일에 없는 ID: Z-999"* ]]; check "rule-check: 규칙 파일에 없는 ID → 도구 오류(종료 2)" $?
! grep -qE "open\([^)]*['\"][wax]|\.write\(|os\.(remove|rename|replace|unlink|makedirs|mkdir)|shutil|subprocess" "$RC"; check "rule-check: 파일 쓰기 · 외부 명령 없음" $?
! grep -qE '^(import|from) ' "$RC" || ! grep -E '^(import|from) ' "$RC" | grep -qvE '^import (json|os|re|sys)$'; check "rule-check: 표준 라이브러리만 (json · os · re · sys)" $?
[ "$(tr -d ' \n\r' < "$ROOT/templates/rule-checks.json")" = "[]" ]; check "templates/rule-checks.json: 빈 목록" $?
o="$(python3 "$RC" --help)"; [[ $o == *'"id": "C-015"'* && $o == *"skip_comments"* && $o == *"MUST = 오류"* ]] && grep -qF '"skip_comments": true' "$ROOT/README.md"; check "rule-check: 형식 예시는 --help · README에" $?
grep -qF '`.claude/rule-checks.json`이 없으면' "$IN" && grep -qF 'templates/rule-checks.json' "$IN" && grep -qF '`.gitattributes`가 없으면' "$IN" && grep -q '^5-2\. .*\*\*제안만\*\*' "$IN"; check "init: rule-checks.json 복사 · .gitattributes 한 줄 제안만" $?
grep -qF '그 출력에 나온 규칙 ID는 다시 대조하지 않고' "$REV" && grep -qF '출력이 없으면(도구 미설정) 지금처럼' "$REV"; check "reviewer: rule-check 출력의 규칙 ID는 다시 대조 안 함 · 없으면 지금처럼" $?
awk '/^### W-013 /,/^- 출처/' "$R/common.md" | grep '^- 강제:' | grep -qF 'tools/rule-check.py' && grep -qF '| 리뷰 전 | 프로젝트에 `.claude/rule-checks.json`이 있으면' "$R/commit.md"; check "리뷰 전 rule-check 안내는 W-013 강제 칸 · steps 흐름 절 (주입 안 되는 곳)" $?
grep -qF '`.editorconfig`(편집기 서식) → rule-check(정규식 한 줄, P-042) → Roslyn 분석기(P-022)' "$ROOT/CAPABILITIES.md" && grep -q '^| P-042 | 4 | 정규식 규칙 검사 도구' "$ROOT/CAPABILITIES.md" && grep -q '^| C-001 | .editorconfig → rule-check' "$ROOT/CAPABILITIES.md" && grep -q '^| C-002 | .editorconfig → rule-check' "$ROOT/CAPABILITIES.md"; check "CAPABILITIES: 2단계 순서 · P-042 · C-001/C-002 칸" $?
[[ $(cat "$TMP/allctx") != *"rule-check"* && $(cat "$TMP/allctx") != *"검증 대기"* ]]; check "rule-check · 상태 어휘는 주입 안 됨" $?
# 3장 실패 처리
DBG="$ROOT/guides/debugging.md"; awk '/^## 실패했을 때/,/^## 한글이/' "$DBG" > "$TMP/fail"
grep -qF '이번 구현 / 원래 있던 문제 / 환경 / 요구사항 불명확 / 권한 · 범위 밖 / 아직 모름' "$TMP/fail" && grep -qF '**원인 분류 여섯**' "$TMP/fail"; check "debugging.md 실패했을 때: 원인 분류 여섯" $?
grep -qF '변경 전 커밋에서 같은 증상이 재현됨' "$TMP/fail" && grep -qF '근거가 없으면 `아직 모름`' "$TMP/fail"; check "debugging.md: 원래 있던 문제의 근거" $?
grep -qF '처음 + 2번까지' "$TMP/fail" && grep -qF '60초 규칙' "$TMP/fail"; check "debugging.md: 다시 시도 상한 처음 + 2 · Unity CLI 60초와 겹치면" $?
grep -qF '**진행 중인 작업을 또 시작하지 않는다**' "$TMP/fail" && grep -qF '반영됐는지 확인하기 전에 다시 보내지 않는다' "$TMP/fail"; check "debugging.md: 진행 중 작업 중복 시작 금지 · 시간 초과 재전송 금지" $?
grep -qF '**통과시키려고 하지 않는 것**' "$TMP/fail" && grep -qF '테스트 지우기 · 끄기, 검사 끄기, 오류 삼키기' "$TMP/fail" && grep -qF '되돌리기는 이번 변경만' "$TMP/fail" && grep -qF '`검증 실패`' "$TMP/fail" && grep -qF '`환경 대기`' "$TMP/fail"; check "debugging.md: 통과시키려고 하지 않는 것 · 상태 값과 연결" $?
grep -q '^## 한글이 깨져 보일 때' "$DBG"; check "debugging.md: 한글 깨짐 안내 (0-3 이력 있음)" $?
grep -qF '테스트 삭제 · 건너뛰기 속성 추가 · 검사 비활성화' "$REV" && grep -qF '빈 catch · 오류를 받아 버리기만 하는 코드' "$REV" && grep -qF '캐시 · 프로젝트 설정 파일 초기화' "$REV" && grep -qF '새 ID를 만들지 않는다' "$REV"; check "reviewer: 검사 끄기 세 항목 · UNMAPPED 그대로" $?
# 4장 읽는 시점 · 기록 재확인
grep -q '^문서 성격: 규칙$' "$UT" && grep -q '^읽는 시점: ' "$UT" && grep -qF '`문서 성격: <규칙 / 안내 / 기록>` · `읽는 시점:' "$LAY"; check "ui-toolkit.md · unity-layout.md: 문서 성격 · 읽는 시점 머리 두 줄" $?
CT="$ROOT/templates/CLAUDE.md"
grep -q '^## 작업 → 먼저 읽을 문서' "$CT" && grep -q '^| 작업 조건 | 꼭 읽음 | 참고 |$' "$CT" && grep -q '^| <UI 화면을 만들 때> | <[^>]*> | <[^>]*> |$' "$CT"; check "templates/CLAUDE.md: 작업 → 먼저 읽을 문서 표 (열 이름 · 자리 표시만)" $?
grep -qF '안내 문서는 규칙을 새로 만들지 않는다' "$CT" && grep -qF '안내 문서(목차 · 색인처럼 찾아가기용)는 규칙을 새로 만들지 않는다' "$LAY"; check "안내 문서는 규칙을 새로 만들지 않음 한 줄" $?
grep -qF '결정 절 · 옛 기록은 **그때 기준**이다. 지금 코드와 다르면 코드를 따르고' "$FT"; check "feature.md: 이어 하기에서 옛 기록은 그때 기준" $?
# 5장 Unity 환경
UC="$ROOT/guides/unity-cli.md"; awk '/^## 에디터가 응답하지 않을 때/,0' "$UC" > "$TMP/uc"
[ "$(grep -cE '^\| (연결 안 됨|응답 느림|Safe Mode|멈춤)' "$TMP/uc")" -eq 4 ] && grep -q '^| 보이는 것 | 가능한 원인 | 먼저 할 것 |$' "$TMP/uc"; check "unity-cli.md: 원인 구분 표 네 행" $?
grep -qF '**명령이 안 보인다 ≠ 설치 안 됨**' "$TMP/uc" && grep -qF '**연결됐다 ≠ 기능이 검증됐다**' "$TMP/uc" && grep -qF '다시 설치하거나 버전을 바꾸지 않는다' "$TMP/uc"; check "unity-cli.md: 두 ≠ 줄 · 재설치 금지" $?
grep -qF 'Unity 프로젝트면 씬 · 에셋 값을 재기 전에 `unity status` 한 번' "$WT"; check "work.md: 조사 첫머리 연결 확인 한 줄" $?
grep -qF 'W-014 미리보기 그림을 못 만들었으면(에디터 꺼짐 등) 경로 뒤 괄호에 사유' "$FT"; check "feature.md: 미리보기 못 만든 사유는 보는 페이지 괄호" $?
# 6장 Editor 경계 · 참고
grep -qF '`#if UNITY_EDITOR` 안에만 있지 않은가' "$REV" && grep -qF '`UnityEditor` API를 런타임 어셈블리에서 보호 없이' "$REV" && grep -qF '`[Conditional]` 메서드의 선언까지 사라진다고 가정하지 않는가' "$REV"; check "reviewer: Unity Editor 경계 한 줄" $?
grep -qF '2의 게임이 이 기능과 맞지 않으면(다른 부분만 닮음) 그렇다고 이유 한 줄 적고 3으로 채운다' "$WT"; check "work.md 참고: references.games가 안 맞으면 이유 + 3으로" $?
# 7장 steps 흐름
grep -qF '`docs(<기능>): [record] <Summary>`' "$R/commit.md" && grep -qF '`git diff --stat`으로 바뀐 줄 수' "$R/commit.md" && grep -qF '`무시됨`으로 적는다' "$R/commit.md"; check "commit.md: 기록 커밋 [record] · 줄 끝 · 무시됨 세 줄" $?
grep -q '^| 무시됨 | |$' "$FT"; check "feature.md: 수정 파일 구분 값 무시됨" $?
! grep -rniE '아주르|세키로|sekiro|blade_bot|RPG_2025|DobakYongsa|Unity-RPG|portfolio' "$ROOT/guides" "$ROOT/tests/fixtures/rule-check" "$ROOT/templates/rule-checks.json" "$RC"; check "고정 이름 없음 (1.5.0 새 · 바뀐 파일: guides · rule-check · 템플릿)" $?
nb="$(run_hook "$TMP/ok" | ctx_of | inst_count)"; nl="$(run_hook "$TMP/learn" | ctx_of | inst_count)"; nw="$(run_hook "$TMP/old" | ctx_of | inst_count)"
[ "$nb" -le 6354 ] && [ "$nl" -le 6776 ] && [ "$nw" -le 6974 ] && [ "$ns" -le 6369 ] || echo "  build $nb · learn $nl · learn + 경고 $nw · steps $ns"
[ "$nb" -le 6354 ] && [ "$nl" -le 6776 ] && [ "$nw" -le 6974 ] && [ "$ns" -le 6369 ]; check "주입 글자 수 1.4.0 이하 (build $nb ≤ 6,354 · learn $nl ≤ 6,776 · learn + 경고 $nw ≤ 6,974 · steps $ns ≤ 6,369)" $?

# 16. 1.6.0 로블록스 최소 지원
RB="$R/roblox-style.md"; RL="$ROOT/templates/roblox-layout.md"; RS="$ROOT/guides/roblox-studio.md"
! grep -qiE 'roblox|luau|rojo|studio|remoteevent|로블록스' "$R/common.md" "$R/bugs.md" "$R/commit.md"; check "엔진 무관 파일(common · bugs · commit)에 Roblox · Luau · Rojo · Studio · RemoteEvent 없음" $?
[ "$(cat "$R"/*.md | grep -cE '^### [A-Z]-[0-9]{3} ')" -eq 51 ]; check "rules/*.md 규칙 ID 51개 (1.5.0 49 + 2)" $?
grep -q '^### C-025 ' "$RB" && grep -q '^### C-026 ' "$RB" && [ "$(grep -l '^### C-02[56] ' "$R"/*.md | wc -l)" -eq 1 ]; check "C-025 · C-026은 roblox-style.md에만" $?
awk '/^### C-025 /,/^- 출처/' "$RB" | grep -q '^- 심각도: MUST$' && awk '/^### C-026 /,/^- 출처/' "$RB" | grep -q '^- 심각도: SHOULD$'; check "C-025 MUST(서버 권한) · C-026 SHOULD(배치)" $?
rb_ctx() { # $1 폴더 이름, $2 pipeline.json 내용 → 본문
  mkdir -p "$TMP/$1/.claude"; printf '%s' "$2" > "$TMP/$1/.claude/pipeline.json"; run_hook "$TMP/$1" | ctx_of
}
for spec in "rbuild|{ \"pipeline\": \"$VER\", \"mode\": \"build\", \"engine\": \"roblox\", \"commit\": \"on-request\" }" \
            "rlearn|{ \"pipeline\": \"$VER\", \"mode\": \"learn\", \"engine\": \"roblox\" }" \
            "rwarn|{ \"pipeline\": \"0.0.9\", \"mode\": \"turbo\", \"engine\": \"roblox\" }"; do
  nm="${spec%%|*}"; c="$(rb_ctx "$nm" "${spec#*|}")"
  notes_in_ctx "$c" 5 "$R/common.md" "$R/bugs.md" "$RB" "$R/commit.md"; check "roblox $nm: 안내 줄(원본 · 확인 · 확인 못 할 때 + 공통 2) 주입" $?
  [[ $c == *"- C- 파일 안내: 원본: "*"Studio MCP"* && $c == *"- C- 파일 안내: 확인(W-008): "*"luau-lsp"*"selene"* && $c == *"- C- 파일 안내: 확인 못 할 때: "*"환경 대기"* ]]; check "roblox $nm: 원본 · 확인 · 확인 못 할 때 안내" $?
  [[ $c == *$'\n'"C-025 MUST "*"타입 · 범위 · 소유 · 빈도"* && $c == *$'\n'"C-026 SHOULD "* ]]; check "roblox $nm: C-025 전문 · C-026 색인" $?
  printf '%s' "$c" | python3 -c "$ID_CHECK" 23 "$R"/{common,bugs,roblox-style,commit}.md; check "roblox $nm: 규칙 ID 23개가 한 번씩" $?
  u_hit=0
  for f in "$R"/unity-*.md; do
    while IFS= read -r l; do l="${l%$'\r'}"; case "$l" in "> 출처:"*) ;; "> "*) [[ $c != *"${l#> }"* ]] || u_hit=1 ;; esac; done < "$f"
  done
  [ "$u_hit" -eq 0 ] && [[ $c != *"C-003"* && $c != *"A-00"* ]]; check "roblox $nm: unity-* 안내 줄 · 규칙 없음" $?
  printf '%s' "$c" | paths_ok 4; check "roblox $nm: 상세 경로 4개(W · B · C · G)" $?
  n="$(printf '%s' "$c" | inst_count)"; echo "  roblox $nm ${n}자"
  [ "$n" -le "$BUDGET" ]; check "roblox $nm: 본문 ${n}자 <= ${BUDGET}자" $?
done
# unity 주입은 1.5.0과 바이트까지 같다 (판 번호 · 플러그인 경로만 바꿔 비교)
if git -C "$ROOT" rev-parse -q --verify 'v1.5.0^{commit}' >/dev/null; then
  OLD="$TMP/v150"; mkdir -p "$OLD"; git -C "$ROOT" archive v1.5.0 | tar -x -C "$OLD"
  for spec in "ok|build" "learn|learn" "old|learn + 경고" "stepsp|steps"; do
    d="${spec%%|*}"; mkdir -p "$TMP/o_$d/.claude"
    sed "s/\"$VER\"/\"1.5.0\"/" "$TMP/$d/.claude/pipeline.json" > "$TMP/o_$d/.claude/pipeline.json"
    a="$(CLAUDE_PLUGIN_ROOT="$OLD" CLAUDE_PROJECT_DIR="$TMP/o_$d" bash "$OLD/hooks/run-hook.cmd" session-start | ctx_of)"
    b="$(run_hook "$TMP/$d" | ctx_of)"
    a="${a//$OLD/@}"; a="${a//1.5.0/@V}"; b="${b//$ROOT/@}"; b="${b//$VER/@V}"
    [ "$a" = "$b" ]; check "unity ${spec#*|}: 주입 본문이 1.5.0과 같음" $?
  done
else
  check "unity 주입 1.5.0 비교: 태그 v1.5.0 없음" 1
fi
grep -qF '`default.project.json`이 있으면 `roblox`' "$ROOT/skills/init/SKILL.md" && grep -qF '| `engine` | `unity`, `roblox` |' "$ROOT/skills/init/SKILL.md"; check "init: Rojo 프로젝트 파일이 있으면 roblox" $?
FXR="$ROOT/tests/fixtures/roblox"; [ -f "$FXR/default.project.json" ] && [ ! -e "$FXR/ProjectSettings" ] && python3 -c 'import json,sys;t=json.load(open(sys.argv[1],encoding="utf-8"))["tree"];assert t["ServerScriptService"]["Server"]["$path"]=="src/server"' "$FXR/default.project.json"; check "init 감지 fixture: Rojo 프로젝트 파일만 있음 (→ roblox)" $?
grep -qF 'roblox-layout.md' "$ROOT/skills/init/SKILL.md" && [ -f "$RL" ]; check "init이 roblox-layout.md를 제안" $?
grep -qF 'src/server/' "$RL" && grep -qF 'src/client/' "$RL" && grep -qF 'src/shared/' "$RL" && grep -qF 'sourcemap.json' "$RL" && grep -qF '/*.rbxl.lock' "$RL" && grep -qF 'Docs/features/*/work.md' "$RL"; check "roblox-layout.md: 서버 · 클라이언트 · 공용 폴더 · git 무시 대상" $?
grep -q '^## 문서 주인' "$RL" && grep -qF '**사람 검토**' "$RL" && grep -qF '**AI 관리**' "$RL" && grep -qF 'Docs/features/' "$RL"; check "roblox-layout.md: 문서 주인 표 · 기능 기록 위치" $?
grep -q '^## 연결 확인 순서' "$RS" && awk '/^## 연결 확인 순서/,/^## 정적/' "$RS" | grep -qE '^1\. `rojo serve`' && awk '/^## 연결 확인 순서/,/^## 정적/' "$RS" | grep -qE '^3\. Studio MCP'; check "roblox-studio.md: 연결 확인 순서 rojo serve → 플러그인 → MCP" $?
[ "$(awk '/^## 응답이 없을 때/,0' "$RS" | grep -cE '^\| (`rojo serve` 꺼짐|플러그인 연결 끊김|MCP 연결 안 됨|Studio 꺼짐)')" -eq 4 ]; check "roblox-studio.md: 응답 없음 표 네 행" $?
grep -qF '정적 확인(타입 검사 · 린트) 통과를 플레이 동작 통과로 봄' "$RS" && grep -qF '한 명 플레이만으로 통과로 봄' "$RS" && grep -qF 'Server & Clients' "$RS"; check "roblox-studio.md: 통과로 치지 않는 것 두 줄 · 여러 플레이어 테스트" $?
grep -qF 'Studio MCP 도구 목록은 기억으로 쓰지 않는다' "$RS" && grep -qF '`시연` 행은 AI가 `통과`로 채우지 않는다' "$RS"; check "roblox-studio.md: MCP 도구 목록 · 시연 행" $?
grep -qF 'guides/roblox-studio.md `연결 확인 순서`' "$WT"; check "work.md: 로블록스 조사 첫머리 연결 확인" $?
[[ $(run_hook "$TMP/ok" | ctx_of) != *"roblox"* ]]; check "unity: roblox 안내 · 경로 없음" $?

# 8. 매니페스트 설명에 아직 없는 기능(CAPABILITIES ⏳)을 적지 않는다
! grep -E '"description".*(/fix|/feature|기계적 검증)' "$ROOT/.claude-plugin/plugin.json" >/dev/null; check "plugin.json 설명에 없는 기능 없음" $?

echo "---- $pass passed, $fail failed"
[ "$fail" -eq 0 ]
