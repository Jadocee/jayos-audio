# Third-party material

What in this repository, and in the package it builds, came from somewhere
else, under what terms, and how much of it. Three kinds, and the distinction
matters for what a reader may do with each:

- **Built source**: code fetched at build time and compiled into the package.
  None of its bytes are in this repository; its licence travels with the
  package that carries it, and where it does not yet, this file says so.
- **Quoted prose**: phrases quoted with attribution inside comments and
  documents, to show where a claim came from.
- **Facts**: behaviour another project published, or that its source shows --
  a socket's line format, a preset's keys, a model's lookahead -- which this
  code relies on. Facts are cited, not copied; no code from these projects is
  in this repository.

One file here is adapted from another project:
`share/wireplumber/wireplumber.conf.d/50-alsa-soft-mixer.conf`, whose rule is
omarchy's (its section below). Three are changes to another
project's files: `packaging/patches/0001-ladspa-hold-headroom-above-the-host-quantum.patch`,
`packaging/patches/0002-ladspa-stop-and-join-the-worker-on-drop.patch` and
`packaging/patches/0003-cargo-lock-move-advised-crates-to-fixed-releases.patch`,
whose context lines quote the fork's `ladspa/src/lib.rs` and, in the third,
its `Cargo.lock` (next section); the second also adds a test of this
package's, `ladspa/tests/worker_exits.rs`, to the fork's tree. The
code and documents that did not start here came from JayOS, last section.

## ismailivanov/DeepFilterNetPlus (MIT OR Apache-2.0) -- built, not vendored

The plugin, `/usr/lib/ladspa/libdeep_filter_ladspa.so`, is built from
<https://github.com/ismailivanov/DeepFilterNetPlus> at commit
`d97178d739dffc9f862315cad83f79d40580dc3d`, the fork's v1.0.2 tag peeled.
That is the pin on 2026-10-03; the `_commit=` line of
`packaging/arch/PKGBUILD` is the pin whenever this is read. What is built is
one crate, `deep-filter-ladspa` (`ladspa/`), with `libDF` (the `deep_filter`
crate) under it, and the full DeepFilterNet 3 model,
`models/DeepFilterNet3_onnx.tar.gz` -- three ONNX graphs and a `config.ini`
-- embedded in the `.so` with `include_bytes!`. makepkg clones the fork and
`packaging/steps.sh` builds it, after applying `packaging/patches/` to it.

The three patches are the one part of the fork in this repository: unified
diffs of `ladspa/src/lib.rs` and, in 0003, of `Cargo.lock`, whose unchanged
context lines -- three around each change, as git writes them -- are the
fork's, quoted so that `git apply` can find where each change goes, and
0002's new test, `ladspa/tests/worker_exits.rs`. The changed lines are this
package's; 0003's are the versions and checksums cargo wrote for the
releases it moves six crates to. The patched files are the fork's files
modified, so the patches are offered on the fork's terms, MIT OR Apache-2.0
at the user's option, as the fork's `LICENSE` below asks of a contribution;
they are not under this repository's MIT alone. 0001 was written on
2026-10-17 against the pin, 0002 on 2026-11-07 on top of it, and 0003 on
2026-12-06, on top of both, changing the lock alone.

