#!/usr/bin/env python3
"""zoe-pipeline Unity YAML 읽기 도구 (읽기 전용): 클립 · 프리팹 · 씬 YAML을 통째로 읽지 않고 필요한 부분만 짧은 표로 낸다.

사용:
  python tools/unity-yaml.py clip <클립.anim | 모델.fbx.meta> [...]   애니메이션 이벤트 (이름 · 함수 · Int/Float/String · 시각)
  python tools/unity-yaml.py tree <프리팹 | 씬> [--component 이름]   게임오브젝트 계층 · 컴포넌트, Variant면 덮어쓴 값
                                                                  --component: 그 컴포넌트(타입 · 스크립트 이름)의 직렬화 필드 값
  python tools/unity-yaml.py refs <GUID | 에셋 경로>                 GUID → 경로, 이 에셋을 참조하는 파일 목록
공통 옵션: --project <Unity 프로젝트 루트> (없으면 파일 위치에서 Assets · ProjectSettings가 있는 폴더를 찾음)
          --limit N (표 하나의 최대 줄 수, 기본 30. 넘으면 "N개 더")

편집 기능은 없다. 파일은 읽기만 한다 (에셋 수정은 에디터 · Unity CLI로).
"""
import os
import re
import sys

LIMIT = 30
DOC_RE = re.compile(r"^--- !u!(\d+) &(-?\d+)( stripped)?")
KEY_RE = re.compile(r"""^('[^']*'|"[^"]*"|[^\s'"\-{\[][^:]*?|-[^\s][^:]*?):(?:\s+(.*))?$""")
YAML_EXT = {".prefab", ".unity", ".asset", ".mat", ".anim", ".controller", ".overridecontroller",
            ".playable", ".mask", ".lighting", ".spriteatlas", ".physicmaterial", ".physicsmaterial2d",
            ".preset", ".mixer", ".guiskin", ".fontsettings", ".terrainlayer", ".brush", ".flare",
            ".rendertexture", ".cubemap", ".signal", ".meta"}
SKIP_FIELDS = {"m_ObjectHideFlags", "m_CorrespondingSourceObject", "m_PrefabInstance", "m_PrefabAsset",
               "m_GameObject", "m_EditorHideFlags", "m_Script", "m_EditorClassIdentifier", "serializedVersion"}
BUILTIN = {1: "GameObject", 4: "Transform", 224: "RectTransform", 114: "MonoBehaviour", 1001: "PrefabInstance"}


# ---------- 파서 (Unity가 쓰는 YAML 부분집합만) ----------

def flow(text):
    """{a: 1, b: {c: 2}} 같은 한 줄 흐름 매핑 → dict. 실패하면 문자열 그대로."""
    s = text.strip()
    if s == "[]":
        return []
    if s == "{}":
        return {}
    if not (s.startswith("{") and s.endswith("}")):
        return unquote(s)
    body, out, depth, cur = s[1:-1], {}, 0, ""
    parts = []
    for ch in body:
        if ch in "{[":
            depth += 1
        elif ch in "}]":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(cur)
            cur = ""
        else:
            cur += ch
    if cur.strip():
        parts.append(cur)
    for p in parts:
        if ":" not in p:
            return s
        k, v = p.split(":", 1)
        out[k.strip()] = flow(v)
    return out


def unquote(s):
    if len(s) >= 2 and s[0] == s[-1] and s[0] in "'\"":
        return s[1:-1]
    return s


def is_item(t):
    return t == "-" or t.startswith("- ")


def parse_node(toks, i, ind):
    if is_item(toks[i][1]):
        return parse_list(toks, i, ind)
    return parse_map(toks, i, ind)


def take_scalar(toks, i, ind, first):
    """값 뒤에 더 깊게 들여 쓴 줄은 이어지는 문자열."""
    parts = [first]
    while i < len(toks) and toks[i][0] > ind:
        parts.append(toks[i][1])
        i += 1
    return flow(" ".join(parts)), i


