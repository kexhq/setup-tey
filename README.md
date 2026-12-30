# `setup-tey`

Installs Tey and a Kex toolchain from the published release archives, puts them
on `PATH`, and caches both.

```yaml
- uses: kexhq/setup-tey@v1
- run: tey install
- run: tey build
- run: tey test
```

That is the whole thing. A complete workflow for a Kex package:

```yaml
name: CI
on:
  push:
    branches: [main]
  pull_request:

jobs:
  test:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: kexhq/setup-tey@v1
      - run: tey install
      - run: tey build
      - run: tey test
```

## Why not `brew install tey`

Because it costs two and a half minutes to install three megabytes. Measured on
`kexhq/greet`, on `ubuntu-latest`:

| Step | Before | After |
| --- | --- | --- |
| Install Tey and Kex | 2m 31s | ~2s cold, ~0.2s cached |

Homebrew on a Linux runner resolves and pulls a dependency chain for a machine
that is deleted three minutes later. The release publishes exactly what is
needed — `tey-<version>.tar.gz` is 252 KB — and Tey's own `tey kex install`
verifies the checksum and stages the compiler properly. This action does that.

## Inputs

| Input | Default | Meaning |
| --- | --- | --- |
| `kex-version` | `latest` | `0.3.4`, or `latest` for the newest stable release |
| `cache` | `true` | Cache the toolchain and the package cache between runs |
| `erlang` | `true` | Install Erlang/OTP; turn off if the image already has it |
| `otp-version` | `29` | The Erlang/OTP version to install, like `29` or `29.2` |
| `install`, `build`, `test` | `false` | Also run `tey install`, `tey build` or `tey test` |
| `install-options`, `build-options`, `test-options` | | Options for these commands. Giving some also runs the command |
| `directory` | `.` | The folder of the package, for these commands |
| `repository` | `kexhq/kex` | Where releases are published, for forks and mirrors |
| `token` | `github.token` | Used to read the release list |

Outputs: `kex-version`, `tey-version`, `otp-version`, `cache-hit`.

## Install, build and test in one step

```yaml
- uses: actions/checkout@v7
- uses: kexhq/setup-tey@v1
  with:
    install-options: --approve-plugins
    build: true
    test: true
```

This is the same as running `tey install --approve-plugins`, `tey build` and `tey test`
after the step. By default the action runs none of them.

## What is cached, and why separately

```
~/.local/share/tey     the toolchain      keyed on the Kex + Tey version
~/.cache/tey           dependencies       keyed on tey.lock
```

Two caches rather than one, because they turn over on different events. A Kex
bump must not throw away every fetched dependency, and a lockfile edit must not
serve yesterday's compiler. The package cache also carries `restore-keys`, so
changing one dependency re-fetches one dependency rather than all of them.

The toolchain key uses the RESOLVED version, not the input — so `kex-version:
latest` starts filling a new cache the day a release lands, instead of pinning
whatever `latest` meant the first time the workflow ran.

## Which Erlang

Erlang/OTP 29, installed with [setup-beam](https://github.com/erlef/setup-beam). Choose
another version with `otp-version`.

Use the same major version as on your own machine. `tey.lock` has the Erlang version in
it, and with another one Tey doesn't use the locked versions of your dependencies.

Set `erlang: false` when the runner or container already provides OTP.

## Pinning

`@v1` follows the major tag and picks up fixes. `@v1.0.0` pins exactly, and
`@main` tracks the tip.

## Why this is its own repository

It used to live at `kexhq/kex/.github/actions/setup-tey`, which does not work
as `uses: kexhq/kex/.github/actions/setup-tey@<ref>`. Resolving an action that
way downloads and extracts the repository tarball, and `kex` carries dangling
root symlinks (`kex -> ./build/kex`) pointing at gitignored build output —
extraction fails on them. Consumers had to check `kex` out by hand and use a
local path. Here there is nothing to trip over.

## Other CI systems

There is deliberately no GitLab/CodeBuild/Woodpecker equivalent of this file.
Those all take an image plus a script, so the published container is the answer
there rather than a per-platform config to keep in step:

```yaml
image: ghcr.io/kexhq/kex:0.3.4
script:
  - tey install && tey build && tey test
```

All three image variants carry `tey` alongside `kex`, with `TEY_KEX` already
pointing at the compiler inside the image so nothing reaches for the network.
The image's `ENTRYPOINT` is `kex`, which CI systems taking an `image:` and a
`script:` replace themselves; from a plain `docker run`, reach Tey with
`--entrypoint tey`.
