# Multi-Output Canvas: engineering roadmap

> Engineering status and acceptance criteria for the experimental fork. The product name is provisional.
> Some phases now have code-level implementations and CI packages; none are considered runtime-validated until the OBS test matrix passes.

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
- Session-created inputs must remain private. Existing OBS sources must be duplicated before being added; if OBS marks a source as non-duplicable, refuse the addition rather than silently sharing mutable state.
- No output encoder should start merely because a tab/session was created or selected.
- Preserve upstream attribution and GPL-2.0 licensing. Do not publish a distributable build until the fork has its own plugin identity and package metadata.

## Confirmed baseline observations

These observations are from the fork's current `main` snapshot at the time this document was written:

1. `canvas_docks` is a process-wide list of `CanvasDock*`. `obs_module_post_load()` restores one `CanvasDock` per item in the saved `canvas` array.
2. The main dock is registered as `VerticalCanvasDock`; each `CanvasDock` constructor also registers Scenes, Sources, and Transitions docks with fixed IDs. The return values of `obs_frontend_add_dock_by_id()` are ignored.
3. OBS documents `obs_frontend_add_dock_by_id()` as requiring a unique ID and returning false if that ID is already in use. The current repeated IDs therefore prevent reliable registration of more than one of each dock.
4. `CanvasDock::StartVideo()` searches the frontend canvas list for the fixed name `Aitum Vertical` and reuses the first matching non-removed canvas. It then sets channel 0 on that canvas. Multiple docks can consequently converge on the same canvas instead of owning distinct canvases.
5. Several plugin procedures identify a canvas by width and height. That selector is ambiguous when two sessions use the same resolution and must be replaced with a stable session/canvas identity before supporting concurrent sessions through those procedures.
6. A `CanvasDock` owns output objects for recording, replay, virtual camera, and its configured stream outputs. Audio encoders attach to OBS's shared audio engine, but that alone does not mean they receive the global mix: `obs_audio_encoder_create()` selects a specific mixer index. Earlier custom multistream branches selected the profile's `audio_track` instead of the session bus, and scenes created before the canvas were not reliably re-routed. The current branch re-routes the full scene tree after canvas creation, forces custom encoders onto the session mixer, and validates encoder ownership and mixer index before reuse. These changes still require two-session runtime recording tests.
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
- Define explicit shared-source versus session-owned-source behavior. Session-owned audio sources and private per-session transitions are routed to dedicated OBS mixer tracks.
- Reserve mixer tracks 2–6 from global OBS sources while sessions exist; preserve Track 1, preserve other unreserved bits, remember user changes, restore masks on release/unload, and patch scene-collection saves so temporary masks are not persisted.
- Reject shared global audio sources in a production rather than silently routing them across sessions.
- Acceptance still requires two-session audible-isolation tests, scene-collection save/reload tests, and validation of source types, filters, and PipeWire capture.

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
- Phase 2: the single-dock tab manager is implemented with add, close, rename, reorder, and contextual inspectors. Restored tabs no longer activate every preview in sequence. CI has compiled this code against OBS 32.2.0 on Ubuntu 24.04, but tab behavior still needs runtime validation.
- Phase 3: the close path requests output stops asynchronously and retains the tab until outputs report inactive. It logs a 30-second timeout and continues retaining the session rather than force-destroying it. During module unload, the destructor waits for a bounded period; if an output remains active, it disconnects callbacks and deliberately retains media resources to avoid freeing objects still used by OBS. Stress testing is still required.
- Phase 4: session-created inputs are private; non-duplicable sources are refused. Each production now owns a private transition instance and routes its scene roots, nested scenes/groups, and session-owned audio sources to a dedicated mixer. Because OBS's PROGRAM canvases share one audio engine and global sources default to all mixer bits, the plugin reserves the session tracks from global sources while preserving Track 1 and other unreserved tracks. Original mixer assignments are restored on release/unload and in the scene-collection save data. Shared global audio sources inside a session fail closed. This architecture now compiles and passes the packaged OBS startup smoke test, but audible isolation and save/reload restoration remain unvalidated on the target machine. Virtual-camera output remains deliberately disabled because the available OBS frontend output is global.
- Phase 5: fork-specific package identity and Linux packaging are present. The latest code head `e8ee5b5426cd2f79d31a7ab94ef8206a9da05597` built and packaged successfully in [workflow run 48508690582](https://github.com/leaenojqdo/obs-vertical-canvas/actions/runs/48508690582). The PR matrix also passed Ubuntu 24.04, Ubuntu 26.04, and Windows; macOS was still queued at this snapshot. The Ubuntu 24.04 build log confirms OBS Studio `32.2.0-0obsproject1~noble`, matching the target OBS version. This proves compilation/package compatibility, not runtime stability.
- Additional safety audit: there are no remaining calls in the session implementation to OBS frontend recording/replay/virtual-camera start/stop APIs. `TryRemux()` reads the session encoder, and replay setup no longer toggles the global replay buffer. Borrowed encoder pointers returned by OBS output getters are no longer released as if they were owned; newly created/retained encoder references are balanced after assigning them to outputs. Stream output recreation refuses active outputs, and removing an active stream from settings requests a stop and defers release until a later apply after it has stopped. The remaining audio limitation is use of OBS's global program mix.

Do not treat this experimental branch as production-ready until it has been exercised inside OBS 32.2.0 on the target machine, including recording/stream stop, close, restart, and source-isolation tests.