The fork's `LICENSE`, `LICENSE-MIT` and `LICENSE-APACHE` are installed with
the package, under `/usr/share/licenses/jayos-audio/DeepFilterNetPlus/`
(`packaging/steps.sh`, `package`). Both crates' `Cargo.toml` say
`license = "MIT/Apache-2.0"` and `authors = ["Hendrik Schröter"]`, upstream's
author, and the fork's README credits the DeepFilterNet contributors.
Neither `models/` nor the model tarball holds a licence file of its own.
Everything in this section was read from a mirror of the fork, at that
commit, on 2026-10-03. Its `LICENSE`, verbatim:

    ## License

    Licensed under either of
     * Apache License, Version 2.0 ([LICENSE-APACHE](LICENSE-APACHE) or http://www.apache.org/licenses/LICENSE-2.0)
     * MIT license ([LICENSE-MIT](LICENSE-MIT) or http://opensource.org/licenses/MIT)
    at your option.

    ### Contribution

    Unless you explicitly state otherwise, any contribution intentionally submitted
    for inclusion in the work by you, as defined in the Apache-2.0 license, shall
    be dual licensed as above, without any additional terms or conditions.

Its `LICENSE-MIT`, verbatim:

    The MIT License (MIT)
    Copyright (c) 2021 Hendrik Schröter

    Permission is hereby granted, free of charge, to any person obtaining a copy of
    this software and associated documentation files (the "Software"), to deal in
    the Software without restriction, including without limitation the rights to
    use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of
    the Software, and to permit persons to whom the Software is furnished to do so,
    subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all
    copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
    IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
    FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
    COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
    IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
    CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

Its `LICENSE-APACHE` is the Apache License, Version 2.0, 201 lines, whose
appendix is filled in as `Copyright 2021 Hendrik Schröter`. It is not
repeated here; the package installs it.

### What else is inside the `.so`, and what the package does not install

The `.so` is not only the fork's code. Run at the pin with
`packaging/patches/` applied, on 2026-12-06,

    cargo tree --frozen -p deep-filter-ladspa --no-default-features \
        -e normal,no-proc-macro --target x86_64-unknown-linux-gnu

names 97 packages built for the plugin: the fork's two crates, xobs'
`ladspa.rs` from git, and 94 from crates.io. At the pin alone, on
2026-10-03, it named 102: the lock patch moves `anyhow` to 1.0.103, which no
longer depends on `backtrace`, and `backtrace` took `addr2line`, `gimli`,
`object` and `rustc-demangle` with it, five licensed MIT or Apache-2.0. The
licence expressions the 97 manifests give, as cargo prints them:

| Licence expression | Packages |
|---|---|
| `MIT OR Apache-2.0`, `MIT/Apache-2.0` or `Apache-2.0 OR MIT` | 73, the fork's two among them |
| `MIT` | 9 |
| `Unlicense OR MIT` or `Unlicense/MIT` | 6 |
| `MIT AND (MIT OR Apache-2.0)` (`libm`) | 1 |
| `Apache-2.0` (`prost` 0.11.9) | 1 |
| `Unlicense` (`ladspa` 0.3.5, xobs' `ladspa.rs`, the LADSPA binding) | 1 |
| MIT or Apache-2.0 among other choices: `Apache-2.0 WITH LLVM-exception OR Apache-2.0 OR MIT` (2), `MIT OR Zlib OR Apache-2.0`, `BlueOak-1.0.0 OR MIT OR Apache-2.0`, `BSD-2-Clause OR Apache-2.0 OR MIT`, `0BSD OR MIT OR Apache-2.0` | 6 |

None is copyleft. One of them, `jemalloc-sys` 0.5.4, also compiles
jemalloc's own C source, whose `COPYING` (Jason Evans, the Mozilla
Foundation, Facebook) is a two-clause BSD licence.

**The package installs none of those notices** -- only the fork's three files
and this repository's own `LICENSE` and this file. Most of those licences ask
that their notice go with a binary: MIT's "shall be included in all copies or
substantial portions of the Software", and jemalloc's second clause, which
asks a binary redistribution to reproduce it "in the documentation and/or
other materials provided with the distribution". So a package built here and
given to someone else does not carry everything it should. JayOS's
`deepfilternet-ladspa` recipe, which this package replaces, installed the
same three files and no others. This is a known gap, not a decision.

## Rikorose/DeepFilterNet (MIT OR Apache-2.0) -- the upstream, cited

The project the fork is a fork of: <https://github.com/Rikorose/DeepFilterNet>.
Its `LICENSE` is byte for byte the fork's, MIT or Apache-2.0 at your option,
and its `LICENSE-MIT` names Hendrik Schröter, 2021 -- both read on its main
branch on 2026-10-03. The models, `libDF` and the LADSPA crate are its
work, and reach this package through the fork's tree, under the fork's
licence files above. `docs/DEEPFILTERNET.md` cites it for facts: its release
and commit dates, its plugin's blocking real-time callback and issue #661,
and the paper behind the model (Schröter et al.).

## basecamp/omarchy (MIT) -- one rule adapted

`share/wireplumber/wireplumber.conf.d/50-alsa-soft-mixer.conf`'s rule -- every
`alsa_card.*` device gets `api.alsa.soft-mixer = true` -- is omarchy's
`default/wireplumber/wireplumber.conf.d/alsa-soft-mixer.conf`, by way of
JayOS, which took it with its own comment and a narrower account of
Bluetooth; read against omarchy's default branch on 2026-11-11. omarchy's
`LICENSE` is the MIT licence, "Copyright (c) David Heinemeier Hansson".
Nothing else of it is copied here.

## Facts and quoted prose from other projects (no code copied)

| Project | Licence | What is cited or quoted |
|---|---|---|
| [wwmm/easyeffects](https://github.com/wwmm/easyeffects) | GPL-3.0-or-later: `LICENSE` at v8.2.9 is the GPL version 3, and `src/local_server.cpp`'s header at v8.2.9 says "either version 3 of the License, or (at your option) any later version" (both read on 2026-10-03) | Facts, each cited where it is used, mostly in `src/easyeffects-lib.sh` and `docs/DEEPFILTERNET.md`: the socket's path and line format, what each line is answered with and from which version, the 8.x layout of presets and settings, the preset's keys and plugin index, the LADSPA search list, the control ports' ranges. Two quoted phrases: "does not seem to destroy its threads properly", from `src/deepfilternet.cpp:97` at v8.2.9 (in `src/jayos-denoise` and `docs/DEEPFILTERNET.md`), and "active only when our window is opened", from `src/contents/kcfg/easyeffects_db.kcfg:51` at v8.2.9 (in `src/easyeffects-lib.sh`). `tests/shell/test-engine.sh`'s fake daemon is modelled on `src/local_server.cpp`, not copied from it. |
| [ismailivanov/DeepFilterNetPlus](https://github.com/ismailivanov/DeepFilterNetPlus) | MIT OR Apache-2.0, above | Beyond what is built: its `docs/LADSPA_OVERLOAD_REPORT.md`, for why upstream's plugin can stall, its plugin's log line "Output underrun, increasing processing latency" (`ladspa/src/lib.rs:543` at the pin), and `ladspa/filter-chain-configs/deepfilter-mono-source.conf`, the filter-chain source the host's configuration follows in shape (`src/jayos-audio`) |
| [ilyamiro/serpantinum-audio](https://github.com/ilyamiro/serpantinum-audio) | AGPL-3.0 (its `LICENSE`, read on 2026-11-11); nothing of it is copied, and application names are facts | Facts, in `docs/AUDIO.md` and `src/easyeffects.sh`: its list of voice-chat applications, and of the call roles, that skip its output effects (`src/exclude.h`), read on 2026-11-11 |
| [PipeWire](https://gitlab.freedesktop.org/pipewire/pipewire) and [WirePlumber](https://gitlab.freedesktop.org/pipewire/wireplumber) | MIT, PipeWire with parts taken from PulseAudio under the LGPL (each project's `LICENSE`) | Facts, each cited where it is used in `src/jayos-audio`, `share/` and `docs/AUDIO.md`: module-rt's portal-then-rtkit order, pipewire-pulse's record buffer attributes, `pulse.min.frag`, drop-in order, and WirePlumber 0.5.19's linking rules |

## Jadocee/jayos -- where this repository's code came from

`src/jayos-denoise` as 1.x had it (2.0.0 replaced it with a forwarder),
`src/easyeffects-lib.sh`, 1.x's cases and fakes in
`tests/shell/test-engine.sh`, and everything in `docs/DEEPFILTERNET.md` after
its preface came from <https://github.com/Jadocee/jayos> at commit `bf53d6a`,
where they were `config/common/scripts/hypr/denoise.sh`,
`config/common/scripts/easyeffects-lib.sh`, `tools/test-easyeffects.sh` and
`docs/AUDIO.md`; each file's header, or the document's preface, names what it
was and what changed. JayOS is Jadocee's, as this repository is, so this is a
move, not a borrowing: the copies here are under this repository's MIT
licence, `LICENSE`. jayos itself has no licence file at its root at that
commit, so nothing here says what terms jayos's own copies are under.

In 2.0.0 four more came from jayos, at commit `d9428e6`, its `dev` that day:
`share/pipewire/pipewire-pulse.conf.d/60-jayos-capture-latency.conf` and
`share/wireplumber/wireplumber.conf.d/50-alsa-soft-mixer.conf` from its
`config/pipewire/` and `config/wireplumber/`, the floor section of
`src/jayos-audio` from its `config/common/scripts/hypr/pulse-latency.sh`, and
`tests/shell/test-floor.sh` from its `tools/test-pulse-latency.sh`; each
header says so.

And from jayos commit `45256e08`, its working branch on 2026-11-11: the two
programs under `rust/crates/jayos-audio-tools/src/bin/`, byte for byte from its
`rust/crates/jayos-desktop/src/bin/`; `rust/crates/jayos-core/`'s files but
`src/lib.rs`, byte for byte from its `rust/crates/jayos-core/`, and since
refreshed from the later commit `PROVENANCE.md` beside them names, with
their sums; `rust/rustfmt.toml`, from its
`rust/rustfmt.toml`; and `tests/shell/test-audio-state.sh`, from its
`tools/test-audio-state.sh`, with `path_without` from its
`tools/lib/absent.sh`, the changes listed in the suite's header. The same
move under the same licence: the workspace's Cargo.toml says `license =
"MIT"`, as jayos's said for them there.
