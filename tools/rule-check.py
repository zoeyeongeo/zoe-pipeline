#!/usr/bin/env python3
"""zoe-pipeline 규칙 검사 도구 (읽기 전용): 정규식 한 줄로 판정되는 규칙을 reviewer보다 먼저, 싸게 본다.

사용:
  python tools/rule-check.py [프로젝트 루트] [--rules <파일>] [--files <경로…>] [--limit N]
  프로젝트 루트: 없으면 현재 폴더
  --rules: 규칙 정의 파일. 없으면 <루트>/.claude/rule-checks.json
  --files: 이 파일들만 본다 (루트 기준 상대 경로 또는 절대 경로). 없으면 각 규칙의 paths 전체
  --limit: 보여 줄 지적 줄 수, 기본 20 (넘으면 앞 N줄 + 전체 개수)

규칙 정의 (JSON 목록, 주석 없음). 항목 하나의 예:
  [
    {
      "id": "C-015",
      "pattern": "\\bDebug\\.Log\\s*\\(",
      "paths": ["Assets/Code/**/*.cs"],
      "exclude": ["Assets/Code/**/Debugs/**"],
      "skip_comments": true,
      "message": "디버깅 로그를 남기지 않는다"
    }
  ]
  id: 규칙 파일(플러그인 rules/*.md)에 있는 규칙 ID. 없는 ID면 도구 오류
  pattern: 한 줄에 대는 정규식 (Python re). paths · exclude: 루트 기준 glob (`**` = 폴더 여러 단계)
  skip_comments: true면 주석 줄(`//` · `/*` · `*`로 시작하는 줄, `/* */` 안)을 건너뛴다
  심각도는 규칙 파일의 `- 심각도:` 값을 읽는다: MUST = 오류, 나머지 = 경고

출력: `ID  파일:줄  메시지` 한 줄씩 (지적이 없으면 지적 줄 없음). 끝에 항상 한 줄:
  "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님"
종료 코드: 오류(MUST) 지적이 있으면 1, 경고만 · 지적 없음 · 규칙 정의 파일 없음이면 0,
  도구 오류(정의 파일 형식 · 없는 ID · 잘못된 정규식)면 2

파일은 읽기만 한다. 고치는 기능은 없다.
"""
import json
import os
import re
import sys

LIMIT = 20
LAST_LINE = "검사 통과는 이 패턴들만 확인한 것 — 규칙 전체 준수가 아님"
RULES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "rules")
ID_RE = re.compile(r"^### ([A-Z]-\d{3}) ")
SEV_RE = re.compile(r"^- 심각도:\s*([A-Z]+)")


class ToolError(Exception):
    pass


