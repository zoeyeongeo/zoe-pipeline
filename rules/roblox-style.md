# Roblox Luau 코드 규칙 (C)

> 출처: 1.6.0 지시문 (로블록스 최소 지원). 나머지 로블록스 규칙은 실사용에서 같은 지적이 두 번 나올 때 넣는다 (설계 8-9 규칙 축적). 에셋 짝 파일(`roblox-assets.md`)은 규칙이 생길 때 만든다.
> 원본: 스크립트 원본은 Rojo가 매핑한 디스크의 Luau 파일이다. Studio에서 스크립트를 직접 고치지 않는다 (동기화로 덮어써짐). Studio에만 있는 것(인스턴스 · 속성 · 배치 · UI)은 Studio MCP로 다룬다.
> 확인(W-008): 컴파일 단계가 없다. 정적 확인은 타입 검사(luau-lsp)와 린트(selene)로 한다. 명령 · 연결 확인 순서는 guides/roblox-studio.md.
> 확인 못 할 때: Studio 꺼짐 · MCP 연결 안 됨 · `rojo serve` 꺼짐이면 feature.md `상태:`는 `환경 대기`, 못 한 행은 `미실행: <이유>`.

### C-025 클라이언트에서 온 값은 서버에서 검사한다
- 심각도: MUST
- 규칙: 클라이언트에서 온 값(RemoteEvent · RemoteFunction 인자)은 서버에서 타입 · 범위 · 소유 · 빈도를 검사한 뒤 쓴다. 점수 · 재화 · 보상 판정은 서버에서 한다. 클라이언트가 보낸 결과(얻은 점수 · 맞힌 대상)를 그대로 믿지 않는다
- 이유: 클라이언트 코드와 값은 플레이어가 바꿀 수 있다. Remote는 아무 빈도 · 아무 인자로 불릴 수 있다 (서버가 채우는 첫 인자 Player만 믿을 수 있음)
- 강제: 문서 → 리뷰
- 예외: 없음
- 출처: 1.6.0 지시문. Roblox 문서 "Security and cheat mitigation tactics" (create.roblox.com/docs/scripting/security/security-tactics, 2026-12-15 확인)

### C-026 서버 전용 코드는 클라이언트가 읽는 곳에 두지 않는다
- 심각도: SHOULD
- 규칙: 서버만 쓰는 코드 · 데이터는 클라이언트에 복제되는 곳(ReplicatedStorage · Workspace · StarterPlayer 등)에 두지 않는다. 서버 / 클라이언트 / 공용 폴더를 나누고, 공용 폴더에는 양쪽이 다 쓰는 것만 둔다. 폴더 이름은 templates/roblox-layout.md
- 이유: 클라이언트에 복제된 스크립트는 플레이어가 읽을 수 있다. ServerScriptService · ServerStorage는 클라이언트에 복제되지 않는다
- 강제: 문서 → 리뷰
- 예외: 없음
- 출처: 1.6.0 지시문. Roblox 문서 "Data model" (create.roblox.com/docs/projects/data-model, 2026-12-15 확인)