def parse_map(toks, i, ind):
    d = {}
    while i < len(toks) and toks[i][0] == ind and not is_item(toks[i][1]):
        m = KEY_RE.match(toks[i][1])
        if not m:
            i += 1
            continue
        key, rest = unquote(m.group(1)), (m.group(2) or "")
        i += 1
        if rest == "":
            if i < len(toks) and (toks[i][0] > ind or (toks[i][0] == ind and is_item(toks[i][1]))):
                d[key], i = parse_node(toks, i, toks[i][0])
            else:
                d[key] = ""
        else:
            d[key], i = take_scalar(toks, i, ind, rest)
    return d, i


def parse_list(toks, i, ind):
    lst = []
    while i < len(toks) and toks[i][0] == ind and is_item(toks[i][1]):
        body = toks[i][1][1:].lstrip()
        if body == "":
            i += 1
            if i < len(toks) and toks[i][0] > ind:
                v, i = parse_node(toks, i, toks[i][0])
            else:
                v = ""
        elif KEY_RE.match(body) and not body.startswith("{"):
            sub = ind + (len(toks[i][1]) - len(body))
            toks[i] = (sub, body)
            v, i = parse_map(toks, i, sub)
        else:
            i += 1
            v, i = take_scalar(toks, i, ind, body)
        lst.append(v)
    return lst, i


def load_docs(path):
    """→ [(classID, fileID, stripped, 타입 이름, 본문 dict)]"""
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.read().replace("\r", "").split("\n")
    docs, cur = [], None
    for line in lines:
        m = DOC_RE.match(line)
        if m:
            cur = [int(m.group(1)), m.group(2), bool(m.group(3)), []]
            docs.append(cur)
        elif line.startswith("%") or not line.strip():
            continue
        elif cur is None:
            cur = [0, "0", False, []]  # .meta처럼 문서 구분 줄이 없는 파일
            docs.append(cur)
            cur[3].append(line)
        else:
            cur[3].append(line)
    out = []
    for cid, fid, stripped, body in docs:
        toks = [(len(l) - len(l.lstrip(" ")), l.strip()) for l in body]
        d, _ = parse_map(toks, 0, toks[0][0]) if toks else ({}, 0)
        tname = next(iter(d), BUILTIN.get(cid, str(cid)))
        if cid == 0:  # .meta: 가져오기 설정(…Importer) 블록이 본문
            tname = next((k for k, v in d.items() if k.endswith("Importer") and isinstance(v, dict)), tname)
        out.append((cid, fid, stripped, tname, d.get(tname, {}) if isinstance(d.get(tname), dict) else d))
    return out


# ---------- 프로젝트 · GUID ----------

def project_root(start, given):
    if given:
        return given
    p = os.path.abspath(start if os.path.isdir(start) else os.path.dirname(start))
    while True:
        if os.path.isdir(os.path.join(p, "Assets")) and os.path.isdir(os.path.join(p, "ProjectSettings")):
            return p
        up = os.path.dirname(p)
        if up == p:
            return os.getcwd()
        p = up


def walk_assets(root):
    for top in ("Assets", "Packages"):
        base = os.path.join(root, top)
        for dp, dn, fn in os.walk(base):
            dn[:] = [d for d in dn if not d.startswith(".")]
            for n in fn:
                yield os.path.join(dp, n)