def read_text(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read().replace("\r", "")


def rule_severities():
    """플러그인 rules/*.md의 규칙 ID → 심각도."""
    out, cur = {}, None
    for name in sorted(os.listdir(RULES_DIR)):
        if not name.endswith(".md"):
            continue
        for line in read_text(os.path.join(RULES_DIR, name)).split("\n"):
            m = ID_RE.match(line)
            if m:
                cur = m.group(1)
                continue
            m = SEV_RE.match(line)
            if m and cur and cur not in out:
                out[cur] = m.group(1)
    return out


def norm(path):
    """루트 기준 상대 경로를 `/` 구분 · 앞 `./` 없이."""
    p = path.replace("\\", "/")
    while p.startswith("./"):
        p = p[2:]
    return p


def glob_re(pattern):
    """루트 기준 glob → 정규식. `**/` = 폴더 0단계 이상, `*` = `/` 밖 글자들."""
    p, i, out = norm(pattern), 0, ""
    while i < len(p):
        if p.startswith("**/", i):
            out += "(?:.*/)?"
            i += 3
        elif p.startswith("**", i):
            out += ".*"
            i += 2
        elif p[i] == "*":
            out += "[^/]*"
            i += 1
        elif p[i] == "?":
            out += "[^/]"
            i += 1
        else:
            out += re.escape(p[i])
            i += 1
    return re.compile("^" + out + "$")


def fixed_prefix(pattern):
    """glob에서 와일드카드 앞까지의 폴더 (그 아래만 훑는다)."""
    parts = norm(pattern).split("/")
    fixed = []
    for part in parts[:-1]:
        if any(c in part for c in "*?["):
            break
        fixed.append(part)
    return "/".join(fixed)


def as_list(v):
    if v is None:
        return []
    return [v] if isinstance(v, str) else list(v)


def load_checks(path, severities):
    try:
        data = json.loads(read_text(path))
    except ValueError as e:
        raise ToolError(f"규칙 정의 파일 형식 오류 ({path}): {e}")
    if not isinstance(data, list):
        raise ToolError(f"규칙 정의 파일은 JSON 목록이어야 한다: {path}")
    checks = []
    for n, item in enumerate(data, 1):
        if not isinstance(item, dict) or not item.get("id") or not item.get("pattern") or not item.get("paths"):
            raise ToolError(f"{n}번 항목에 id · pattern · paths가 모두 있어야 한다")
        rid = item["id"]
        if rid not in severities:
            raise ToolError(f"규칙 파일에 없는 ID: {rid} ({n}번 항목)")
        try:
            rx = re.compile(item["pattern"])
        except re.error as e:
            raise ToolError(f"{rid} 정규식 오류: {e}")
        checks.append({
            "id": rid,
            "rx": rx,
            "paths": [glob_re(g) for g in as_list(item["paths"])],
            "prefixes": sorted({fixed_prefix(g) for g in as_list(item["paths"])}),
            "exclude": [glob_re(g) for g in as_list(item.get("exclude"))],
            "skip_comments": bool(item.get("skip_comments")),
            "message": item.get("message", ""),
            "error": severities[rid] == "MUST",
        })
    return checks


def walk(root, prefix):
    base = os.path.join(root, prefix) if prefix else root
    if not os.path.isdir(base):
        return
    for d, dirs, files in os.walk(base):
        dirs[:] = sorted(x for x in dirs if not x.startswith("."))
        for f in sorted(files):
            yield os.path.relpath(os.path.join(d, f), root).replace("\\", "/")


def targets(root, check, only):
    if only is not None:
        cands = only
    else:
        seen, cands = set(), []
        for p in check["prefixes"]:
            for rel in walk(root, p):
                if rel not in seen:
                    seen.add(rel)
                    cands.append(rel)
    for rel in cands:
        if any(g.match(rel) for g in check["paths"]) and not any(g.match(rel) for g in check["exclude"]):
            yield rel


def code_lines(text, skip_comments):
    """(줄 번호, 줄). skip_comments면 주석 줄을 뺀다."""
    in_block = False
    for n, line in enumerate(text.split("\n"), 1):
        if not skip_comments:
            yield n, line
            continue
        s = line.strip()
        if in_block:
            in_block = "*/" not in s
            continue
        if s.startswith("/*"):
            in_block = "*/" not in s[2:]
            continue
        if s.startswith("//") or s.startswith("*"):
            continue
        yield n, line


def main(argv):
    root, rules, only, limit, i = ".", None, None, LIMIT, 0
    while i < len(argv):
        a = argv[i]
        if a in ("-h", "--help"):
            print(__doc__)
            return 0
        if a == "--rules" and i + 1 < len(argv):
            rules = argv[i + 1]
            i += 2
        elif a == "--limit" and i + 1 < len(argv):
            limit = int(argv[i + 1])
            i += 2
        elif a == "--files":
            only = []
            i += 1
            while i < len(argv) and not argv[i].startswith("--"):
                only.append(argv[i])
                i += 1
        else:
            root = a
            i += 1
    rules = rules or os.path.join(root, ".claude", "rule-checks.json")
    if not os.path.isfile(rules):
        print(f"규칙 정의 파일 없음 ({rules}) — 검사할 패턴이 없다")
        print(LAST_LINE)
        return 0
    if only is not None:
        only = [norm(os.path.relpath(p, root) if os.path.isabs(p) else p) for p in only]
    try:
        checks = load_checks(rules, rule_severities())
    except ToolError as e:
        print(f"도구 오류: {e}")
        return 2

    found, cache = [], {}
    for c in checks:
        for rel in targets(root, c, only):
            path = os.path.join(root, rel)
            if not os.path.isfile(path):
                continue
            if rel not in cache:
                cache[rel] = read_text(path)
            for n, line in code_lines(cache[rel], c["skip_comments"]):
                if c["rx"].search(line):
                    found.append((rel, n, c["id"], c["message"], c["error"]))
    found.sort(key=lambda f: (f[0], f[1], f[2]))

    out = [f"{rid}  {rel}:{n}  {msg}".rstrip() for rel, n, rid, msg, _ in found[:limit]]
    errors = sum(1 for f in found if f[4])
    if found:
        more = f" (앞 {limit}줄만)" if len(found) > limit else ""
        out.append(f"전체 {len(found)}개 — 오류 {errors} · 경고 {len(found) - errors}{more}")
    out.append(LAST_LINE)
    print("\n".join(out))
    return 1 if errors else 0


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
