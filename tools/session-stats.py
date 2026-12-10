#!/usr/bin/env python3
"""zoe-pipeline 세션 진단: Claude Code 세션 JSONL 하나를 모델 없이 집계한다.

사용: python tools/session-stats.py <세션.jsonl> [--top N]
세션 기록 위치: ~/.claude/projects/<프로젝트 경로의 구분자를 -로 바꾼 이름>/<세션 id>.jsonl
서브에이전트 기록은 같은 이름 폴더의 subagents/*.jsonl 에서 자동으로 읽는다.

출력(마크다운 표):
- 요약: 걸린 시간(사람 입력·승인 대기 제외), API 호출 수, 토큰 합계(input · output · cache read · cache write)
- 컨텍스트 크기 추이(처음 · 중간 · 끝)
- 오래 걸린 도구 호출 상위 N개 (사람 승인·질문 대기는 빼고 따로 표시)
- 컨텍스트가 크게 뛴 API 호출 상위 N개 (직전 도구 결과와 함께)
- 서브에이전트: 종류 · 횟수 · 토큰 · 걸린 시간
- 대화에 들어간 이미지 수와 그 뒤 컨텍스트 증가
보고서·feature.md의 토큰 칸에는 이 출력을 그대로 붙인다 (모델이 JSONL을 읽지 않는다).
"""
import json
import os
import sys
from datetime import datetime

HUMAN_TOOLS = {"AskUserQuestion"}


def ts(s):
    return datetime.fromisoformat(s.replace("Z", "+00:00")) if s else None


def load(path):
    out = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            try:
                out.append(json.loads(line))
            except ValueError:
                pass
    return out


def ctx_size(u):
    return u.get("input_tokens", 0) + u.get("cache_read_input_tokens", 0) + u.get("cache_creation_input_tokens", 0)


def preview(name, inp):
    if not isinstance(inp, dict):
        return ""
    for k in ("command", "description", "file_path", "pattern", "url", "query", "prompt", "action", "text"):
        v = inp.get(k)
        if isinstance(v, str) and v:
            return " ".join(v.split())[:60]
    return " ".join(json.dumps(inp, ensure_ascii=False).split())[:60]


def parse(entries):
    """API 호출 · 도구 호출 · 사람 대기 · 이미지를 뽑는다."""
    calls = {}  # requestId → {t, usage, model, after}
    order = []
    tools = {}  # tool_use id → {name, prev, start, end, human}
    human_wait = 0.0
    images = []  # (ts, n)
    last_ts = None
    last_asst = None  # 사람 대기 = 마지막 응답 → 사람 입력
    last_result = ""  # 직전 도구 결과 이름(토큰 증가 원인 추정용)
    for d in entries:
        t = ts(d.get("timestamp"))
        typ = d.get("type")
        msg = d.get("message") if isinstance(d.get("message"), dict) else {}
        if typ == "assistant":
            rid = d.get("requestId") or msg.get("id")
            u = msg.get("usage") or {}
            if rid not in calls:
                # 모델 시간: 직전 기록(도구 결과·사람 입력) → 이 응답의 첫 기록
                wait = (t - last_ts).total_seconds() if t and last_ts else None
                calls[rid] = {"t": t, "usage": u, "model": msg.get("model", "?"), "after": last_result,
                              "wait": wait, "think": d.get("thinkingDurationMs")}
                order.append(rid)
            elif u:
                calls[rid]["usage"] = u
            for b in msg.get("content") or []:
                if isinstance(b, dict) and b.get("type") == "tool_use":
                    tools[b.get("id")] = {"name": b.get("name", "?"), "prev": preview(b.get("name"), b.get("input")),
                                          "start": t, "end": None, "human": b.get("name") in HUMAN_TOOLS}
        elif typ == "user":
            content = msg.get("content")
            origin = d.get("origin") or {}
            if isinstance(origin, dict) and origin.get("kind") == "human" and last_asst and t:
                human_wait += max(0.0, (t - last_asst).total_seconds())
            n_img = 0
            if isinstance(content, list):
                for b in content:
                    if not isinstance(b, dict):
                        continue
                    if b.get("type") == "image":
                        n_img += 1
                    if b.get("type") == "tool_result":
                        c = b.get("content")
                        if isinstance(c, list):
                            n_img += sum(1 for x in c if isinstance(x, dict) and x.get("type") == "image")
                        tu = tools.get(b.get("tool_use_id"))
                        if tu:
                            tu["end"] = t
                            pd = d.get("permissionDecision") or {}
                            if isinstance(pd, dict) and str(pd.get("source", "")).startswith("user"):
                                tu["human"] = True
                            last_result = tu["name"] + (" +이미지" if n_img else "")
            if n_img:
                images.append((t, n_img))
        if t and typ in ("assistant", "user"):
            last_ts = t
            if typ == "assistant":
                last_asst = t
    seq = [calls[r] for r in order]
    return seq, tools, human_wait, images


