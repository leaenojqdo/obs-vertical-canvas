# UUID-addressed session procedure API

The original `aitum_vertical_*` procedures remain available with their width/height selectors for compatibility. Those selectors are ambiguous when more than one session has the same dimensions.

The fork adds the `aitum_multi_output_*` procedures. Each takes the persisted `session_id` string saved in the plugin's `config.json` entry for that production. A caller should obtain this value from the session metadata/UI rather than infer it from resolution, tab position, or display name.

## Procedures

| Procedure | Inputs | Output / effect |
|---|---|---|
| `aitum_multi_output_get_video` | `session_id` | Returns that session's OBS video pointer. |
| `aitum_multi_output_get_stream_settings` | `session_id` | Returns its stream-output settings array. |
| `aitum_multi_output_set_stream_settings` | `session_id`, `outputs` | Applies stream-output settings to that session. |
| `aitum_multi_output_get_stream_output` | `session_id`, `name` | Returns the named stream output. |
| `aitum_multi_output_start_stream_output` | `session_id`, `name` | Starts the named output. |
| `aitum_multi_output_stop_stream_output` | `session_id`, `name` | Stops the named output. |
| `aitum_multi_output_add_chapter` | `session_id`, `chapter_name` | Adds a chapter marker to the session's recording output. |
| `aitum_multi_output_get_scene` | `session_id` | Returns the current scene name. |
| `aitum_multi_output_switch_scene` | `session_id`, `scene` | Requests a scene switch on that session. |

## Compatibility and limitations

- The legacy procedures are intentionally retained; their width/height selection behavior has not changed.
- The new API is unambiguous for session lookup, but it does not yet make the current UI a tabbed manager or prove concurrent outputs are safe.
- OBS pointers returned through procedure calls follow the same ownership/lifetime conventions as the corresponding legacy procedures. Callers must follow OBS reference-counting rules and must not retain pointers after the owning session is closed.
- The session UUID is persistent across restarts. If a duplicated UUID is found while loading multiple dock configurations, the later in-memory instance receives a fresh UUID, which is persisted on the next settings save.
