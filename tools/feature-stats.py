#!/usr/bin/env python3
"""zoe-pipeline 기능 지표 읽기 도구 (읽기 전용): Docs/features/*/feature.md의 머리 칸과 `## 지적` 표를 모아 짧은 표 둘로 낸다.

사용:
  python tools/feature-stats.py [프로젝트 루트] [--limit N]
  프로젝트 루트: 없으면 현재 폴더. --limit: 표 하나의 최대 줄 수, 기본 30 (넘으면 "N개 더")

출력:
  상태 분포 한 줄 — `상태:` 칸 값별 개수 (완료가 아닌 기능이 보이게)
  기능별 — 기능 · 상태 · 날짜(승인 줄) · 플러그인 · 모드 · 모델 · 토큰(메인 / 리뷰) · 🔴🟡🟢 · 사람 수정 커밋 수
  규칙 ID별 — ID · 횟수 · 마지막 기능 (UNMAPPED 포함)
사람 수정 커밋 수: `브랜치:` 칸의 브랜치에서 (브랜치 끝 ~ 가장 오래된 `[step N]` 커밋) 범위의 커밋 중
AI 커밋이 아닌 것의 수. AI 커밋으로 빼는 것:
  단계 커밋 `<type>(<기능>): [step N] …` · 기록 커밋 `docs(<기능>): [record] …`
  `[record]` 전 형식의 기록 커밋 — 바뀐 파일이 전부 `Docs/features/<기능>/` 아래이거나 `.md` 파일
합친 뒤 원래 브랜치에 생긴 커밋은 세지 않는다. git은 읽기 명령(log)만 쓴다. 브랜치가 없으면 "-".
옛 형식(feature.md 없이 spec.md · design.md · review.md만 있는 폴더)은 읽지 않고 "옛 형식 N개"로만 센다.

편집 기능은 없다. 파일은 읽기만 한다.
"""
import os
import re
import subprocess
import sys

LIMIT = 30
HEAD_RE = re.compile(r"^([^\s#|<>\-][^:]{0,20}):\s?(.*)$")
APPROVED_RE = re.compile(r"^- \[[xX]\] 승인 \(날짜:\s*([0-9]{4}-[0-9]{2}-[0-9]{2})")
RULE_RE = re.compile(r"\b([A-Z]-\d{3}|UNMAPPED)\b")
SEV = {"🔴": "red", "🟡": "yellow", "🟢": "green"}
OLD_FILES = ("spec.md", "design.md", "review.md")


def empty(v):
    v = (v or "").strip()
    return v == "" or v.startswith("<")


def read_text(path):
    with open(path, encoding="utf-8", errors="replace") as fh:
        return fh.read().replace("\r", "")


def parse_feature(text):
    """머리 칸(첫 `## ` 앞의 `키: 값` 줄)과 `## 지적` 표 행."""
    head, findings, date = {}, [], ""
    section, in_comment = None, False
    for line in text.split("\n"):
        if in_comment:
            in_comment = "-->" not in line
            continue
        if line.startswith("<!--"):
            in_comment = "-->" not in line
            continue
        if line.startswith("## "):
            section = line[3:].strip()
            continue
        if section is None:
            m = APPROVED_RE.match(line)
            if m:
                date = m.group(1)
                continue
            m = HEAD_RE.match(line)
            if m and m.group(1).strip() not in head:
                head[m.group(1).strip()] = m.group(2).strip()
        elif section == "지적" and line.startswith("|"):
            cells = [c.strip() for c in line.strip().strip("|").split("|")]
            if len(cells) < 4 or cells[0] in ("#", "") or set(cells[0]) <= set("-: "):
                continue
            sev = next((v for k, v in SEV.items() if k in cells[1]), "")
            rid = RULE_RE.search(cells[2])
            findings.append((sev, rid.group(1) if rid else "UNMAPPED"))
    return head, findings, date


def review_counts(head, findings):
    """머리 `리뷰:` 칸의 개수. 칸이 비었으면 `## 지적` 표에서 센다."""
    v = head.get("리뷰", "")
    out = {}
    for k, name in SEV.items():
        m = re.search(re.escape(k) + r"\s*(\d+)", v)
        if m:
            out[name] = int(m.group(1))
    if len(out) == 3:
        return out
    return {name: sum(1 for s, _ in findings if s == name) for name in SEV.values()}


def is_record(feature, files):
    """[record] 전 형식의 기록 커밋: 바뀐 파일이 전부 기능 기록 폴더 아래이거나 .md."""
    prefix = "Docs/features/" + feature + "/"
    return bool(files) and all(f.startswith(prefix) or f.lower().endswith(".md") for f in files)