def dur(tu):
    if tu["start"] and tu["end"]:
        return (tu["end"] - tu["start"]).total_seconds()
    return None


def fmt_s(s):
    if s is None:
        return "?"
    s = int(round(s))
    return f"{s // 60}분 {s % 60:02d}초" if s >= 60 else f"{s}초"


def k(n):
    return f"{n / 1000:,.1f}k" if n >= 1000 else str(n)


def sum_usage(seq):
    keys = ("input_tokens", "output_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")
    return {kk: sum((c["usage"] or {}).get(kk, 0) for c in seq) for kk in keys}


def span(entries):
    tt = [ts(d.get("timestamp")) for d in entries if d.get("timestamp")]
    return (min(tt), max(tt)) if tt else (None, None)


def subagents(path):
    base = os.path.splitext(path)[0]
    sd = os.path.join(base, "subagents")
    rows = []
    if not os.path.isdir(sd):
        return rows
    for fn in sorted(os.listdir(sd)):
        if not fn.endswith(".jsonl"):
            continue
        p = os.path.join(sd, fn)
        meta = {}
        mp = p[:-len(".jsonl")] + ".meta.json"
        if os.path.exists(mp):
            try:
                with open(mp, encoding="utf-8") as f:
                    meta = json.load(f)
            except ValueError:
                pass
        ents = load(p)
        seq, _, _, _ = parse(ents)
        a, b = span(ents)
        u = sum_usage(seq)
        rows.append({"type": meta.get("agentType", "?"), "model": meta.get("model", "?"), "calls": len(seq),
                     "usage": u, "secs": (b - a).total_seconds() if a and b else None,
                     "peak": max((ctx_size(c["usage"]) for c in seq), default=0)})
    return rows


