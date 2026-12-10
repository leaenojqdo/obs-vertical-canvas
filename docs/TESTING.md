# Experimental test checklist

The current fork is an experimental build. It has its own package name, OBS module ID, manifest ID, private source IDs, canvas names, dock ID, and hotkey IDs, so it can be installed side-by-side with Aitum Vertical.

For a non-system-wide installation, extract the user-local Linux archive and copy its `multi-output-canvas` folder into `~/.config/obs-studio/plugins/`. The final binary path should be `~/.config/obs-studio/plugins/multi-output-canvas/bin/64bit/multi-output-canvas.so`. To uninstall, close OBS and delete only that plugin folder.

## Diagnostic logs

The plugin writes its own detailed log to:

`~/Downloads/Multi-Output Canvas/logs/`

Each OBS launch gets a timestamped `multi-output-canvas-*.log` file. The plugin also continues writing to the normal OBS log. If the Downloads folder cannot be created or written, it falls back to the plugin's application-data directory. Only the ten newest plugin logs are retained; each file is rotated at approximately 4 MiB, and file permissions are restricted to the current user where supported.

The log records plugin startup, session creation, recording/stream/replay events, output errors, close requests, delayed shutdowns, and resource-release decisions. It does not intentionally record stream keys or credentials. Scene/source names and local file paths may appear in diagnostic messages, so inspect the file before sharing it publicly.

If OBS or the plugin fails, preserve the newest plugin log and the matching OBS log from the same launch. Note the action immediately before the failure and whether OBS itself remained responsive.

## Current safety limitations

- Per-session virtual camera is intentionally disabled. The plugin does not call OBS's frontend-global virtual-camera output.
- Recording/replay/stream encoders are session-owned and no longer require toggling OBS's main recording or replay outputs to discover encoders.
- The experimental audio-routing implementation reserves one of OBS's six libobs audio mixer buses per session. The complete scene tree is routed again immediately after the session canvas is created, and both standard and custom multistream audio encoders are bound to that session's mixer index. Existing encoders are reused only when their identity and mixer index match the session. More than six simultaneous sessions can still display video, but sessions without an available mixer are prevented from starting recording or streaming. Every output is also checked immediately before start to ensure its attached audio encoder is bound to the session's assigned mixer. This routing is not yet runtime-validated.
- Per-session monitoring, meters, mute and volume controls are not implemented. Monitoring stays disabled: enabling OBS's source-level monitor globally is not an acceptable substitute for a session-specific monitor bus and could introduce cross-session audio or feedback loops.
- New sources are created privately per session. Existing sources are duplicated where possible; if OBS marks one as non-duplicable, the plugin refuses to add it rather than sharing mutable state.
- Closing a production keeps it alive if outputs remain active. After 30 seconds, the tab logs a timeout and remains retained while shutdown is retried; it is never force-destroyed just to make the tab disappear.
- Removing an active stream from its settings requests a stop but defers releasing its output/service. Stop it and apply the settings again to complete removal.

## Before testing

- Keep the original Aitum Vertical package installed.
- Use a test recording directory and short recordings.
- Do not uninstall or overwrite the original plugin.
- The latest Linux build and PR matrix compile against OBS Studio 32.2.0 on Ubuntu 24.04 (the build log reports `32.2.0-0obsproject1~noble`). This matches the target OBS version and Pop!_OS 24.04 base, but runtime loading and behavior still need testing on the actual machine.

## UI smoke test

1. Open OBS and open **Docks → Multi-Output Canvas**.
2. Confirm there is one manager dock, not three extra Scenes/Sources/Transitions docks per production.
3. Create a second production with the **+** button.
4. Double-click a tab title and rename it.
5. Reorder tabs by dragging them.
6. Switch between tabs and confirm each page shows its own scenes, sources, transitions, and preview.
7. Confirm only the selected tab's preview is enabled. A hidden session that is recording or streaming must continue working.
8. Resize the manager dock repeatedly from narrow to wide and back. The preview and inspector panes should resize after releasing the splitter, without painting over the main OBS panels or freezing the interface.

## Isolation test

1. Create two sessions with the same resolution.
2. Give each session a visibly different scene composition.
3. Switch between them and verify scene changes in one session do not alter the other.
4. Repeat with different resolutions.
5. Confirm the original Aitum Vertical dock and its scenes remain available and unaffected.

## Audio and resource test

1. Create two sessions with different audio sources and distinct, continuous test tones.
2. Record both sessions simultaneously for at least two minutes.
3. Play each file independently and confirm it contains only its own session's tone. Do not infer isolation from meters or log messages alone.
4. Confirm the plugin log reports a different mixer number for each session and records the routed source-reference count after canvas creation.
5. Switch between sessions while recording. Confirm the hidden session continues recording and the selected preview remains responsive.
6. Stop both outputs and check that idle hidden sessions no longer keep their scene sources active.
7. Repeat with two PipeWire capture sources only after the basic tone test passes. Watch OBS, Firefox, RAM, and swap separately; a Firefox RDD/content process spike is not by itself proof of a plugin leak.

## Output and close test

1. Start a short recording in one session.
2. Switch to another tab and verify the first recording continues.
3. Stop the recording normally and verify the file plays.
4. Start another recording and request closing that active tab.
5. Confirm the plugin asks before stopping outputs, keeps the tab visible while stopping, and removes it only after OBS reports the output stopped.
6. Close an idle tab and confirm it disappears immediately.
7. Restart OBS and verify remaining session names and tab order persist.

## Not yet validated

- Multiple simultaneous recordings/streams under sustained load.
- Whether every source type, nested scene, group, and duplicated PipeWire capture is correctly assigned to its session mixer. The plugin log now records the number of audio-source references routed per session; this is diagnostic evidence, not proof of correct audible isolation.
- Whether the selected output file contains only its session's audio bus; this needs a two-source/two-session playback test.
- Per-session monitoring, mixer meters, mute and volume controls. These remain intentionally unavailable until a separate monitor path can consume only the session mix without changing recording or monitoring a capture source back into itself.
- Device-specific source duplication behavior and filters/properties on duplicated sources.
- Recovery from a driver/device failure or an output that never completes shutdown.

If a test fails, keep the OBS log and note which step failed. Do not force-kill OBS during a session close unless OBS is genuinely unresponsive; the close path intentionally waits rather than releasing active output resources.
