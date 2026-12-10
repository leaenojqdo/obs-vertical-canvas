# Multi-Output Canvas

An experimental community fork of [Aitum Vertical Canvas](https://github.com/Aitum/obs-vertical-canvas), evolving its additional-canvas workflow into a multi-output production manager for OBS Studio.

## Project direction

- One OBS dock with production tabs.
- Independent canvas, scene composition, output settings, and lifecycle per production.
- Per-session recording and streaming; virtual-camera support is deferred until OBS offers an isolated output path.
- Explicit source sharing and safe asynchronous session teardown.
- Linux-first development and testing.

This fork is experimental. The single-dock production tab manager, asynchronous close path, private session sources, diagnostic logging, and isolated package identity are implemented at code level. Linux CI builds against OBS Studio 32.2.0. Independent audio buses, virtual-camera outputs, and full concurrent-output runtime testing remain unfinished.

## Build

See [docs/TESTING.md](docs/TESTING.md) for the current OBS smoke-test checklist. The `Feature Linux Build` GitHub Actions workflow produces an experimental Linux package.

## Attribution and license

This project is derived from Aitum Vertical Canvas and retains its GPL-2.0 license and upstream attribution. See [LICENSE](LICENSE).
