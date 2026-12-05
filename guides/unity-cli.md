# Unity CLI — 콘솔 에러 확인

> 세션에 주입되지 않는다. Unity 에디터를 CLI로 다룰 때 읽는다.
> 출처: 1.2.1 (반격 히트스톱: 없는 옵션 `console --level`을 불러 그 자체가 콘솔 에러로 남음). 명령은 Unity CLI 1.0.1의 내장 스킬(`unity skill show`, `references/playmode-verification-loop.md`)에서 확인했다.

## 원칙

- **있는 명령만** 쓴다. 없는 명령 · 옵션을 부르면 실패한 명령이 에디터 콘솔에 Error로 남아, 확인하려던 에러와 섞인다
- 명령 이름 · 매개변수는 기억으로 쓰지 않고 연결된 에디터에 묻는다: `unity command console --help` (그룹의 명령 목록), `unity command console get --help` (매개변수). 에디터 버전에 따라 이름이 바뀐 적이 있다 (`get_console_logs` → `console` → `console get`)
- 명령에 넘기는 매개변수는 `--` 뒤에 둔다: `console get -- --level error`. `console --level`처럼 명령 이름 없이 옵션을 붙이지 않는다
- **콘솔을 비우지 않는다** (`console clear` 금지). 사용자가 고쳐 달라고 한 에러까지 지워진다. 대신 시작 전 커서를 저장하고 그 뒤 것만 읽는다

## 확인 순서

1. 작업 전 커서 저장 — `unity command console status` (커서 · 컴파일 실패 여부 · 개수만, 가벼움)
2. 컴파일 — `unity recompile` (컴파일 에러를 직접 보고, 경고는 `--strict`일 때만 실패)
3. 에러만 조회 — `unity command console get -- --since <커서> --level error`
   - `--level`은 최소 심각도(`log` · `warn` · `error`)라서 `error`면 에러 · 예외만
   - 커서가 없으면 `unity command console get -- --tail 50 --level error`

## 연결이 끊길 때

- 컴파일 · 플레이 모드 진입 중 도메인 리로드로 CLI 연결이 몇 초 끊기는 것은 정상이다. `unity command`는 자기 `--timeout` 안에서 다시 시도하고, `unity status --until-ready`로 준비될 때까지 기다릴 수 있다 — 직접 확인 루프를 만들지 않는다
- 60초가 넘도록 답이 없으면 A- 파일 안내(Unity 명령 대기)대로 멈추고 사용자에게 에디터 상태를 묻는다
- 계속 연결이 안 되면 `unity status`로 Safe Mode(컴파일 에러로 에디터가 안전 모드)인지 먼저 본다