def human_commits(root, feature, branch):
    """AI 커밋(단계 · 기록)이 아닌 커밋 수 (가장 오래된 단계 커밋 이후). 셀 수 없으면 "-"."""
    if empty(branch) or branch.strip().startswith("해당 없음"):
        return "-"
    branch = branch.strip().strip("`")
    try:
        r = subprocess.run(["git", "-C", root, "log", "--first-parent", "--format=%x1e%s", "--name-only", branch, "--"],
                           capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=20)
    except (OSError, subprocess.SubprocessError):
        return "-"
    if r.returncode != 0:
        return "-"
    step = re.compile(r"^[a-z]+\(" + re.escape(feature) + r"\): \[step \d+\]")
    record = re.compile(r"^docs\(" + re.escape(feature) + r"\): \[record\]")
    commits = []
    for chunk in r.stdout.split("\x1e")[1:]:
        lines = [l.strip() for l in chunk.split("\n")]
        commits.append((lines[0], [l for l in lines[1:] if l]))
    idx = [i for i, (s, _) in enumerate(commits) if step.match(s)]
    if not idx:
        return "-"
    newer = commits[: max(idx) + 1]
    ai = lambda s, files: step.match(s) or record.match(s) or is_record(feature, files)
    return str(sum(1 for s, files in newer if not ai(s, files)))


def table(header, rows, limit):
    out = ["| " + " | ".join(header) + " |", "|" + "---|" * len(header)]
    out += ["| " + " | ".join(str(c) for c in r) + " |" for r in rows[:limit]]
    if len(rows) > limit:
        out.append(f"… {len(rows) - limit}개 더 (--limit로 늘림)")
    return out


def main(argv):
    root, limit, i = ".", LIMIT, 0
    while i < len(argv):
        a = argv[i]
        if a == "--limit" and i + 1 < len(argv):
            limit = int(argv[i + 1])
            i += 2
            continue
        if a in ("-h", "--help"):
            print(__doc__)
            return 0
        root = a
        i += 1
    feat_dir = os.path.join(root, "Docs", "features")
    if not os.path.isdir(feat_dir):
        print(f"기능 기록 폴더가 없다: {feat_dir}")
        return 1

    feats, old = [], 0
    for name in sorted(os.listdir(feat_dir)):
        d = os.path.join(feat_dir, name)
        if not os.path.isdir(d):
            continue
        fp = os.path.join(d, "feature.md")
        if os.path.isfile(fp):
            head, findings, date = parse_feature(read_text(fp))
            feats.append((name, head, findings, date))
        elif any(os.path.isfile(os.path.join(d, f)) for f in OLD_FILES):
            old += 1

    feats.sort(key=lambda f: (f[3] or "9999", f[0]))  # 승인 날짜 순 → "마지막 기능"이 가장 최근
    rows, ids = [], {}
    for name, head, findings, date in feats:
        c = review_counts(head, findings)
        val = lambda k: "-" if empty(head.get(k)) else head[k]
        rows.append([name, val("상태"), date or "-", val("플러그인"), val("모드"), val("모델"), val("토큰"),
                     c["red"], c["yellow"], c["green"], human_commits(root, name, head.get("브랜치", ""))])
        for _, rid in findings:
            n, _last = ids.get(rid, (0, ""))
            ids[rid] = (n + 1, name)

    states = {}
    for r in rows:
        states[r[1]] = states.get(r[1], 0) + 1
    order = ["완료", "검증 대기", "구현 중", "승인", "설계 전", "검증 실패", "환경 대기", "사용자 결정 대기"]
    dist = " · ".join(f"{k} {states[k]}" for k in sorted(states, key=lambda k: (order.index(k) if k in order else len(order), k)))
    out = [f"# 기능 지표 — feature.md {len(feats)}개 · 옛 형식 {old}개", "", f"상태: {dist or '없음'}", "", "## 기능별"]
    out += table(["기능", "상태", "날짜", "플러그인", "모드", "모델", "토큰(메인 / 리뷰)", "🔴", "🟡", "🟢", "사람 수정 커밋"], rows, limit)
    id_rows = sorted(([k, n, last] for k, (n, last) in ids.items()), key=lambda r: (-r[1], r[0]))
    out += ["", "## 규칙 ID별"]
    out += table(["ID", "횟수", "마지막 기능"], id_rows, limit)
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    sys.exit(main(sys.argv[1:]))
