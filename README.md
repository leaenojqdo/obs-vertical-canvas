# Multi-Output Canvas

An experimental community fork of [Aitum Vertical Canvas](https://github.com/Aitum/obs-vertical-canvas), evolving its additional-canvas workflow into a multi-output production manager for OBS Studio.

## Project direction

- One OBS dock with production tabs.
- Independent canvas, scene composition, output settings, and lifecycle per production.
- Per-session recording and streaming; virtual-camera support is deferred until OBS offers an isolated output path.
- Explicit source sharing and safe asynchronous session teardown.
- Linux-first development and testing.

This fork is experimental. The single-dock production tab manager, asynchronous close path, private session sources, diagnostic logging, and isolated package identity are implemented at code level. Linux builds bundle the PipeWire application-audio capture module so each production can add a private application capture source and route it to its own OBS mixer. The mixer allocator avoids tracks already assigned to registered OBS outputs. Runtime two-session audio isolation and repeated dock-resize testing still require validation on a real Pop!_OS/PipeWire desktop.

## Linux application audio

On Linux, add **PipeWire Application Audio Capture** as a source inside each production and select the application whose audio belongs to that production. The source is private to that session and is routed to its dedicated OBS mixer; it does not capture the desktop mix. The bundled PipeWire module creates its capture sink and links at runtime and releases them when the source is destroyed or OBS exits.

This is application/process-level capture, not guaranteed browser-window or browser-tab isolation. If several windows or tabs share the same browser audio process/stream, PipeWire may expose them as one application target. Do not use the global Desktop Audio source as a substitute for per-application capture.

## Build

See [docs/TESTING.md](docs/TESTING.md) for the current OBS smoke-test checklist. The `Feature Linux Build` GitHub Actions workflow produces an experimental Linux package.

## Attribution and license

This project is derived from Aitum Vertical Canvas and retains its GPL-2.0 license and upstream attribution. See [LICENSE](LICENSE).
