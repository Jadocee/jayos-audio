# jayos-core, vendored

Every file in this crate but `src/lib.rs` and this one is a copy, byte for
byte, of JayOS's `rust/crates/jayos-core`: the shared library its helper
programs are built on. `jayos-audio-state` and `jayos-equalizer-preset` came
here from JayOS (`../jayos-audio-tools/README.md`), and these are the five of
its thirteen modules they use -- `cli`, `emit`, `paths`, `proc` and `pw_route`,
of which only `cli` uses another (`emit`) and `pw_route` another (`paths`).

`src/lib.rs` is not JayOS's: it declares those five and nothing else, and
leaves out `now_unix`, which neither program calls. Its header says so.

| | |
|---|---|
| Repository | `https://github.com/Jadocee/jayos` |
| Commit | `d6da6f9c5f7dc194cde6dd53dd738b8d8148e7bf` (2026-12-03) |
| Branch it was taken from | `ccr-3147b012-y550t7` |
| Path there | `rust/crates/jayos-core/` |

| File | sha256 |
|---|---|
| `Cargo.toml` | `670d93e5d5130428d7c0f76ffd18acaeceda1d3119c99b8d3e6dc3a97e2f4f26` |
| `src/cli.rs` | `db6fa76edaffca30ea00e79df569c065b3ac279c88c8ba0adbd90cbf67871376` |
| `src/emit.rs` | `c9ef26b4a3168c3283f2cc3c98a9a0079aa051982f963573c49429b2e83ceb0a` |
| `src/paths.rs` | `48b009544b9294fcdac5d817acfd9f3376f61f8e0304651309993f508346bf45` |
| `src/proc.rs` | `57a6091627399c710fb5bd470bab5f646c84a1ae6471bdce41fe7c62d6678fe8` |
| `src/pw_route.rs` | `1bdf159258162acd0985e16c6aeeff0091154b636ade246cf9308283ef9282bd` |

`Cargo.toml` takes its version, edition, rust-version and licence from the
workspace, so the same bytes say 2.1.0 here, the package's version, and 1.0.0
in JayOS.

## Why a copy, and not a dependency on JayOS

The package is built by makepkg from this repository alone, and its
`build` step runs `cargo build --frozen`: nothing past crates.io, fetched in
`fetch`, and no JayOS checkout. A `git` dependency on JayOS would fetch the
whole desktop to build two programs, tie each package build to whatever JayOS's
branch held that day, and make this package need the desktop it was moved out
of -- the coupling the move exists to remove.

And JayOS keeps its own: `jayos-privacy`, the microphone and camera indicator,
stays there and uses every function of `pw_route` -- `parse_dump`, `inert`,
`device_behind`, `easyeffects_rc` and `easyeffects_device` -- so the module
cannot move whole, and splitting it would leave two halves to keep in step
instead of one copy.

So there are two copies, and a fix to one is a fix to one.
`tests/shell/test-vendored.sh` compares every file here with its sum in the
table above, and fails on a file that differs, a listed file that is gone, and
a source file the table does not list -- so the table is a check of the copy,
not only a record of it.

## Refreshing it

Copy the files above from a later commit of JayOS's `rust/crates/jayos-core/`,
add any module the programs come to use (and declare it in `src/lib.rs`), then
replace both tables -- the sums with `sha256sum` over the new files -- and run
`tests/shell/test-vendored.sh` and `cd rust && cargo test --workspace`.
