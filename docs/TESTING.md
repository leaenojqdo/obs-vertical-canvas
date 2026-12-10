# Experimental test checklist

The current fork is an experimental build. Install it alongside the original Aitum Vertical plugin; its package name, OBS module ID, manifest ID, private source IDs, canvas names, dock ID, and hotkey IDs are namespaced separately.

## Diagnostic logs

The plugin writes its own detailed log to:

`~/Downloads/Multi-Output Canvas/logs/`

Each OBS launch gets a timestamped `multi-output-canvas-*.log` file. The plugin also continues writing to the normal OBS log. If the Downloads folder cannot be created or written, it falls back to the plugin's application-data directory. Only the ten newest plugin logs are retained; each file is rotated at approximately 4 MiB, and file permissions are restricted to the current user where supported.

The log records plugin startup, session creation, recording/stream/replay events, output errors, close requests, delayed shutdowns, and resource-release decisions. It does not intentionally record stream keys or credentials. Scene/source names and local file paths may appear in diagnostic messages, so inspect the file before sharing it publicly.

If OBS or the plugin fails, preserve the newest plugin log and the matching OBS log from the same launch. Note the action immediately before the failure and whether OBS itself remained responsive.

## Current safety limitations

- Per-session virtual camera is intentionally disabled in this experimental build. OBS exposes a frontend-global virtual-camera output, so the plugin must not start or stop it on behalf of an individual production.
- Recording/replay audio encoders are now created per session without starting/stopping OBS's global recording or replay outputs to discover encoder settings. Their input still uses OBS's global program audio mix; independent audio buses are not implemented.
- Closing a production keeps it alive if outputs remain active. After 30 seconds, the tab is marked as timed out and remains retained while shutdown is retried; it is never force-destroyed just to make the tab disappear.

## Before testing

- Keep the original Aitum Vertical package installed.
- Use a test recording directory and short recordings.
- Do not uninstall or overwrite the original plugin.
- The Linux build currently uses the OBS 31.1.0 build baseline. The target system uses OBS 32.2.0, so loading and runtime compatibility must be verified.

## UI smoke test

1. Open OBS and open **Docks → Multi-Output Canvas**.
2. Confirm there is one manager dock, not three extra Scenes/Sources/Transitions docks per production.
3. Create a second production with the **+** button.
4. Double-click a tab title and rename it.
5. Reorder tabs by dragging them.
6. Switch between tabs and confirm each page shows its own scenes, sources, transitions, and preview.
7. Confirm only the selected tab's preview is enabled. A hidden session that is recording or streaming must continue working.

## Isolation test

1. Create two sessions with the same resolution.
2. Give each session a visibly different scene composition.
3. Switch between them and verify scene changes in one session do not alter the other.
4. Repeat with different resolutions.
5. Confirm the original Aitum Vertical dock and its scenes remain available and unaffected.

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
- Truly independent audio mixes. Some audio paths still use OBS-global audio resources.
- Advanced source-sharing behavior when filters or properties are edited from different sessions.
- Recovery from a driver/device failure or an output that never completes shutdown.

If a test fails, keep the OBS log and note which step failed. Do not force-kill OBS during a session close unless OBS is genuinely unresponsive; the close path intentionally waits rather than releasing active output resources.