def meta_guid(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as f:
            for _ in range(4):
                m = re.match(r"guid:\s*([0-9a-f]{32})", f.readline())
                if m:
                    return m.group(1)
    except OSError:
        pass
    return None


class Guids:
    def __init__(self, root):
        self.root, self.map = root, None

    def path(self, guid):
        if not guid:
            return None
        if self.map is None:
            self.map = {}
            for p in walk_assets(self.root):
                if p.endswith(".meta"):
                    g = meta_guid(p)
                    if g:
                        self.map[g] = rel(p[:-5], self.root)
        return self.map.get(guid)


def rel(p, root):
    return os.path.relpath(p, root).replace("\\", "/")


# ---------- 출력 ----------

def table(head, rows, limit):
    out = ["| " + " | ".join(head) + " |", "|" + "---|" * len(head)]
    for r in rows[:limit]:
        out.append("| " + " | ".join(cell(c) for c in r) + " |")
    if len(rows) > limit:
        out.append(f"… {len(rows) - limit}개 더 (--limit로 늘림)")
    return "\n".join(out)


def cell(v):
    s = short(v)
    return s.replace("|", "\\|") if s != "" else " "


def short(v, n=80):
    if isinstance(v, dict):
        if set(v) >= {"fileID"} and len(v) <= 3:
            s = f"fileID {v['fileID']}" + (f" guid {v['guid']}" if "guid" in v else "")
        else:
            s = "{" + ", ".join(f"{k}: {short(x, 20)}" for k, x in v.items()) + "}"
    elif isinstance(v, list):
        s = f"[{len(v)}개]" + ("" if not v else " " + short(v[0], 40) + (" …" if len(v) > 1 else ""))
    else:
        s = str(v)
    return s if len(s) <= n else s[: n - 1] + "…"


# ---------- clip ----------

def cmd_clip(paths, opt):
    out = []
    for path in paths:
        docs = load_docs(path)
        for cid, fid, _, tname, d in docs:
            if tname == "AnimationClip":
                rate = float(d.get("m_SampleRate") or 60)
                settings = d.get("m_AnimationClipSettings") or {}
                stop = settings.get("m_StopTime", "?")
                rows = []
                for e in d.get("m_Events") or []:
                    t = float(e.get("time", 0))
                    rows.append([e.get("time"), f"{t * rate:g}", e.get("functionName"),
                                 e.get("intParameter"), e.get("floatParameter"), e.get("data", "")])
                out.append(f"## {d.get('m_Name', os.path.basename(path))} — 길이 {stop}초 · {rate:g} fps · 이벤트 {len(rows)}개")
                out.append(table(["시각(초)", "프레임", "함수", "Int", "Float", "String"], rows, opt["limit"]))
            elif tname == "ModelImporter":
                clips = ((d.get("animations") or {}).get("clipAnimations")) or []
                for c in clips:
                    first, last = float(c.get("firstFrame", 0)), float(c.get("lastFrame", 0))
                    rows = []
                    for e in c.get("events") or []:
                        t = float(e.get("time", 0))
                        rows.append([e.get("time"), f"{first + t * (last - first):g}", e.get("functionName"),
                                     e.get("intParameter"), e.get("floatParameter"), e.get("data", "")])
                    out.append(f"## {c.get('name')} (모델 가져오기 설정) — 프레임 {first:g}~{last:g} · 이벤트 {len(rows)}개 · 시각은 0~1 정규화")
                    out.append(table(["시각(0~1)", "프레임", "함수", "Int", "Float", "String"], rows, opt["limit"]))
    if not out:
        out.append("애니메이션 클립 · 모델 가져오기 설정을 찾지 못함")
    print("\n\n".join(out))


# ---------- tree ----------

def script_name(d, guids):
    s = d.get("m_Script")
    if isinstance(s, dict):
        p = guids.path(s.get("guid"))
        if p:
            return os.path.splitext(os.path.basename(p))[0]
        return f"스크립트 {s.get('guid', '?')[:8]}"
    return "MonoBehaviour"


def comp_name(doc, guids):
    cid, _, _, tname, d = doc
    return script_name(d, guids) if tname == "MonoBehaviour" else tname


def flatten(v, prefix="", depth=0):
    if isinstance(v, dict) and depth < 2 and not (set(v) >= {"fileID"} and len(v) <= 3):
        for k, x in v.items():
            if k in SKIP_FIELDS:
                continue
            yield from flatten(x, f"{prefix}{k}.", depth + 1)
    else:
        yield prefix[:-1], v


def source_index(guid, guids, depth=0):
    """원본 프리팹 fileID → (컴포넌트 이름, 게임오브젝트 이름). 원본 안의 중첩 프리팹도 따라간다
    (중첩 대상의 fileID = (인스턴스 fileID XOR 중첩 원본 fileID) & 0x7FFFFFFFFFFFFFFF)."""
    p = guids.path(guid)
    if not p:
        return None, {}
    full = os.path.join(guids.root, p)
    if not os.path.isfile(full) or depth > 3:
        return p, {}
    docs = load_docs(full)
    names = {doc[1]: doc[4].get("m_Name", "") for doc in docs if doc[3] == "GameObject"}
    idx = {}
    for doc in docs:
        cid, fid, stripped, tname, d = doc
        if tname == "PrefabInstance":
            _, sub = source_index((d.get("m_SourcePrefab") or {}).get("guid"), guids, depth + 1)
            renamed = {}
            for m in ((d.get("m_Modification") or {}).get("m_Modifications") or []):
                if m.get("propertyPath") == "m_Name":
                    renamed[str((m.get("target") or {}).get("fileID"))] = m.get("value", "")
            base = int(fid)
            for sfid, (comp, go) in sub.items():
                try:
                    key = str((base ^ int(sfid)) & 0x7FFFFFFFFFFFFFFF)
                except ValueError:
                    continue
                idx.setdefault(key, (comp, go))
            # 이름을 바꾼 게임오브젝트는 바뀐 이름으로
            for sfid, nm in renamed.items():
                for k, (comp, go) in list(idx.items()):
                    if sub.get(sfid) and go == sub[sfid][1]:
                        idx[k] = (comp, nm)
            continue
        if stripped:
            continue
        go = d.get("m_GameObject")
        goname = names.get(go.get("fileID")) if isinstance(go, dict) else d.get("m_Name", "")
        idx[fid] = (tname if tname == "GameObject" else comp_name(doc, guids), goname or "")
    return p, idx


def ref_text(v, by, gos, guids):
    """참조 값 → 에셋 경로 / 같은 파일 안 게임오브젝트 이름. 참조가 아니면 그대로."""
    if not (isinstance(v, dict) and "fileID" in v and len(v) <= 3):
        return v
    if str(v.get("fileID")) == "0":
        return "없음"
    if v.get("guid"):
        p = guids.path(v["guid"])
        return f"→ {p}" if p else v
    doc = by.get(str(v["fileID"]))
    if doc and doc[2]:
        inst = by.get(str((doc[4].get("m_PrefabInstance") or {}).get("fileID")))
        src = (doc[4].get("m_CorrespondingSourceObject") or {}).get("fileID")
        if inst:
            _, idx = source_index((inst[4].get("m_SourcePrefab") or {}).get("guid"), guids)
            comp, go = idx.get(str(src), (doc[3], "?"))
            return f"→ {go} ({comp}, 중첩 프리팹)"
    if doc:
        g = doc[4].get("m_GameObject") or {}
        go = gos.get(str(g.get("fileID"))) if isinstance(g, dict) else None
        name = go[4].get("m_Name", "") if go else doc[4].get("m_Name", "")
        return f"→ {name} ({doc[3]})"
    return v


def cmd_tree(path, opt):
    root = project_root(path, opt["project"])
    guids = Guids(root)
    docs = load_docs(path)
    by = {doc[1]: doc for doc in docs}
    want = (opt["component"] or "").lower()
    out = []

    # Variant · 프리팹 인스턴스의 덮어쓴 값
    instances = [doc for doc in docs if doc[3] == "PrefabInstance"]
    inst_rows = {}
    for cid, fid, _, _, d in instances:
        src = d.get("m_SourcePrefab") or {}
        spath, idx = source_index(src.get("guid"), guids)
        mod = d.get("m_Modification") or {}
        rows = []
        for m in mod.get("m_Modifications") or []:
            t = m.get("target") or {}
            comp, go = idx.get(t.get("fileID"), (f"fileID {t.get('fileID')}", ""))
            if want and want not in comp.lower():
                continue
            val = m.get("value", "")
            ref = m.get("objectReference") or {}
            if isinstance(ref, dict) and str(ref.get("fileID", "0")) != "0":
                rp = guids.path(ref.get("guid"))
                val = f"→ {rp}" if rp else f"→ {short(ref)}"
            rows.append([go, comp, m.get("propertyPath"), val])
        order = {}
        for r in rows:
            order.setdefault((r[0], r[1]), len(order))
        rows.sort(key=lambda r: order[(r[0], r[1])])
        parent = (mod.get("m_TransformParent") or {}).get("fileID", "0")
        inst_rows[fid] = (spath or f"guid {src.get('guid')}", rows, parent,
                          len(mod.get("m_RemovedComponents") or []), len(mod.get("m_AddedComponents") or []))

    # 계층
    gos = {doc[1]: doc for doc in docs if doc[3] == "GameObject" and not doc[2]}
    trs = [doc for doc in docs if doc[3] in ("Transform", "RectTransform") and not doc[2]]
    tr_of_go = {}
    for doc in trs:
        g = doc[4].get("m_GameObject") or {}
        tr_of_go[doc[1]] = g.get("fileID")
    children = {}
    roots = []
    for doc in trs:
        father = str((doc[4].get("m_Father") or {}).get("fileID", "0"))
        if father == "0":
            roots.append(doc[1])
        else:
            children.setdefault(father, []).append(doc[1])
    for ifid, (spath, rows, parent, *_rest) in inst_rows.items():
        key = "inst:" + ifid
        if str(parent) == "0":
            roots.append(key)
        else:
            children.setdefault(str(parent), []).append(key)
    # stripped Transform이 부모면 그 프리팹 인스턴스 아래로
    for doc in docs:
        if doc[2] and doc[3] in ("Transform", "RectTransform") and doc[1] in children:
            pi = str((doc[4].get("m_PrefabInstance") or {}).get("fileID", "0"))
            children.setdefault("inst:" + pi, []).extend(children.pop(doc[1]))

    lines, comp_docs = [], []

    def walk(node, depth):
        if node.startswith("inst:"):
            spath, rows, _, removed, added = inst_rows[node[5:]]
            extra = f", 컴포넌트 제거 {removed}" if removed else ""
            extra += f", 추가 {added}" if added else ""
            lines.append(f"{'  ' * depth}- [프리팹] {spath} (덮어쓴 값 {len(rows)}개{extra})")
            for c in children.get(node[5:] and node, []):
                walk(c, depth + 1)
            return
        go = gos.get(tr_of_go.get(node))
        if not go:
            return
        comps = []
        for c in go[4].get("m_Component") or []:
            ref = (c.get("component") or {}) if isinstance(c, dict) else {}
            cd = by.get(str(ref.get("fileID")))
            if cd:
                name = comp_name(cd, guids)
                comps.append(name)
                if want and want in name.lower():
                    comp_docs.append((go[4].get("m_Name", ""), name, cd))
        active = "" if str(go[4].get("m_IsActive", "1")) == "1" else " (꺼짐)"
        lines.append(f"{'  ' * depth}- {go[4].get('m_Name', '?')}{active} [{', '.join(comps)}]")
        for c in children.get(node, []):
            walk(c, depth + 1)

    for r in roots:
        walk(r, 0)

    out.append(f"## {rel(os.path.abspath(path), root)} — 게임오브젝트 {len(gos)}개 · 프리팹 인스턴스 {len(inst_rows)}개")
    shown = lines[: opt["limit"]]
    out.append("\n".join(shown) + (f"\n… {len(lines) - len(shown)}개 더 (--limit로 늘림)" if len(lines) > len(shown) else ""))

    is_variant = not gos and len(inst_rows) == 1
    # 덮어쓴 값 표: Variant는 늘, 씬 · 일반 프리팹의 인스턴스는 --component를 줬을 때 값이 있는 것만
    shown_inst = [(spath, rows) for spath, rows, *_r in inst_rows.values() if is_variant or (want and rows)]
    for spath, rows in shown_inst[: opt["limit"]]:
        title = "Variant 원본" if is_variant else "프리팹 인스턴스"
        out.append(f"## {title} {spath} — 덮어쓴 값" + (f" ({opt['component']})" if want else ""))
        out.append(table(["게임오브젝트", "컴포넌트", "속성", "값"], rows, opt["limit"]) if rows else "(없음)")
    if len(shown_inst) > opt["limit"]:
        out.append(f"… 덮어쓴 값 표 {len(shown_inst) - opt['limit']}개 더 (--limit로 늘림)")

    if want:
        # Variant에 직접 붙은(추가된) 컴포넌트도 본다
        for doc in docs:
            if doc[3] == "MonoBehaviour" and not doc[2] and doc[1] not in [c[2][1] for c in comp_docs]:
                name = comp_name(doc, guids)
                if want in name.lower() and not (doc[4].get("m_GameObject") or {}).get("fileID") in gos:
                    comp_docs.append(("(추가된 컴포넌트)", name, doc))
        for goname, name, cd in comp_docs:
            rows = [[k, ref_text(v, by, gos, guids)] for k, v in flatten(cd[4])
                    if not (k == "m_Name" and v == "")]
            out.append(f"## {goname} / {name} — 직렬화 필드")
            out.append(table(["필드", "값"], rows, opt["limit"]))
        if not comp_docs and not any(r for _, r, *_x in inst_rows.values()):
            out.append(f"컴포넌트 \"{opt['component']}\"를 찾지 못함")
    print("\n\n".join(out))


# ---------- refs ----------

def cmd_refs(target, opt):
    root = project_root(target if os.path.exists(target) else ".", opt["project"])
    guids = Guids(root)
    if re.fullmatch(r"[0-9a-f]{32}", target):
        guid, path = target, guids.path(target)
    else:
        guid, path = meta_guid(target + ".meta"), rel(os.path.abspath(target), root)
        if not guid:
            print(f"{target}.meta에서 GUID를 찾지 못함")
            return
    needle = re.compile(r"guid:\s*" + guid)
    rows = []
    for p in walk_assets(root):
        ext = os.path.splitext(p)[1].lower()
        if ext not in YAML_EXT or (path and rel(p, root) in (path, path + ".meta")):
            continue
        try:
            with open(p, encoding="utf-8", errors="replace") as f:
                n = len(needle.findall(f.read()))
        except OSError:
            continue
        if n:
            rows.append([rel(p, root), n])
    rows.sort()
    print(f"## {guid} → {path or '(경로 못 찾음)'} — 참조하는 파일 {len(rows)}개")
    print(table(["파일", "횟수"], rows, opt["limit"]) if rows else "(없음)")


# ---------- main ----------

def main(argv):
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    opt = {"limit": LIMIT, "project": None, "component": None}
    args, i = [], 0
    while i < len(argv):
        a = argv[i]
        if a in ("--limit", "--project", "--component") and i + 1 < len(argv):
            opt[a[2:]] = int(argv[i + 1]) if a == "--limit" else argv[i + 1]
            i += 2
            continue
        args.append(a)
        i += 1
    if len(args) < 2 or args[0] not in ("clip", "tree", "refs"):
        print(__doc__.strip())
        return 1
    cmd, rest = args[0], args[1:]
    if cmd == "clip":
        cmd_clip(rest, opt)
    elif cmd == "tree":
        cmd_tree(rest[0], opt)
    else:
        cmd_refs(rest[0], opt)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except BrokenPipeError:  # | head 처럼 앞에서 끊어도 조용히
        sys.exit(0)
