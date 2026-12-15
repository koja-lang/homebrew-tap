# homebrew-tap

[![CI](https://github.com/koja-lang/homebrew-tap/actions/workflows/ci.yml/badge.svg)](https://github.com/koja-lang/homebrew-tap/actions/workflows/ci.yml)

[Homebrew](https://brew.sh) tap for the [Koja](https://kojalang.org) programming language.

Each formula installs the prebuilt `koja` compiler together with the `koja-lsp` language server, so your editor tooling always matches the compiler version.

## Install

```shell
brew install koja-lang/tap/koja
koja --version
```

The full name adds the tap and trusts only that formula. See [Tap Trust](https://docs.brew.sh/Tap-Trust) for how Homebrew treats a tap that is not official.

`brew upgrade` moves `koja` to the newest release, which can be a new minor line.

## Stay on a minor line

Each minor line from 0.21 has its own formula. A line formula gets patch releases and never moves to the next minor line:

```shell
brew install koja-lang/tap/koja@0.21
```

If no other Koja formula is installed, Homebrew links the line formula and `koja` is on your `PATH`.

If another Koja formula is installed, Homebrew does not link the line formula. Add it to your `PATH` yourself:

```shell
export PATH="$(brew --prefix koja@0.21)/bin:$PATH"
```

To pin a different version for each project, use [asdf-koja](https://github.com/koja-lang/asdf-koja).

## Supported platforms

- macOS arm64 (Apple Silicon)
- Linux x86_64 (glibc)
- Linux arm64 (glibc)

On other platforms, [build from source](https://github.com/koja-lang/koja/blob/main/INSTALLING.md#building-from-source).

`koja build` calls `cc` to link a program. On macOS, the Xcode Command Line Tools supply it.

## Formulae

Every file in `Formula/` is generated. Do not edit one by hand.

`bin/generate VERSION DIST_DIR` writes the formulae for one release from the `.sha256` sidecars in `DIST_DIR`. The koja release workflow calls this form after it attaches the tarballs to a GitHub Release.

`bin/generate` with no arguments rebuilds every formula from the [release catalog](https://releases.kojalang.org). Run it after a change to the template.

`test/generate_test.sh` runs the generator against a fixture and checks its output.

## License

Copyright (c) 2026 Henry Popp

This project is MIT licensed. See the [LICENSE](LICENSE) for details.
