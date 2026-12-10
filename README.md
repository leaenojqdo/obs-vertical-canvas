# Multi-Output Canvas

An experimental community fork of [Aitum Vertical Canvas](https://github.com/Aitum/obs-vertical-canvas), evolving its additional-canvas workflow into a multi-output production manager for OBS Studio.

## Project direction

- One OBS dock with production tabs.
- Independent canvas, scene composition, output settings, and lifecycle per production.
- Recording, streaming, and virtual-camera workflows per session.
- Explicit source sharing and safe asynchronous session teardown.
- Linux-first development and testing.

This fork is experimental. The initial single-dock production tab manager and asynchronous close path are now implemented. True per-session audio isolation, source-sharing policy, and full concurrent-output stress testing are still under development.

## Build

See [docs/TESTING.md](docs/TESTING.md) for the current OBS smoke-test checklist. The `Feature Linux Build` GitHub Actions workflow produces an experimental Linux package.

## Attribution and license

This project is derived from Aitum Vertical Canvas and retains its GPL-2.0 license and upstream attribution. See [LICENSE](LICENSE).
