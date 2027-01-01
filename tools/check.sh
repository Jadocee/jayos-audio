#!/usr/bin/env bash
#
# Everything this repository checks, in one run.
#
#   tools/check.sh
#
# Exit 0: everything that ran passed; the cases a suite ran past without
# exercising -- its counted skips, `  skip ...` lines -- are named in the
# summary, and the last line says how many. 1: something failed. 2: nothing
# failed but a whole suite could not run -- no jq, no socat, no python3, no ShellCheck --
# which is a different answer from "clean" and is reported as one. A check
# that examined nothing must not be counted as a check that found nothing,
# and a run that skipped a case must not end on the line a full run prints.
#
# The same three statuses as jayos's suites, because jayos's installer reads
# its own suites' answers the same way and holds its side of the contract to
# the copy of contract/ it vendors from here.
#
# The plugin is not built here. packaging/steps.sh's `check` is what proves a
# built plugin, and it runs inside a package build, where the plugin is; what
# this runs is everything that needs no Rust toolchain and no network -- and
# rust/, this tree's own two programs, where cargo is installed: built, their
# unit tests, Clippy's verdict and rustfmt's, and then
# tests/shell/test-audio-state.sh over the build just made. Where cargo is
# not, that step is "not exercised", and the suite says the same of itself,
# finding nothing built. And every script is held to ShellCheck.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2

FAILED=()
SKIPPED=()
PARTIAL=()

# Each step's output, kept for the skip count below while it streams.
LOG=$(mktemp "${TMPDIR:-/tmp}/jayos-audio-check.XXXXXX") || {
    echo "could not make a scratch file; nothing was examined"
    exit 2
}
trap 'rm -f "$LOG"' EXIT

step() { printf '\n\033[1m%s\033[0m\n' "$1"; }

# run <name> <command...>: 0 passes, 2 is "could not run", anything else fails.
#
# A 0 is not the whole answer. Two suites here run past cases the machine
# cannot ask -- test-engine.sh's no-LADSPA_PATH remedy where the plugin is
# installed; test-contract.sh's overlay where unshare is refused, and its
# check.sh inside git where there is no git -- and say so with a counted
# `  skip ...` line while exiting 0, because a machine that has the plugin
# is not a machine with findings. Looking at the status alone, this then
# ended on "ok, nothing to fix", byte for byte what a run that asked
# everything prints. So the skips of a suite that passed are collected and
# named in the summary, and the status is left alone -- jayos's install.sh
# does the same in its skips_within(), for the same reason. The skips of a
# suite that failed or could not run are not: FAILED and "not exercised"
# already say more. `^  skip ` with its trailing space, the shape every
# suite's skip() prints.
run() {
    local name="$1" status line
    shift
    "$@" | tee "$LOG"
    status=${PIPESTATUS[0]}
    case $status in
        0)  while IFS= read -r line; do
                PARTIAL+=("$name: ${line#  skip }")
            done < <(grep -E '^  skip ' "$LOG")
            ;;
        2) SKIPPED+=("$name") ;;
        *) FAILED+=("$name") ;;
    esac
}

