# Rider에서 단계 커밋 보고 고치기 (`commit: steps`)

> `pipeline.json`의 `commit`이 `steps`인 프로젝트용. AI는 기능 브랜치(`feature/<기능>`)에서 구현 단계마다 `<type>(<기능>): [step N] <요약>`으로 커밋한다 (흐름은 `rules/commit.md` `commit: steps` 절). 그래서 작업 트리에는 **내가 고친 것만** 남는다.
> 메뉴 이름은 JetBrains Rider 공식 도움말(2026.3)에서 확인했다. 버전이 바뀌어 이름이 다르면 링크의 문서를 따른다. 세션에 주입되지 않는다.

## 1. 기능 전체 변경 보기 — 원래 브랜치와 비교

- 창 위쪽 VCS 위젯(브랜치 이름) 또는 Git 도구 창(Alt+9)의 Branches 칸에서 원래 브랜치를 고르고 **Compare with Current** → 기능 브랜치에만 있는 커밋 목록이 Git 도구 창 탭으로 열린다. Ctrl+A로 커밋을 모두 고르면 Changed Files 칸에 바뀐 파일 전체가 나온다
- 파일 단위로 보려면 같은 메뉴의 **Show Diff with Working Tree** → 파일을 골라 Ctrl+D
- 문서: [Compare branches](https://www.jetbrains.com/help/rider/Manage_branches.html#compare_branches) · [Compare a branch with the working tree](https://www.jetbrains.com/help/rider/Manage_branches.html#compare_branch_with_working_tree)

## 2. 단계 하나씩 보기 — Git 로그

- Git 도구 창(Alt+9)의 **Log** 탭. Commits 칸 검색창(Ctrl+L)에 `[step`이나 기능 이름을 넣으면 단계 커밋만 남고, **Branch** 필터로 기능 브랜치만 본다
- 커밋 하나를 고르면 **Changed Files** 칸에 그 단계에서 바뀐 파일이 나오고, 파일을 골라 Ctrl+D로 diff를 본다. 메시지의 `[step N]`이 feature.md 결정 · work.md 구현 단계 번호다
- 문서: [Log(Repository) 탭 — 커밋 거르기 · 바뀐 파일](https://www.jetbrains.com/help/rider/Log_Tab.html#CommitsPane) · [Changed Files](https://www.jetbrains.com/help/rider/Log_Tab.html#changedFiles)

## 3. 줄마다 어느 단계인지 — Git Blame

- 편집기 왼쪽 거터를 오른쪽 클릭 → **Annotate with Git Blame**. 줄마다 커밋 · 날짜 · 작성자가 붙고 커밋마다 색이 다르다. 주석 칸을 누르면 그 커밋으로 간다. 끄기는 같은 곳의 **Close Annotations**
- 고치려는 줄이 몇 번째 단계에서 왔는지 보고, 그 단계 커밋(2번)을 열어 같이 바뀐 줄을 확인한다
- 문서: [Annotate with Git Blame](https://www.jetbrains.com/help/rider/Investigate_changes.html)

## 4. 고친 뒤 — "고쳤어"라고 말하기

- 평소처럼 편집기에서 고친다 (탐색 · 리팩터링 · 디버거 그대로). AI 작업은 이미 커밋되어 있어서, 왼쪽 **Commit** 도구 창의 변경 목록과 거터의 변경 표시(change marker)에는 **내가 고친 것만** 뜬다
- 대화에 "고쳤어"라고 말한다. AI는 작업 트리에서 내가 고친 파일을 찾아 다시 읽고, 내가 바꾼 줄은 되돌리거나 덮어쓰지 않는다 (같은 줄을 바꿔야 하면 먼저 묻는다)
- 내 수정은 AI가 커밋하지 않는다. 직접 커밋하거나 AI에게 맡기면 `[step N]` 없는 메시지로 커밋된다 → `tools/feature-stats.py`의 "사람 수정 커밋 수"
- 기능이 끝나면 AI가 원래 브랜치로 합치는 한 줄 명령을 준다. 합치기 · push는 내가 한다
- 문서: [Commit 도구 창](https://www.jetbrains.com/help/rider/Commit_and_push_changes.html#commit_tool_window) · [파일 diff 보기](https://www.jetbrains.com/help/rider/Comparing_File_Versions.html)
