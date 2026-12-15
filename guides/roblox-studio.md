# 로블록스 — Rojo · Studio 연결과 확인

> 세션에 주입되지 않는다. `engine: roblox` 프로젝트에서 조사 · 확인을 시작할 때 읽는다.
> 출처: 1.6.0 지시문. 사실은 공식 문서로 확인했다 (2026-12-15): Rojo v7 문서(rojo.space/docs/v7 — new-game · sync-details · project-format), luau-lsp README(github.com/JohnnyMorganz/luau-lsp), selene 문서(kampfkarren.github.io/selene — cli/usage · roblox), StyLua README(github.com/JohnnyMorganz/StyLua), Rokit README(github.com/rojo-rbx/rokit), Roblox 문서(create.roblox.com/docs — studio/mcp · studio/testing-modes). "확인 필요"는 문서에서 찾지 못한 것이다.

## 원칙

- **원본은 디스크**. 스크립트는 Rojo가 매핑한 `src/` 아래 Luau 파일을 고친다. Studio 안의 스크립트를 고치면 다음 동기화 때 덮어써진다
- **명령은 기억으로 쓰지 않는다**. 옵션은 그 도구의 `--help`로 확인한다. 도구 버전은 프로젝트의 Rokit 고정 파일이 기준이다
- **Studio MCP 도구 목록은 기억으로 쓰지 않는다**. 연결된 서버가 알려 주는 목록에서 고른다
- 세팅 지시문 보고에 실제 명령이 나오면 아래 `정적 확인` 칸을 그 명령으로 바꾼다

## 연결 확인 순서

조사 첫머리에 한 번 (templates/work.md `## 연관 시스템`). 인스턴스 · 속성 · 배치 값을 재야 하는데 하나라도 안 되면 일찍 알린다.

1. `rojo serve` 실행 중 — 프로젝트 루트에서 사용자가 띄운다. 기본 주소는 `localhost`, 포트 `34872` (프로젝트 파일 `servePort` · `--port`로 바뀔 수 있음)
2. Studio 플러그인 연결 — Studio의 Rojo 플러그인에서 Connect. 연결되면 디스크 변경이 Studio에 들어간다
3. Studio MCP 연결 — Studio에서 Studio를 MCP 서버로 켜 두었고(Assistant 메뉴의 MCP 서버 관리), 이 세션에서 그 서버의 도구가 보이는지. 보이면 Studio 상태를 묻는 도구로 연결된 place가 이 프로젝트인지 본다

## 정적 확인

컴파일 단계가 없다. 아래 둘이 W-008의 자동 검증 자리다. 둘 다 통과해도 플레이 동작은 확인되지 않은 것이다.

| 무엇 | 명령 | 설정 · 비고 |
|---|---|---|
| 타입 검사 | `luau-lsp analyze <폴더>` | 옵션(정의 파일 · sourcemap 지정)은 확인 필요 — README가 `luau-lsp --help`를 보라고만 한다. DataModel 경로를 풀려면 Rojo sourcemap이 필요하다 (`rojo sourcemap ... --output sourcemap.json`, 정확한 인자 확인 필요) |
| 린트 | `selene src` | `selene.toml`에 `std = "roblox"`. 로블록스 표준 라이브러리는 자동 생성 |
| 서식 (쓰면) | `stylua --check src` | 고칠 곳이 있으면 diff를 내고 종료 코드 1. 설정 `stylua.toml` 또는 `.stylua.toml` |

- 도구 설치 · 버전 고정: Rokit (`rokit init` · `rokit add` · `rokit install`). 고정 파일 이름은 확인 필요
- 결과는 work.md 완료 조건 표에 명령 · 종료 코드 · 오류 개수로 적는다

## 플레이 확인

- 서버와 클라이언트가 함께 관여하는 기능(Remote · 복제 · 다른 플레이어에게 보이는 것)은 Studio 테스트 모드 **Server & Clients**(여러 클라이언트 시뮬레이션)로 확인한다. 클라이언트 수는 보통 1~2개, 최대 8개
- `시연` 행은 AI가 `통과`로 채우지 않는다. `미실행: 사용자 확인 대기`로 두고 사용자 답이 근거다 (templates/work.md)

**통과로 치지 않는 것** (templates/work.md 목록에 더해서)
- 정적 확인(타입 검사 · 린트) 통과를 플레이 동작 통과로 봄
- 서버 · 클라이언트 경계가 있는 기능을 한 명 플레이만으로 통과로 봄

## 응답이 없을 때

| 보이는 것 | 가능한 원인 | 먼저 할 것 |
|---|---|---|
| `rojo serve` 꺼짐 (디스크에서 고친 것이 Studio에 안 들어옴, 플러그인이 접속 실패) | 서버를 안 띄움 · 다른 폴더에서 띄움 · 포트가 다름 | 사용자에게 프로젝트 루트에서 `rojo serve`를 띄워 달라고 한 줄. 포트가 다르면 프로젝트 파일 `servePort` 확인 |
| 플러그인 연결 끊김 | Studio 재시작 · place를 다시 엶 · 서버 재시작 | 사용자에게 플러그인에서 다시 Connect를 부탁 (누르는 것은 사용자) |
| MCP 연결 안 됨 (세션에 Studio 도구가 없음 · 호출이 실패) | Studio에서 MCP 서버를 안 켬 · 클라이언트 설정 누락 · 다른 place에 연결 | Studio의 MCP 서버 설정과 이 세션의 MCP 연결 상태를 사용자에게 한 줄 질문 |
| Studio 꺼짐 | — | 사용자에게 알림. 정적 확인은 계속할 수 있다 |

- **도구가 안 보인다 ≠ 설치 안 됨**. 연결 문제로 Rojo · 플러그인 · 도구를 다시 설치하거나 버전을 바꾸지 않는다
- **연결됐다 ≠ 기능이 검증됐다**. 연결은 검증을 시작할 수 있다는 뜻뿐이다
- 못 한 것은 완료 조건 표에 `미실행: <꺼진 것>`, feature.md `상태:`는 `환경 대기` (1.5.0 그대로). 정적 확인으로 대신 본 것은 `미실행: Studio 꺼짐 (대신 <명령> 오류 0)` — 완료 조건을 채우지 않는다