def list_sessions(folder):
    """세션 기록 폴더 → 최근 세션 목록 (어느 세션을 집계할지 고르게)."""
    rows = []
    for fn in os.listdir(folder):
        if fn.endswith(".jsonl"):
            p = os.path.join(folder, fn)
            rows.append((os.path.getmtime(p), os.path.getsize(p), fn))
    rows.sort(reverse=True)
    print("| 마지막 기록 | 크기 | 세션 |")
    print("|---|---|---|")
    for mt, size, fn in rows[:15]:
        print(f"| {datetime.fromtimestamp(mt):%Y-%m-%d %H:%M} | {size / 1e6:.1f}MB | {fn} |")
    return 0


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    path = argv[1]
    if os.path.isdir(path):
        return list_sessions(path)
    top =int(argv[argv.index("--top") + 1]) if "--top" in argv else 10
    entries = load(path)
    seq, tools, human_wait, images = parse(entries)
    a, b = span(entries)
    total = (b - a).total_seconds() if a and b else 0
    u = sum_usage(seq)
    sizes = [ctx_size(c["usage"]) for c in seq]
    out = []
    w = out.append
    w(f"# 세션 진단: {os.path.basename(path)}")
    w("")
    w("| 항목 | 값 |")
    w("|---|---|")
    w(f"| 전체 시간 | {fmt_s(total)} |")
    w(f"| 사람 입력 대기 (뺌) | {fmt_s(human_wait)} |")
    human_tool = sum(dur(t) or 0 for t in tools.values() if t["human"])
    w(f"| 사람 승인·질문 대기 (뺌) | {fmt_s(human_tool)} |")
    w(f"| 작업 시간 | {fmt_s(max(0.0, total - human_wait - human_tool))} |")
    w(f"| API 호출 | {len(seq)} |")
    w(f"| 도구 호출 | {len(tools)} (시간 합계 {fmt_s(sum(dur(t) or 0 for t in tools.values() if not t['human']))}) |")
    w(f"| input · output | {k(u['input_tokens'])} · {k(u['output_tokens'])} |")
    w(f"| cache read · cache write | {k(u['cache_read_input_tokens'])} · {k(u['cache_creation_input_tokens'])} |")
    if sizes:
        mid = sizes[len(sizes) // 2]
        w(f"| 컨텍스트 처음 · 중간 · 끝 · 최대 | {k(sizes[0])} · {k(mid)} · {k(sizes[-1])} · {k(max(sizes))} |")
    w("")
    # 도구 시간 상위
    rows = sorted(((dur(t), t) for t in tools.values() if not t["human"] and dur(t) is not None),
                  key=lambda x: -x[0])[:top]
    w(f"## 오래 걸린 도구 호출 상위 {top} (사람 대기 제외)")
    w("")
    w("| # | 시간 | 도구 | 내용(앞 60자) |")
    w("|---|---|---|---|")
    for i, (s, t) in enumerate(rows, 1):
        w(f"| {i} | {fmt_s(s)} | {t['name']} | {t['prev'].replace('|', '/')} |")
    by = {}
    for t in tools.values():
        if t["human"] or dur(t) is None:
            continue
        x = by.setdefault(t["name"], [0, 0.0])
        x[0] += 1
        x[1] += dur(t)
    w("")
    w("| 도구 | 횟수 | 합계 시간 |")
    w("|---|---|---|")
    for name, (n, s) in sorted(by.items(), key=lambda x: -x[1][1])[:top]:
        w(f"| {name} | {n} | {fmt_s(s)} |")
    w("")
    # 토큰 증가 상위
    jumps = []
    for i in range(1, len(seq)):
        jumps.append((sizes[i] - sizes[i - 1], i))
    jumps.sort(key=lambda x: -x[0])
    w(f"## 컨텍스트가 크게 뛴 호출 상위 {top}")
    w("")
    w("| # | 호출 | 증가 | 그때 크기 | 직전 도구 결과 |")
    w("|---|---|---|---|---|")
    for r, (dj, i) in enumerate(jumps[:top], 1):
        w(f"| {r} | {i + 1}/{len(seq)} | +{k(dj)} | {k(sizes[i])} | {seq[i]['after'] or '-'} |")
    w("")
    # 모델 응답 시간 (도구 결과 → 다음 응답 첫 기록). 생각 · 긴 출력 · 서버 대기가 여기 들어간다
    waits = [(c["wait"], i) for i, c in enumerate(seq) if c.get("wait") is not None]
    model_total = sum(x for x, _ in waits)
    w(f"## 오래 걸린 모델 응답 상위 {top} (합계 {fmt_s(model_total)})")
    w("")
    w("| # | 호출 | 시간 | output | 그때 크기 | 직전 도구 결과 |")
    w("|---|---|---|---|---|---|")
    for r, (x, i) in enumerate(sorted(waits, key=lambda y: -y[0])[:top], 1):
        c = seq[i]
        w(f"| {r} | {i + 1}/{len(seq)} | {fmt_s(x)} | {k((c['usage'] or {}).get('output_tokens', 0))} | "
          f"{k(sizes[i])} | {c['after'] or '-'} |")
    w("")
    # 서브에이전트
    subs = subagents(path)
    w("## 서브에이전트")
    w("")
    if subs:
        w("| 종류 | 모델 | API 호출 | 시간 | 최대 컨텍스트 | cache read | output |")
        w("|---|---|---|---|---|---|---|")
        for s in subs:
            w(f"| {s['type']} | {s['model']} | {s['calls']} | {fmt_s(s['secs'])} | {k(s['peak'])} | "
              f"{k(s['usage']['cache_read_input_tokens'])} | {k(s['usage']['output_tokens'])} |")
        agg = {}
        for s in subs:
            x = agg.setdefault(s["type"], [0, 0, 0.0])
            x[0] += 1
            x[1] += sum(s["usage"].values())
            x[2] += s["secs"] or 0
        w("")
        w("종류별 합계: " + ", ".join(f"{t} {n}회 · {k(tok)} 토큰 · {fmt_s(sec)}" for t, (n, tok, sec) in agg.items()))
    else:
        w("없음")
    w("")
    # 이미지
    w("## 이미지")
    w("")
    n_img = sum(n for _, n in images)
    if n_img:
        incs = []
        for t, n in images:
            # 이미지가 들어간 뒤 첫 호출의 증가
            for i, c in enumerate(seq):
                if c["t"] and t and c["t"] >= t and i > 0:
                    incs.append(sizes[i] - sizes[i - 1])
                    break
        w(f"대화에 들어간 이미지 {n_img}장 ({len(images)}번). 들어간 뒤 첫 호출 증가 합계 +{k(sum(incs))}, "
          f"평균 +{k(sum(incs) // max(1, len(incs)))}")
    else:
        w("없음")
    print("\n".join(out))
    return 0


if __name__ == "__main__":
    try:
        sys.stdout.reconfigure(encoding="utf-8")
    except AttributeError:
        pass
    sys.exit(main(sys.argv))