# The files git knows of, tracked or not yet added, or every file in the
# tree outside a git checkout -- where `git ls-files` lists nothing, and a
# step over nothing would report clean having examined nothing.
#
# Untracked as well as tracked, minus what .gitignore names (rust/target/,
# and makepkg's src/, pkg/ and the fork's mirror): tracked alone skipped every
# file not yet added, so a new script with a fault in it passed both steps
# below. A tracked file
# deleted from the work tree is listed too, and is passed over rather than
# reported, and so is a link, which is checked where it points.
known_files() {
    # "true", not merely exit 0: inside a .git directory it exits 0 and
    # prints "false", and ls-files there lists nothing.
    if [[ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" == true ]]; then
        git ls-files --cached --others --exclude-standard
    else
        find . \( -path ./.git -o -path ./rust/target -o -path ./packaging/arch/src -o -path ./packaging/arch/pkg \
                -o -path ./packaging/arch/DeepFilterNetPlus \) -prune \
            -o -type f -print | sed 's|^\./||'
    fi
}

# The shell scripts among them: every `.sh`, and every other file whose
# first line is a sh or bash shebang, as JayOS's check_shellcheck draws the
# line. The recipe is not one: it has no shebang, its fields are variables
# only makepkg reads, and namcap is its linter; the syntax step below still
# parses it.
shell_scripts() {
    local path first
    while IFS= read -r path; do
        [[ -f "$path" && ! -L "$path" ]] || continue
        if [[ "$path" == *.sh ]]; then
            printf '%s\n' "$path"
            continue
        fi
        # At most a line's start: a binary has no newline to stop at.
        first=""
        IFS= read -r -n 128 first <"$path" 2>/dev/null
        [[ "$first" =~ ^\#![[:space:]]*/[^[:space:]]*/(env[[:space:]]+(-S[[:space:]]+)?)?(ba)?sh([[:space:]]|$) ]] \
            && printf '%s\n' "$path"
    done < <(known_files)
}

step "shell syntax"
syntax() {
    local f bad=0 n=0
    while IFS= read -r f; do
        n=$((n + 1))
        bash -n "$f" || { echo "  syntax error in $f"; bad=1; }
    done < <(shell_scripts; [[ -f packaging/arch/PKGBUILD ]] && echo packaging/arch/PKGBUILD)
    if (( n == 0 )); then
        echo "  no scripts found; this step examined nothing"
        return 2
    fi
    echo "  $n files parse"
    return "$bad"
}
run "shell syntax" syntax

step "contract"
run "contract" bash tools/contract.sh

# rust/: the build first, so that test-audio-state.sh below has a program to
# run -- `cargo test` builds the bins' test harnesses, not the bins -- and the
# suite is pointed at that build, the debug one, rather than left to find a
# release binary some earlier run left, which may predate the source. --locked,
# as packaging/steps.sh fetches: a lock this would have to change is a
# defect, not a refresh. Clippy's check and rustfmt's where each answers;
# where one does not, a counted skip, since a machine with cargo and no
# Clippy or rustfmt is not one with findings.
step "rust/: build, tests, Clippy and format"
rust_checks() {
    if ! command -v cargo >/dev/null 2>&1; then
        echo "  no cargo, so rust/ was not built or tested"
        return 2
    fi
    # rust/.cargo/config.toml links both with mold. Where mold is not
    # installed an empty RUSTFLAGS, which cargo takes in place of that file's
    # flags, links them with Rust's own linker instead, and the summary counts
    # the link as not exercised: the programs are still built and tested, by
    # a linker that is not the one packaging/steps.sh refuses to build without.
    local -a link=()
    if ! command -v ld.mold >/dev/null 2>&1; then
        link=(RUSTFLAGS=)
        echo "  skip linking rust/ with mold not exercised: mold is not installed (pacman -S mold)"
    fi
    ( cd rust && env "${link[@]}" cargo build --locked --workspace ) || return 1
    ( cd rust && env "${link[@]}" cargo test --locked --workspace ) || return 1
    # Clippy, warnings refused, under the rust-version rust/Cargo.toml
    # declares: its incompatible_msrv lint names a call that version does not
    # have, so the floor the manifest states is one the code keeps. Through
    # the link array as the build is, since it links the build scripts it
    # runs.
    if cargo clippy --version >/dev/null 2>&1; then
        ( cd rust && env "${link[@]}" cargo clippy --locked --workspace --all-targets -- -D warnings ) || return 1
        echo "  clippy finds nothing in rust/, its rust-version among it"
    else
        echo "  skip clippy not exercised: cargo clippy is not installed"
    fi
    if cargo fmt --version >/dev/null 2>&1; then
        ( cd rust && cargo fmt --all --check ) || return 1
        echo "  rust/ is formatted as rust/rustfmt.toml says"
    else
        echo "  skip rustfmt not exercised: cargo fmt is not installed"
    fi
}
run "rust/" rust_checks
[[ -x rust/target/debug/jayos-audio-state ]] \
    && export JAYOS_AUDIO_STATE_BIN="$ROOT/rust/target/debug/jayos-audio-state"

# Every shell script, against ShellCheck at severity warning, with JayOS's
# own command for its scripts: -x and SCRIPTDIR, from the root, so that a
# `source` is followed both where its path is written from the script and
# where a `# shellcheck source=` directive names it.
#
# AT WARNING, because info and style are what ShellCheck itself files as a
# matter of taste, and a gate over taste is argued with rather than obeyed. A
# finding that is wrong for the code it is on is disabled on the line above
# that code, `# shellcheck disable=SCxxxx`, with the reason on the line above
# the directive. There is no .shellcheckrc: no rule is wrong everywhere here.
#
# WITHOUT DATAFLOW ANALYSIS, --extended-analysis=false, as JayOS runs it, for
# the memory JayOS measured it taking over large suites. 0.10 is the first
# ShellCheck to take the option, and 0.9 refuses it: a refusal, or a file it
# could not read, is a ShellCheck that could not check, which is not a pass.
# So is no ShellCheck at all: this step's subject is ShellCheck's answer, and
# without one it has examined nothing.
step "ShellCheck"
shellcheck_all() {
    local status
    local -a files=()
    if ! command -v shellcheck >/dev/null 2>&1; then
        echo "  no shellcheck, so no script was checked against it (pacman -S shellcheck)"
        return 2
    fi
    mapfile -t files < <(shell_scripts)
    if (( ${#files[@]} == 0 )); then
        echo "  no shell scripts found; this step examined nothing"
        return 2
    fi
    shellcheck -x -P SCRIPTDIR -S warning --extended-analysis=false -- "${files[@]}"
    status=$?
    case $status in
        0)  echo "  ShellCheck $(shellcheck --version | sed -n 's/^version: //p') finds nothing at warning or above in ${#files[@]} scripts" ;;
        1)  return 1 ;;
        *)  echo "  ShellCheck could not check (exit $status): 3 and 4 are an option it does not take, so 0.10 or later is wanted"
            return 2 ;;
    esac
}
run "ShellCheck" shellcheck_all

# nullglob, so a tree with no suites runs none rather than one named by the
# unexpanded pattern -- which failed as "No such file or directory" -- and the
# count says so: no suites is "examined nothing", not "nothing failed".
shopt -s nullglob
suites=(tests/shell/test-*.sh)
shopt -u nullglob
if (( ${#suites[@]} == 0 )); then
    echo "  no suites under tests/shell; nothing was examined there"
    SKIPPED+=("tests/shell")
fi
for suite in ${suites[@]+"${suites[@]}"}; do
    step "$suite"
    run "$suite" bash "$suite"
done

echo
if (( ${#FAILED[@]} )); then
    printf 'FAILED: %s\n' "${FAILED[@]}"
fi
if (( ${#SKIPPED[@]} )); then
    printf 'not exercised: %s\n' "${SKIPPED[@]}"
fi
if (( ${#PARTIAL[@]} )); then
    echo "ran, but not every case:"
    printf '  %s\n' "${PARTIAL[@]}"
fi
if (( ${#FAILED[@]} )); then
    exit 1
elif (( ${#SKIPPED[@]} )); then
    exit 2
fi
if (( ${#PARTIAL[@]} )); then
    echo "ok, nothing to fix; ${#PARTIAL[@]} case(s) not exercised, listed above"
else
    echo "ok, nothing to fix"
fi
