# 로블록스 프로젝트 폴더 구조 (제안)

> `/zoe-pipeline:init`이 `engine: roblox` 프로젝트에 **제안**한다. 만들기는 사용자 확인 뒤. 이미 코드가 있는 프로젝트는 옮기지 않고 계획만 낸다 — 폴더를 옮기면 Rojo 프로젝트 파일의 `$path`도 같이 바뀌어야 해서 따로 작업으로 한다.
> 출처: 1.6.0 지시문. 폴더 · 파일 이름은 `rojo init` place 템플릿(github.com/rojo-rbx/rojo `assets/project-templates/place`, 2026-12-15 확인). 문서 주인 표는 `unity-layout.md`와 같다.

## 한눈에

```
<프로젝트>/
├─ CLAUDE.md              프로젝트 전체 규칙 · 폴더별 CLAUDE.md 안내
├─ TODO.md                범위 밖 발견 (W-005)
├─ README.md
├─ default.project.json   Rojo 프로젝트 파일 (디스크 폴더 → Studio 서비스 매핑)
├─ selene.toml            린트 설정 (`std = "roblox"`)
├─ stylua.toml            서식 설정 (쓰면)
├─ <도구 고정 파일>        Rokit이 도구 버전을 고정하는 파일 (이름은 세팅 보고에서 확인 필요)
├─ Docs/
│  ├─ CLAUDE.md           기획 요약 · 확정된 것 · 문서 관리
│  ├─ features/<기능>/    feature.md · work.md(커밋 안 함) · preview/ · eli5/ (W-010)
│  ├─ rules/              도메인 규칙 파일 (쓰는 프로젝트만)
│  └─ systems/            시스템 카탈로그 (work.md "영향 범위" 근거)
└─ src/                   스크립트 원본 (Studio가 아니라 여기가 원본)
   ├─ CLAUDE.md           코드 규칙: 역할 분담 · 정적 확인 · 설계 관례 · 구조 요약
   ├─ server/             → ServerScriptService (프로젝트 파일의 "Server") — 클라이언트에 복제 안 됨
   ├─ client/             → StarterPlayer.StarterPlayerScripts ("Client")
   └─ shared/             → ReplicatedStorage ("Shared") — 서버 · 클라이언트 둘 다 읽음
```

## 나누는 기준

| 폴더 | 들어가는 것 | 들어가지 않는 것 |
|---|---|---|
| `src/server/` | 서버만 쓰는 코드 · 판정(점수 · 재화 · 보상, C-025) | 클라이언트가 require할 모듈 |
| `src/client/` | 입력 · 화면 · 연출 등 플레이어 쪽 코드 | 판정 · 서버 전용 데이터 (C-026) |
| `src/shared/` | 양쪽이 다 쓰는 모듈 · 상수 · 타입 | 서버만 쓰는 것 (플레이어가 읽을 수 있다, C-026) |
| `Docs/features/<기능>/` | 기능 하나의 기록 | 여러 기능이 쌓이는 단일 로그 |

- 파일 이름 규약(Rojo): `*.server.luau` = Script, `*.client.luau` = LocalScript, 나머지 `*.luau` = ModuleScript, 폴더 안 `init.*.luau`는 그 폴더 자체. `*.meta.json`은 속성을 적는 Rojo 파일이라 원본이다 (커밋한다)
- 서버 전용 에셋 · 데이터가 생기면 ServerStorage 매핑을 프로젝트 파일에 더한다 (init 템플릿에는 없음)
- Studio에서 만든 인스턴스 · 배치 · UI는 place에 있다. 디스크로 옮길지는 기능마다 정하고 feature.md `## 결정`에 적는다
- CLAUDE.md는 **루트 · `Docs/` · `src/`** 세 곳. 루트 CLAUDE.md는 짧게 두고 폴더별 파일을 안내한다

## git 무시 대상

`rojo init`이 만드는 무시 목록(템플릿 `gitignore.txt`)에 기능 작업 메모 한 줄을 더한다. 제안만 하고 파일은 사용자 확인 뒤 고친다.

```
# Project place file
/<프로젝트>.rbxlx

# Roblox Studio lock files
/*.rbxlx.lock
/*.rbxl.lock

sourcemap.json

Docs/features/*/work.md
```

- `rojo build`로 만든 place 파일(`.rbxl` · `.rbxlx`)은 산출물이다. 이름이 템플릿과 다르면 그 이름을 더한다
- 로컬 설정(편집기 설정 등)은 프로젝트에서 쓰는 것이 생기면 더한다 (확인 필요)

## 문서 주인

문서마다 누가 주인인지 정해 두면, 사람은 자기 몫만 읽고 검토한다 (`unity-layout.md`와 같은 기준, CLAUDE.md 자리만 세 곳).

| 주인 | 문서 | 사람이 하는 일 |
|---|---|---|
| **사람 검토** | feature.md `## 결정` 절, 규칙 파일, CLAUDE.md (루트 · `Docs/` · `src/`), 도메인 규칙 파일, Rojo 프로젝트 파일 매핑 | 읽고 확정한다. AI가 초안을 써도 확정은 사람 |
| **AI 관리** | feature.md 나머지(머리 칸 · 수정 파일 · 지적 · learn), work.md(커밋 안 함), TODO.md, 보고서, 설명 페이지(`eli5/`) · 미리보기(`preview/`) | 필요할 때 읽는다. 내용 관리는 AI. 판단은 보는 페이지에서 |

## 도메인 규칙 파일

`unity-layout.md` `## 도메인 규칙 파일`과 같다 (`Docs/rules/<도메인>.md`, 머리 `문서 성격:` · `읽는 시점:`). 연결 예: `src/CLAUDE.md`에 "Remote를 만들거나 고치기 전에 `Docs/rules/Network.md`를 읽는다"
