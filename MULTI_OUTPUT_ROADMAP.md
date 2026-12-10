# Multi-Output Canvas: engineering roadmap

> Working design document for the experimental fork. The product name is provisional.
> This document does not claim that multi-session behavior is implemented.

## Product goal

Replace the current one-canvas-per-dock workflow with one OBS dock that manages multiple independent production sessions. Each session may be idle, recording, or streaming, with its own canvas resolution, scenes, output configuration, audio-track selection, and lifecycle. A session must be stoppable and removable without leaving active outputs, callbacks, timers, encoders, services, canvas objects, or UI registrations behind.

The first supported host is OBS Studio on Linux. Keep the code portable to Windows and macOS where practical; do not introduce Linux-only runtime assumptions into shared plugin code.

## Non-negotiable safety requirements

- Never modify or delete the user's original OBS scenes, sources, profiles, recordings, or scene collections as a side effect of closing a session.
- Do not stop or reconfigure OBS's main recording/streaming outputs when stopping a plugin-owned session.
- Closing an active session must be an asynchronous state transition. Do not block the UI thread waiting for output shutdown.
- Do not release output/encoder/service/canvas/source references until OBS has confirmed the corresponding output has stopped and callbacks can no longer access the session.
- A failed or timed-out stop must leave the session in a visible error/closing state; it must not pretend that resources were released.
- Session identity must be a stable UUID. Resolution, display name, and tab index are not identities.
- Shared OBS sources must be explicitly treated as shared objects. Session-owned scene composition and output configuration must not accidentally mutate shared source settings.
- No output encoder should start merely because a tab/session was created or selected.
- Preserve upstream attribution and GPL-2.0 licensing. Do not publish a distributable build until the fork has its own plugin identity and package metadata.

## Confirmed baseline observations

These observations are from the fork's current `main` snapshot at the time this document was written:

1. `canvas_docks` is a process-wide list of `CanvasDock*`. `obs_module_post_load()` restores one `CanvasDock` per item in the saved `canvas` array.
2. The main dock is registered as `VerticalCanvasDock`; each `CanvasDock` constructor also registers Scenes, Sources, and Transitions docks with fixed IDs. The return values of `obs_frontend_add_dock_by_id()` are ignored.
3. OBS documents `obs_frontend_add_dock_by_id()` as requiring a unique ID and returning false if that ID is already in use. The current repeated IDs therefore prevent reliable registration of more than one of each dock.
4. `CanvasDock::StartVideo()` searches the frontend canvas list for the fixed name `Aitum Vertical` and reuses the first matching non-removed canvas. It then sets channel 0 on that canvas. Multiple docks can consequently converge on the same canvas instead of owning distinct canvases.
5. Several plugin procedures identify a canvas by width and height. That selector is ambiguous when two sessions use the same resolution and must be replaced with a stable session/canvas identity before supporting concurrent sessions through those procedures.
6. A `CanvasDock` owns output objects for recording, replay, virtual camera, and its configured stream outputs. The current code also attaches audio encoders to `obs_get_audio()`, so audio is not fully isolated per session.
7. The current destructor stops active outputs and polls for shutdown for a bounded period. This is not an adequate asynchronous close protocol for user-removable tabs.
8. The build metadata still identifies the upstream plugin (`vertical-canvas`, upstream display name, UUID, bundle ID, and author). A forked installer must not impersonate or overwrite the upstream plugin.

## Target architecture

### UI shell

One registered OBS dock owns a tab widget and a session manager. Each tab is a view/controller for one session. Scenes, Sources, Transitions, settings, preview, and output controls are contextual to the selected session. Avoid registering three global auxiliary docks per tab.

### Session model

Each session has:
- immutable UUID;
- user-facing name;
- lifecycle state: Creating, Idle, StartingOutput, Active, Stopping, Releasing, Failed;
- one owned OBS canvas with a unique identity;
- session-owned scene collection/composition;
- explicit source-sharing references;
- independent recording and streaming output configurations;
- selected audio tracks and documented audio source/mix behavior;
- output objects, encoders, services, hotkeys, timers, signal connections, and UI resources owned through a single lifecycle boundary.

### Resource ownership

Use RAII wrappers or equivalent explicit ownership for OBS reference-counted objects. Signal callbacks must not retain an unguarded raw session pointer past session destruction. Use a QObject context for queued Qt callbacks and invalidate the session before shutdown begins. Output stop callbacks must complete before final resource release.

### Persistence

Persist only reusable session presets and the dock's lightweight UI state. A newly created session is temporary unless the user explicitly saves it as a preset. Closing a temporary session removes its transient state. Never persist stream keys in a new plaintext format; preserve the existing OBS credential handling and review it before redesigning.

## Implementation phases and acceptance criteria

### Phase 0 — baseline and build identity
- Record upstream base commit and inspect the build/package pipeline.
- Establish an isolated development branch and a draft PR so CI can build changes without touching `main`.
- Give the fork its own plugin ID, display name, package name, and platform bundle identifiers before distributing test packages.
- Keep upstream license and attribution intact.

