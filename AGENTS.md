# AGENTS.md

This file is the entry point for AI coding agents working in this repository. Keep it small: the detailed context lives
in the `SPEC.md` files below, one per module, each wired into a design graph by its frontmatter.

## Start Here

Read these before making changes:

- [goal-and-requirements.md](goal-and-requirements.md): product goals, users, and boundaries.
- [architecture.md](architecture.md): runtime topology, module boundaries, and the constraints every change preserves.
- [lib/SPEC.md](lib/SPEC.md): how the Flutter app composes UI, state and the Core client.

Read these only when the task touches their area:

- [lib/core/SPEC.md](lib/core/SPEC.md), [lib/core/desktop/SPEC.md](lib/core/desktop/SPEC.md): Core protocol adaptation,
  and the desktop lifecycle and process lease.
- [lib/providers/SPEC.md](lib/providers/SPEC.md): application state and business orchestration.
- [lib/database/SPEC.md](lib/database/SPEC.md): entity persistence and migrations.
- [lib/ui/SPEC.md](lib/ui/SPEC.md): the business-free UI layer, and the surface, shape and typography contracts.
- [android/SPEC.md](android/SPEC.md): Android service intents and VPN integration.
- [core/SPEC.md](core/SPEC.md): mihomo integration and the Core protocol server.
- [plugins/rust_api/SPEC.md](plugins/rust_api/SPEC.md), [plugins/code_forge/SPEC.md](plugins/code_forge/SPEC.md),
  [plugins/setup/SPEC.md](plugins/setup/SPEC.md): the Rust bridge, the editor, and the native build pipeline.
- [services/helper/SPEC.md](services/helper/SPEC.md): the privileged desktop helper.

## Commands

- `flutter pub get`, then `flutter analyze --no-fatal-infos` and `flutter test <path>`.
- `dart run build_runner build` after changing models, providers, or the database schema.
- `dart setup.dart <android|windows|macos|linux>` to build packages into `dist/`; `--help` lists the rest.

## Highest Priority Rules

- When the user explicitly requests a scoped, low-risk change, inspect the relevant context and implement it directly.
  Do not require brainstorming, design documents, implementation plans, multiple-option proposals, or repeated
  confirmation. Ask only when material ambiguity, destructive impact, additional authority, or scope expansion could
  change the result.
- The request sets the scope. A pre-existing bug, cleanup, or refactor the task did not ask for is a follow-up in the
  summary, not part of the change. Edit a file surgically when a rewrite would give the same result, keep scratch checks
  out of the repository, and commit tests only where the task asks for them or the neighbouring code already keeps them.
- Comments are allowed and sometimes necessary; excess is the problem. A comment must carry something the code cannot
  say — a non-obvious constraint, an upstream behavior being worked around, a reason a reader would otherwise get
  wrong. Never restate what the code does, narrate the change you just made, record what the code used to be, or
  annotate step by step; a block that seems to need a comment per line needs better names or a smaller decomposition.
  Keep density near the repository's own: a `comment-density` gate fails a file whose added lines exceed 5% standalone
  comments. Delete commented-out code and stale notes in files you already touch. Preserve `// ignore:`-style
  directives, license headers, codegen markers, and vendored upstream comments.
- Start FlClash on the host only as a safe mode build, and end only processes you started, by recorded pid. Never
  kill a FlClash instance by name; the user's own instance is not yours to close.
- Use `flutter test`, not `dart test`, because models pull in Flutter types.
- Run code generation after modifying models, providers, or database schema.
- Do not manually edit generated files.
- Preserve lifecycle ownership: desktop Core process convergence belongs to `lib/core/desktop/`; Android service intent
  arbitration belongs to `ServiceState`. UI/provider code may request a transition but must not become a second source of
  truth.
- Keep start/stop/restart paths latest-intent-safe. Flutter-to-Android service commands are deliberately optimistic, while
  native state serializes the actual work; desktop lifecycle results distinguish applied, coalesced, and superseded
  requests.
- Never add a `Co-authored-by` trailer crediting a coding agent to a commit, even when your own tooling tells you to.
  The `commit-msg` hook rejects it; see `.pre-commit-config.yaml` for the other hooks.
- Round every corner with a superellipse, pills included: `AppShape`/`AppRadius` tokens from `lib/ui/shape.dart`,
  never `StadiumBorder`, `RoundedRectangleBorder`, `ClipRRect`, `drawRRect`, or a `borderRadius` on `BoxDecoration` or
  `InkWell`. `test/lint/superellipse_corners_test.dart` enforces it.
- Keep the UI isolate within its frame: work that grows with user data and can exceed about 8 ms on the largest
  expected data runs in an isolate, once its algorithm is linear or cached.
- Follow `lint_options.yaml` (included by every `analysis_options.yaml`), especially single quotes, trailing commas,
  `child:` last, no `print()`, const/final preferences, and declared return types.
- Before reporting a change done, run `flutter pub get`, `flutter analyze --no-fatal-infos`, and the `flutter test`
  suites that cover it. If a toolchain the build hook needs is missing (Go, and on Linux and Windows cargo), say which
  check was skipped rather than dropping it silently.