### Phase 1 — stable identity and isolation
- Introduce a UUID-backed session identity and backward-compatible config migration.
- Give every owned canvas and OBS dock a unique ID/name derived from the UUID.
- Replace width/height-based session lookup in plugin procedures with UUID-based lookup; retain old procedure signatures only as compatibility shims if required.
- Verify that existing single-session configurations load without losing settings.
- Acceptance: two sessions with identical dimensions have distinct canvases, scenes, docks, outputs, and procedure routing.

### Phase 2 — single-dock tab shell
- Register one plugin dock.
- Host session views in tabs with an add button.
- Move contextual scene/source/transition controls into the selected session's UI.
- Acceptance: create, switch, and close idle tabs without changing the main OBS scene collection or affecting another session.

### Phase 3 — safe output lifecycle
- Centralize output ownership and state transitions.
- Stop recording, replay, virtual camera, and every stream output through one asynchronous shutdown path.
- Keep a closing tab visible until all stop callbacks complete.
- Acceptance: repeated start/stop/close cycles do not leak outputs, encoders, services, callbacks, timers, or canvas objects.

### Phase 4 — source and audio policy
- Define and implement explicit shared-source versus session-owned-source behavior.
- Audit audio wrapper and global output channels; prevent one session from overwriting another's routing.
- Acceptance: two sessions can use the same capture source without opening duplicate physical devices, while session-specific composition and track selection remain independent.

### Phase 5 — performance and packaging
- Avoid rendering hidden idle previews when safe; never suspend a session that is actively recording/streaming.
- Reuse encoders only when the media graph and all encoder parameters are truly compatible.
- Build Linux artifacts first and test on the maintainer's OBS version before wider platform packaging.
- Acceptance: CI passes; the maintainer can install the fork side-by-side with upstream, create two same-resolution sessions, record/stream independently, close each cleanly, and verify output files.

## Test matrix

- Fresh install, existing config migration, and restart.
- One session; two sessions with different resolutions; two sessions with identical resolutions.
- Create/select/close idle sessions repeatedly.
- Start/stop recording; start/stop one and multiple stream destinations; replay buffer; virtual camera.
- Close while recording/streaming; output stop success, delayed stop, and stop failure.
- Scene collection change, profile change, OBS shutdown, and plugin unload.
- Shared camera/display capture source in two sessions; source rename/remove; audio track changes.
- Verify no changes to main OBS output state and no orphaned canvas/dock/output after closure.

## Current implementation status

- Phase 0: fork-specific packaging identity, manifest identity, locale branding, and a Linux feature-build workflow are present on `feature/session-identity`. The architecture roadmap is committed to the fork's `main`.
- Phase 1: UUID groundwork is implemented in the branch: session IDs/names are persisted; legacy entries receive IDs/names; duplicate IDs are regenerated; primary/composite canvas names, hotkey IDs, and private source type IDs are namespaced. New `aitum_multi_output_*` procedures route by UUID. Legacy `aitum_vertical_*` aliases are registered only when the upstream `vertical-canvas` module is absent. See `docs/SESSION_API.md`. Canvas ownership, downstream-keyer behavior, pointer lifetimes, and duplicate-resolution behavior still need runtime validation.
- Phase 2: an initial single-dock tab manager is implemented with add, close, rename, reorder, and per-session inspectors. Restored tabs now avoid activating each preview in sequence. This is a code-level implementation, not yet verified inside OBS 32.2.0.
- Phase 3: a prototype asynchronous close path stops session outputs and retains the tab while outputs remain active. It has no explicit timeout/recovery state for an output that never finishes stopping; shutdown/unload still relies on the legacy destructor path. Treat this phase as incomplete until lifecycle stress tests pass.
- Phase 4: incomplete. Audio still uses OBS-global audio resources/channels, and virtual camera currently obtains OBS's frontend-global virtual-camera output rather than a separately owned output per session. Those are known isolation limits, not independent per-session features.
- Phase 5: fork-specific package identity and a Linux build/package workflow exist. A successful Linux package build is recorded for commit `a313a4ee9a5926b305f98cfb7523a3739ebbeb39` (workflow run 48493719666). Later branch commits have not yet been confirmed built. The buildspec targets OBS 31.1.0, while the maintainer's installed host is OBS 32.2.0; compatibility must be tested there.
- Additional safety audit: `TryRemux()` now inspects the session's encoder and no longer starts/stops OBS's global replay/recording outputs. The replay-buffer setup no longer explicitly starts the global replay output to discover its encoder or directory. However, `SetRecordAudioEncoders()` still has a fallback that starts/stops the frontend replay or recording output to discover an audio encoder. That path, OBS-global audio routing, and the frontend-global virtual camera must be isolated before claiming full non-interference and per-session audio/virtual-camera independence.

Do not treat this experimental branch as production-ready until the current head builds and the runtime test matrix passes on the target OBS version.
