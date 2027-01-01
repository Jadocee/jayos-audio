#!/usr/bin/env bash
#
# Source guards: properties of the shipped scripts that no behavioural test
# can hold, because each is about what the code never says.
#
#   tests/shell/test-source-guards.sh
#
# Exit 0: every guard holds. 1: one does not -- or the lines a guard is about
# could not be found, which is reported as a failure, never as a pass: a grep
# for something forbidden passes over a file that is missing, emptied or
# rewritten past recognition, and that pass would be evidence of nothing.
# There is no exit 2. Everything here needs only bash, coreutils, sed, grep
# and awk, and a file this tree ships being absent is a defect in the tree,
# not a tool the machine lacks; the three readings that need more --
# python3's tomllib, systemd-analyze, and cargo-audit with an advisory
# database and jq to read its report -- are each a counted skip where it is
# missing.
#
# The nine guards, each with its reason where it runs:
#
#   1. src/jayos-audio reads no settings.
#   2. Never the global bypass, never the command line's -b or -l, never
#      hide_window.
#   3. The library's copy has no path back into jayos.
#   4. The engine sources its library from its own resolved directory, and
#      nothing else.
#   5. packaging/steps.sh: the cargo flags that pick the full model and pin
#      the dependencies, no release-lto, no `| grep -q` (nor in the engine or
#      the library, which run under the same pipefail).
#   6. packaging/arch/PKGBUILD runs no cargo of its own.
#   7. packaging/patches/ is the patches reviewed, each pinned by its
#      sha256, and they change the plugin's code and tests and nothing else,
#      but for one change to Cargo.lock: the crates it moves and their
#      versions named, and the advisories it fixes audited where cargo-audit
#      is installed. Each patch gives its reason and is named in the
#      document.
#   8. rust/.cargo/config.toml links the programs with mold, with the flag
#      packaging/steps.sh appends.
#   9. The hosts' units sandbox each host as far as it is known to bear it,
#      and no further.
#
# Guard 2 overlaps tests/shell/test-engine.sh's "what the code never does",
# which strips whole-line comments only; this one strips trailing ones too and
# refuses to pass over code it could not find. Guard 1 has a behavioural
# counterpart there -- a settings.json where jayos keeps one changes nothing
# -- and is the half that holds for the code paths no case drives.
#
# COMMENTS ARE STRIPPED BEFORE EVERY GREP, whole-line and trailing. The
# engine's header names settings.json, micDenoise, `easyeffects -b` and
# global_bypass in prose, at length, because it explains why the code never
# does those things; the library's header names hypr/denoise.sh and
# toggle_global_bypass; steps.sh's comments name release-lto and `grep -q`. A
# grep over the raw files would fail on the explanations, and a grep for a
# positive line (the HERE assignment, say) would be satisfied by a comment
# quoting it over a tree where the code was deleted.
#
# The stripping is textual, not a shell parser: a `#` after whitespace ends
# the line. That is right for every line of the four files today (each `#`
# after code on a line is a real comment -- checked by reading every such
# line when this was written), and would be wrong for a quoted string holding
# " #" -- which would lose its tail, never gain one: the cut falls where
# the original had whitespace, and every pattern here treats a line's end
# as it treats whitespace, so it can make a positive guard fail and cannot
# make a negative guard trip. Lines inside a
# heredoc that open with `#` would be dropped the same way; the one heredoc
# here, the engine's preset, has none.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENGINE="$ROOT/src/jayos-audio"
LIB="$ROOT/src/easyeffects-lib.sh"
STEPS="$ROOT/packaging/steps.sh"
RECIPE="$ROOT/packaging/arch/PKGBUILD"

PASS=0
FAIL=0
pass() { printf '  \033[32mok\033[0m   %s\n' "$1"; PASS=$((PASS + 1)); }
bad()  { printf '  \033[31mfail\033[0m %s\n' "$1"; FAIL=$((FAIL + 1)); }

# The offending lines under a failure, so it says where without a second run.
show() { sed -n '1,5s/^/         | /p' <<<"$1"; }

# code <file>: the file with its comments gone and its continued lines joined.
#
# Whole-line comments first, then trailing ones (a `#` after a space or tab),
# THEN the joining: bash does not continue a comment that ends in a
# backslash, so joining first would glue the next code line onto a comment
# and delete both. Joined because steps.sh splits `cargo tree` over two
# lines, and a flag on the second line is still a flag of the command.
code() { # code <file>
    sed -E '/^[[:space:]]*#/d; s/[[:space:]]+#.*$//' "$1" \
        | sed -E -e ':join' -e '/\\$/ { N; s/\\\n[[:space:]]*/ /; b join' -e '}'
}

# Read once. A missing file reads as no code, and every guard over it then
# says it examined nothing.
read_code() { # read_code <file> <label>
    if [[ -f "$1" ]]; then
        code "$1"
    else
        echo "  $2 is missing" >&2
    fi
}
ENGINE_CODE=$(read_code "$ENGINE" src/jayos-audio)
LIB_CODE=$(read_code "$LIB" src/easyeffects-lib.sh)
STEPS_CODE=$(read_code "$STEPS" packaging/steps.sh)
RECIPE_CODE=$(read_code "$RECIPE" packaging/arch/PKGBUILD)

# found <label> <code> <ERE> <what>: 0 when the anchor is there. Every
# negative guard below asks this first, about the lines its question is
# about; a guard whose target is gone fails here rather than passing.
found() {
    if grep -qE "$3" <<<"$2"; then
        return 0
    fi
    bad "$1: $4 could not be found; this check examined nothing"
    return 1
}

# lacks <label> <code> <ERE> <sentence>: pass when no code line matches.
lacks() {
    local hits
    hits=$(grep -E "$3" <<<"$2")
    if [[ -z "$hits" ]]; then
        pass "$1: $4"
    else
        bad "$1: not true that $4"
        show "$hits"
    fi
}

# The engine's dispatch and the library's first request function: what every
# guard over those two files needs to see before it may say anything.
ENGINE_ANCHOR='^case "\$\{1:-\}" in$'
LIB_ANCHOR='^ee_installed\(\)'

# ── 1. the engine reads no settings ──────────────────────────────────────────
#
# WHY. Whether noise suppression SHOULD be on is a person's setting, and it
# belongs to whatever draws the switch -- jayos's
# config/common/scripts/hypr/denoise.sh owns micDenoise and
# micDenoiseStrength and hands this engine `apply on|off <strength>`. The
# engine at jayos bf53d6a sourced "$HERE/../settings.sh" and asked
# `setting micDenoise false` and `setting_strength`, and used QS_TERMINAL; a
# package that still did any of that would break the day jayos moved its
# settings file, and would read a file no other desktop has. The library is
# held to the same, since it runs inside the engine.
#
# The patterns are those reads as they were written: the file names, the
# helper (`setting ` and `setting_`, after a non-word character so that
# ee_apply_noise_setting is not one), the two keys, and any QS_ variable.
echo "the engine reads no settings"
SETTINGS_RE='settings\.(json|sh)|(^|[^[:alnum:]_])setting([[:space:]_]|$)|micDenoise|(^|[^[:alnum:]_])QS_[[:alnum:]_]'
if found "src/jayos-audio" "$ENGINE_CODE" "$ENGINE_ANCHOR" "its verb dispatch"; then
    lacks "src/jayos-audio" "$ENGINE_CODE" "$SETTINGS_RE" \
        "no code line names settings.json, settings.sh, setting, micDenoise or a QS_ variable"
fi
if found "src/easyeffects-lib.sh" "$LIB_CODE" "$LIB_ANCHOR" "ee_installed()"; then
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$SETTINGS_RE" \
        "no code line names settings.json, settings.sh, setting, micDenoise or a QS_ variable"
fi

# ── 2. never the global bypass, never the command line ──────────────────────
#
# WHY. The engine's rule 2: the global bypass is both pipelines at once, and
# muting the microphone's filter with it would silence the speakers'
# equaliser too. Off is "bypass": true inside our own preset. So no
# `global_bypass:<0|1>` and no `toggle_global_bypass` is ever written to the
# socket -- while `get_global_bypass`, the library's QUESTION, is allowed,
# which is why the pattern wants a non-word character before global_bypass.
#
# And never `easyeffects -b` or `-l` (or --bypass, --load-preset): at v8.2.9
# both also send hide_window (the library's header, citing upstream's
# src/command_line_parser.cpp:201 and :229), so every toggle closed an
# EasyEffects window somebody had open. Everything goes through the socket,
# where nothing sends hide_window either. The flag may come after other
# arguments, so the pattern allows any between `easyeffects` and it, up to
# the end of the command.
echo
echo "never the global bypass, never the command line"
BYPASS_RE='toggle_global_bypass|(^|[^[:alnum:]_])global_bypass([^[:alnum:]_]|$)|hide_window'
CLI_RE='(^|[^[:alnum:]_./-])easyeffects([[:space:]]+[^;&|)[:space:]]+)*[[:space:]]+(-[[:alnum:]]*[bl][[:alnum:]]*|--bypass|--load-preset)([[:space:]=]|$)'
if found "src/jayos-audio" "$ENGINE_CODE" "$ENGINE_ANCHOR" "its verb dispatch" \
   && found "src/jayos-audio" "$ENGINE_CODE" 'ee_load_preset input' "the load it sends through the library"; then
    lacks "src/jayos-audio" "$ENGINE_CODE" "$BYPASS_RE" \
        "no code line writes global_bypass, toggle_global_bypass or hide_window"
    lacks "src/jayos-audio" "$ENGINE_CODE" "$CLI_RE" \
        "no code line runs easyeffects -b, -l, --bypass or --load-preset"
fi
if found "src/easyeffects-lib.sh" "$LIB_CODE" '^ee_socket\(\)' "ee_socket(), where every request is written,"; then
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$BYPASS_RE" \
        "no code line writes global_bypass, toggle_global_bypass or hide_window"
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$CLI_RE" \
        "no code line runs easyeffects -b, -l, --bypass or --load-preset"
fi

# ── 3. the library's copy has no path back into jayos ───────────────────────
#
# WHY. src/easyeffects-lib.sh is jayos's config/common/scripts/
# easyeffects-lib.sh at bf53d6a with two edits, and one of them is that
# ee_apply_noise_setting is gone: it ran
#   setsid -f bash "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/hypr/denoise.sh" apply
# -- a path relative to the library, which here is /usr/lib/jayos-denoise/
# hypr/denoise.sh, a file no package installs; and if one did, it would be
# jayos's wrapper, which calls this engine, which would be a loop. A carried
# fix that brought the function back would fail silently: setsid -f reports
# nothing. The engine is held to the same, since its own comment names the
# function (and must not trip this).
echo
echo "no path back into jayos"
JAYOS_RE='ee_apply_noise_setting|denoise\.sh'
if found "src/easyeffects-lib.sh" "$LIB_CODE" '^ee_ensure_running\(\)' "ee_ensure_running(), the function the removed one followed,"; then
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$JAYOS_RE" \
        "no code line names ee_apply_noise_setting or denoise.sh"
fi
if found "src/jayos-audio" "$ENGINE_CODE" "$ENGINE_ANCHOR" "its verb dispatch"; then
    lacks "src/jayos-audio" "$ENGINE_CODE" "$JAYOS_RE" \
        "no code line names ee_apply_noise_setting or denoise.sh"
fi

# ── 4. the library comes from the engine's own resolved directory ───────────
#
# WHY. The package installs the engine at /usr/lib/jayos-denoise/jayos-denoise
# with its library beside it, and /usr/bin/jayos-denoise is a symlink to it
# (packaging/steps.sh, step_package). Run through the link, BASH_SOURCE is
# /usr/bin/jayos-denoise: a directory taken from it without realpath is
# /usr/bin, where there is no library, and a checkout's src/ would work and
# hide that. So HERE must be the realpath's directory, assigned once, before
# the one source line, which must source the library from HERE and nothing
# else -- not jayos's settings.sh (guard 1's reason), not a fixed
# /usr/lib path that a checkout does not have. And the library itself
# sources nothing: whatever it pulled in would run inside the engine too.
echo
echo "the library comes from the engine's own resolved directory"
# A source or `.` at the start of a command: line start, or after ; & | ( {.
SOURCE_RE='(^|[;&|({])[[:space:]]*(source|\.)[[:space:]]+[^[:space:]]'
HERE_SET_RE='(^|[;&|[:space:]])(local[[:space:]]+|readonly[[:space:]]+|export[[:space:]]+|declare([[:space:]]+-[[:alpha:]]+)*[[:space:]]+)?HERE='
HERE_REALPATH_RE='^HERE="?\$\(dirname "\$\(realpath "\$\{BASH_SOURCE(\[0\])?\}"\)"\)"?$'
LIB_SOURCE_RE='^(source|\.)[[:space:]]+"?\$\{?HERE\}?/easyeffects-lib\.sh"?([[:space:]]|$)'
sources=$(grep -nE "$SOURCE_RE" <<<"$ENGINE_CODE")
sets=$(grep -nE "$HERE_SET_RE" <<<"$ENGINE_CODE")
if [[ -z "$sources" ]]; then
    bad "src/jayos-audio: a source line could not be found; this check examined nothing"
else
    n=$(grep -c . <<<"$sources")
    if (( n == 1 )); then
        pass "src/jayos-audio: exactly one code line sources anything"
    else
        bad "src/jayos-audio: $n code lines source something, where one should"
        show "$sources"
    fi
    if grep -qE "^[0-9]+:[[:space:]]*${LIB_SOURCE_RE#^}" <<<"$sources" && (( n == 1 )); then
        pass "and it is \$HERE/easyeffects-lib.sh"
    else
        bad "src/jayos-audio sources something other than \$HERE/easyeffects-lib.sh"
        show "$sources"
    fi
    if [[ -z "$sets" ]]; then
        bad "src/jayos-audio: the HERE assignment could not be found; this check examined nothing"
    else
        m=$(grep -c . <<<"$sets")
        here_line=${sets%%:*}
        here_text=$(sed -E 's/^[0-9]+:[[:space:]]*//' <<<"$sets")
        if (( m != 1 )); then
            bad "HERE is assigned on $m code lines, where one should"
            show "$sets"
        elif grep -qE "$HERE_REALPATH_RE" <<<"$here_text"; then
            pass "HERE is assigned once, as the directory of realpath \"\${BASH_SOURCE[0]}\""
        else
            bad "HERE is not the directory of realpath \"\${BASH_SOURCE[0]}\""
            show "$here_text"
        fi
        if (( m == 1 && here_line < ${sources%%:*} )); then
            pass "and before the library is sourced"
        else
            bad "HERE is not assigned once before the library is sourced"
        fi
    fi
fi
if found "src/easyeffects-lib.sh" "$LIB_CODE" "$LIB_ANCHOR" "ee_installed()"; then
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$SOURCE_RE" "sources nothing"
fi

# ── 5. packaging/steps.sh: the flags that pick the model ────────────────────
#
# WHY. Both recipes call steps.sh, so a flag here reaches both, and the drift
# it guards is silent: without --no-default-features the fork builds the
# low-latency model, and the package installs and loads exactly as before.
# `check` proves the built .so (the inverted feature tree and the embedded
# tarballs), but only of what was built with check's own flags -- so each of
# build, tree and test has to carry the same three: -p deep-filter-ladspa,
# --no-default-features and --frozen (the lockfile is the pin for
# everything the commit id does not cover, and the network is fetch's
# alone). fetch has --locked. Nothing names release-lto: that profile has
# panic = "abort", and the plugin catches the panic an unsupported sample
# rate raises -- an abort would take the sound server with it (steps.sh,
# step_build).
#
# And no pipe into `grep -q`: grep -q exits at the first match, the producer
# takes a SIGPIPE writing the rest, and under steps.sh's pipefail that 141
# failed `nm -D ... | grep -q ladspa_descriptor` over a .so that exports it
# -- RUN against the built plugin, whose nm -D list is 117 lines, two of
# them exported and the other 115 imports (steps.sh, check_plugin). The
# engine and the library run under the same pipefail and are held to it as
# well. Read whole, then searched: `<<<"$var"`.
#
# A cargo command is found where a command starts -- line start, or after
# ; & | ( { or $( -- so `die "cargo build failed"` is a message and not one;
# its flags are read up to the end of that command, so a flag spelled in a
# message on the same line cannot stand in for one on the command.
echo
echo "packaging/steps.sh: the flags that pick the model"
CARGO_RE='(^|[;&|({])[[:space:]]*cargo[[:space:]][^;&|)]*'
has_flag() { grep -qE "(^|[[:space:]])$2([[:space:]]|\$)" <<<"$1"; }
if found "packaging/steps.sh" "$STEPS_CODE" "$CARGO_RE" "a cargo command"; then
    declare -A SEEN=()
    while IFS= read -r cmd; do
        cmd=$(sed -E 's/^[;&|({[:space:]]*//; s/[[:space:]]+$//' <<<"$cmd")
        # The subcommand: the first word after cargo that is not an option.
        sub=$(awk '{ for (i = 2; i <= NF; i++) if ($i !~ /^[-+]/) { print $i; exit } }' <<<"$cmd")
        SEEN[$sub]=1
        case "$sub" in
            build|tree|test)
                missing=()
                grep -qE '(^|[[:space:]])(-p|--package)([[:space:]]+|=)deep-filter-ladspa([[:space:]]|$)' <<<"$cmd" \
                    || missing+=("-p deep-filter-ladspa")
                has_flag "$cmd" --no-default-features || missing+=(--no-default-features)
                has_flag "$cmd" --frozen || missing+=(--frozen)
                if (( ${#missing[@]} == 0 )); then
                    pass "cargo $sub has -p deep-filter-ladspa, --no-default-features and --frozen"
                else
                    bad "cargo $sub lacks ${missing[*]}"
                    show "$cmd"
                fi
                ;;
            fetch)
                if has_flag "$cmd" --locked; then
                    pass "cargo fetch has --locked"
                else
                    bad "cargo fetch lacks --locked"
                    show "$cmd"
                fi
                ;;
            *)
                # A subcommand nothing above examines is a cargo call no
                # flag of this guard was checked on.
                bad "cargo ${sub:-<none>} is a cargo command this guard does not examine"
                show "$cmd"
                ;;
        esac
    done < <(grep -oE "$CARGO_RE" <<<"$STEPS_CODE")
    for sub in fetch build tree test; do
        [[ -n "${SEEN[$sub]:-}" ]] \
            || bad "packaging/steps.sh: cargo $sub could not be found; this check examined nothing"
    done
    lacks "packaging/steps.sh" "$STEPS_CODE" 'release-lto' "no code line names release-lto"
fi
# `|` but not `||`, then grep with -q, --quiet or --silent among its options.
GREPQ_RE='(^|[^|])\|[[:space:]]*(LC_ALL=[^[:space:]]*[[:space:]]+)?grep([[:space:]]+[^;&|[:space:]]+)*[[:space:]]+(-[[:alnum:]]*q[[:alnum:]]*|--quiet|--silent)([[:space:]]|$)'
if found "packaging/steps.sh" "$STEPS_CODE" '(^|[^[:alnum:]_])nm -D ' "the nm -D read of the dynamic symbols"; then
    lacks "packaging/steps.sh" "$STEPS_CODE" "$GREPQ_RE" "nothing is piped into grep -q"
fi
if found "src/jayos-audio" "$ENGINE_CODE" "$ENGINE_ANCHOR" "its verb dispatch"; then
    lacks "src/jayos-audio" "$ENGINE_CODE" "$GREPQ_RE" "nothing is piped into grep -q"
fi
if found "src/easyeffects-lib.sh" "$LIB_CODE" "$LIB_ANCHOR" "ee_installed()"; then
    lacks "src/easyeffects-lib.sh" "$LIB_CODE" "$GREPQ_RE" "nothing is piped into grep -q"
fi

# ── 6. the checkout recipe runs no cargo of its own ─────────────────────────
#
# WHY. Two recipes build this package -- packaging/arch/PKGBUILD and jayos's
# pkgbuilds/jayos-audio/PKGBUILD -- and the whole point of steps.sh is that
# neither spells out a flag. A `cargo build` written into this recipe's
# build() would be a second copy of guard 5's flags that guard 5 does not
# read, and the two recipes would build different plugins with nothing
# failing. So: no word `cargo` in any function body, no cargo command
# anywhere in the file (makedepends=('cargo') is a package name, not a
# command), and each of makepkg's four functions goes through _steps, which
# runs packaging/steps.sh.
echo
echo "packaging/arch/PKGBUILD runs no cargo of its own"
# Every function, one-line or not, each line prefixed with its name.
BODIES=$(awk '
    /^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*\(\)[[:space:]]*\{/ {
        fn = $0; sub(/\(\).*/, "", fn); gsub(/[[:space:]]/, "", fn)
        print fn ": " $0
        open = ($0 !~ /\}[[:space:]]*$/)
        next
    }
    open { print fn ": " $0; if ($0 ~ /^\}/) open = 0 }
' <<<"$RECIPE_CODE")
fns_found=()
for fn in prepare build check package; do
    grep -q "^$fn: " <<<"$BODIES" && fns_found+=("$fn")
done
if (( ${#fns_found[@]} == 0 )); then
    bad "packaging/arch/PKGBUILD: prepare, build, check and package could not be found; this check examined nothing"
else
    if (( ${#fns_found[@]} == 4 )); then
        pass "prepare, build, check and package are all there to read"
    else
        bad "of prepare, build, check and package, only ${fns_found[*]} could be found"
    fi
    lacks "packaging/arch/PKGBUILD" "$BODIES" '(^|[^[:alnum:]_-])cargo([^[:alnum:]_-]|$)' \
        "no function body names cargo"
    lacks "packaging/arch/PKGBUILD" "$RECIPE_CODE" "$CARGO_RE" "no cargo command anywhere in the file"
    for fn in "${fns_found[@]}"; do
        if grep -qE '(^|[[:space:]])_steps[[:space:]]+[a-z]+' < <(grep -E "^$fn: " <<<"$BODIES"); then
            pass "$fn() goes through _steps"
        else
            bad "$fn() does not call _steps"
        fi
    done
    if grep -qE 'packaging/steps\.sh' < <(grep -E '^_steps: ' <<<"$BODIES"); then
        pass "and _steps runs packaging/steps.sh"
    else
        bad "_steps could not be found running packaging/steps.sh; the functions' calls examined nothing"
    fi
fi

# ── 7. the patches change the plugin's code and tests, and nothing else ─────
#
# WHY. steps.sh proves which model is inside the .so from the resolved
# feature tree and from the .so's own bytes, and pins every dependency with
# --locked and --frozen; a patch is applied before all of it. One that
# touched a Cargo.toml could turn the low-latency model back on or add a
# crate, one that touched Cargo.lock would move what --locked pins with no
# proof noticing, and one that touched models/ would change the tarball the
# .so is compared against. So a patch may change files under ladspa/src/ and
# ladspa/tests/ -- the plugin and its tests -- and no other, but for the one
# change to the lock below. And each says why in its own header, a Subject:
# line as git format-patch writes one, and docs/DEEPFILTERNET.md names it:
# the document says what the plugin is, and a patch it did not name would be
# a plugin it does not describe. A tree with no patch fails here, because
# then this guard examined nothing; whoever removes the last patch removes
# this guard with it.
#
# EVERY PATCH IS PINNED BY ITS SHA256, in PATCH_PINS. The rules above say
# what a patch may touch; only its bytes say that it is the patch that was
# read, and a patch is code the package builds into the .so from a source
# the pin does not cover. So a patch changed, added or taken away fails here
# until a reviewer pins the change, and pinning one is pasting
# `sha256sum *.patch`, run in packaging/patches/, over the lines it replaces.
#
# THE ONE CHANGE TO THE LOCK. The lock is what an attack on the supply chain
# would change: --locked and --frozen build whatever it names, and a crate
# moved to a release nobody read would be inside the .so with every proof
# above passing. But the fork's lock at the pin names releases RustSec has
# advisories against, and the fork has no release that moves them and is
# not this repository's to release. So LOCK_PATCH alone may change
# Cargo.lock, and only as it was reviewed. Its bytes are pinned, as every
# patch's are; it changes Cargo.lock and no other file; and what it does to the
# lock is LOCK_MOVES and no more -- each crate there moved once, from the
# version named to the release named, its checksum with it, and every other
# line it changes either inside one of those crates' own entries or a
# dependency's reference to one by version, re-pointed from the old version
# to the new. A name, a source or a [[package]] line changed anywhere, or a
# version or a checksum outside those entries, is refused, so no crate is
# added, dropped, re-sourced or moved that the table does not name. The hash
# holds the bytes and the table says what they were reviewed to do, so a
# patch that does more is refused even with its hash pinned again. cargo
# checks every crate it downloads against the checksum the lock names, and a
# crates.io release never changes, so a wrong checksum fails the fetch
# rather than admitting another crate. And a LOCK_PATCH that is gone fails
# here: the advisories it fixes would be back in the build with nothing
# saying so.
#
# Where cargo-audit, an advisory database and jq are installed, the entries
# the patch replaces and the entries it writes are each written out as a
# lock of their own and audited, offline: every advisory LOCK_MOVES names has
# to be reported against the first, which shows that the database knows it
# and that it is against the version replaced, and none against the second.
# Without the three, or with a database that does not hold an advisory yet,
# that reading is a counted skip, as the other readings that need more are.
echo
echo "packaging/patches/: the plugin's code and tests, and nothing else"
DOC="$ROOT/docs/DEEPFILTERNET.md"
# Each patch as it was reviewed, a line each, as sha256sum prints it.
PATCH_PINS=(
    "5a0641b1783333d22471d6481dca7667268bcf2cfed694ae7e003e6664382c3b  0001-ladspa-hold-headroom-above-the-host-quantum.patch"
    "7546e46e871db4307c024b9413063ace71bbd888bc7fb792a5115cab72766da3  0002-ladspa-stop-and-join-the-worker-on-drop.patch"
    "0290f37d8ce3607ebc2ca31562377f69d9856db3e6b813376125f01f27f7da85  0003-cargo-lock-move-advised-crates-to-fixed-releases.patch"
)
declare -A PINNED=()
for pin in "${PATCH_PINS[@]}"; do
    read -r sum pinned_name <<<"$pin"
    PINNED[$pinned_name]=$sum
done
LOCK_PATCH=0003-cargo-lock-move-advised-crates-to-fixed-releases.patch
# What it was reviewed to do: a crate, the version the pin locks, the
# release that fixes it, and the advisories that release fixes. Each is the
# smallest release its advisory names as patched, and one every requirement
# on the crate already allows, so no Cargo.toml has to change for it.
LOCK_MOVES=(
    "crossbeam-channel 0.5.12 0.5.15 RUSTSEC-2025-0024"
    "bytes 1.6.0 1.11.1 RUSTSEC-2026-0007"
    "tar 0.4.40 0.4.45 RUSTSEC-2026-0067,RUSTSEC-2026-0068"
    "anyhow 1.0.82 1.0.103 RUSTSEC-2026-0190"
    "memmap2 0.9.4 0.9.11 RUSTSEC-2026-0186"
    "rand 0.8.5 0.8.6 RUSTSEC-2026-0097"
)
PATCH_FILES=()
for p in "$ROOT"/packaging/patches/*.patch; do
    [[ -f "$p" ]] && PATCH_FILES+=("$p")
done
# One name per line, for the lines that list what a patch touched.
joined() { awk 'NR > 1 { printf "," } { printf "%s", $0 } END { print "" }'; }

# lock_changes < <patch>: what a patch does to Cargo.lock, a record a line --
#   move <crate> <old> <new> <source>  a version line changed in <crate>'s entry
#   sum <crate> <old> <new>            its checksum line
#   dep <crate> <-|+> <line>           a line of a dependency list changed, in
#                                      <crate>'s entry, or - where the hunk
#                                      does not show whose
#   stray <-|+><line>                  any other line changed
# An entry is named by the name line above it in the hunk, which git's three
# lines of context always show above a version: Cargo.lock writes a version
# straight under its name. A missing version or checksum reads as -. Hunks
# are read by the counts in their headers, as git apply reads them, so the
# "-- " git format-patch signs a patch with is not taken for a line removed;
# another file's hunks are counted past and not read, since the loop refuses
# the file itself.
lock_changes() {
    awk '
        function flush() {
            if (blk != "" && (ov != "" || nv != ""))
                print "move", blk, (ov == "" ? "-" : ov), (nv == "" ? "-" : nv), (src == "" ? "-" : src)
            if (blk != "" && (os != "" || ns != ""))
                print "sum", blk, (os == "" ? "-" : os), (ns == "" ? "-" : ns)
            blk = ""; ov = ""; nv = ""; os = ""; ns = ""; src = ""
        }
        function quoted(s) { sub(/^[a-z]+ = "/, "", s); sub(/"$/, "", s); return s }
        /^diff --git / { flush(); indiff = 1; inlock = ($3 == "a/Cargo.lock"); next }
        indiff && left_old == 0 && left_new == 0 && /^@@ -[0-9]+(,[0-9]+)? \+[0-9]+(,[0-9]+)? @@/ {
            flush()
            left_old = split(substr($2, 2), a, ",") > 1 ? a[2] + 0 : 1
            left_new = split(substr($3, 2), b, ",") > 1 ? b[2] + 0 : 1
            next
        }
        left_old > 0 || left_new > 0 {
            sign = substr($0, 1, 1); text = substr($0, 2)
            if (sign == "\\") next
            if (sign == " ") { left_old--; left_new-- }
            else if (sign == "-") left_old--
            else if (sign == "+") left_new--
            else { print "stray", $0; left_old = 0; left_new = 0; next }
            if (!inlock) next
            if (text == "[[package]]") { flush(); if (sign != " ") print "stray", sign text; next }
            if (text ~ /^name = "[^"]*"$/) {
                flush()
                if (sign != " ") print "stray", sign text
                else blk = quoted(text)
                next
            }
            if (sign == " ") { if (text ~ /^source = "[^"]*"$/) src = quoted(text); next }
            if (blk != "" && text ~ /^version = "[^"]*"$/) {
                if (sign == "-") ov = quoted(text); else nv = quoted(text)
                next
            }
            if (blk != "" && text ~ /^checksum = "[0-9a-f]+"$/ && length(quoted(text)) == 64) {
                if (sign == "-") os = quoted(text); else ns = quoted(text)
                next
            }
            if (text == "dependencies = [" || text == "]" || text ~ /^ "[^"]+",?$/) {
                print "dep", (blk == "" ? "-" : blk), sign, text
                next
            }
            print "stray", sign text
        }
        END { flush() }
    '
}

# lock_patch_holds <patch>: the guard's half for LOCK_PATCH. The touched
# files are the loop's.
lock_patch_holds() {
    local p=$1 name=${1##*/} records row crate old new ids got kind blk sign text
    local ref_re='^"([^" ]+) ([^" ]+)",?$'
    local -A OLD=() NEW=() DROPS=() ADDS=()
    records=$(lock_changes < "$p")
    for row in "${LOCK_MOVES[@]}"; do
        read -r crate old new ids <<<"$row"
        OLD[$crate]=$old
        NEW[$crate]=$new
        got=$(awk -v c="$crate" '$1 == "move" && $2 == c { print $3, $4, $5 }' <<<"$records")
        if [[ "$got" == "$old $new registry+https://github.com/rust-lang/crates.io-index" ]]; then
            pass "$name moves $crate from $old to $new, on crates.io"
        elif [[ -z "$got" ]]; then
            bad "$name does not move $crate: the lock after it keeps $old, which ${ids//,/ and } is against"
        else
            bad "$name moves $crate as '$(paste -sd';' - <<<"$got")', where the table says $old to $new, on crates.io"
        fi
        got=$(awk -v c="$crate" '$1 == "sum" && $2 == c && $3 ~ /^[0-9a-f]+$/ && $4 ~ /^[0-9a-f]+$/ && $3 != $4 { n++ } END { print n + 0 }' <<<"$records")
        if [[ "$got" == 1 ]]; then
            pass "and its checksum with it"
        else
            bad "$name does not change $crate's checksum once, from one sum to another"
        fi
    done
    while read -r kind blk sign text; do
        [[ -n "$kind" ]] || continue
        case "$kind" in
            move)
                [[ -n "${OLD[$blk]:-}" ]] || bad "$name moves $blk, which the table does not name"
                ;;
            sum)
                [[ -n "${OLD[$blk]:-}" ]] || bad "$name changes the checksum of $blk, which the table does not name"
                ;;
            dep)
                # Inside a moved crate's own entry, its new release's
                # dependencies; anywhere else, only a reference to a moved
                # crate by version, from the old one to the new.
                [[ -n "${OLD[$blk]:-}" ]] && continue
                if [[ "$text" =~ $ref_re && -n "${OLD[${BASH_REMATCH[1]}]:-}" ]]; then
                    crate=${BASH_REMATCH[1]}
                    if [[ "$sign" == - && "${BASH_REMATCH[2]}" == "${OLD[$crate]}" ]]; then
                        DROPS[$crate]=$(( ${DROPS[$crate]:-0} + 1 ))
                        continue
                    elif [[ "$sign" == + && "${BASH_REMATCH[2]}" == "${NEW[$crate]}" ]]; then
                        ADDS[$crate]=$(( ${ADDS[$crate]:-0} + 1 ))
                        continue
                    fi
                fi
                bad "$name changes a dependency outside the entries it moves: $sign$text"
                ;;
            stray)
                bad "$name changes a line no move needs: ${blk}${sign:+ $sign}${text:+ $text}"
                ;;
            *)
                bad "$name could not be read as a change to Cargo.lock: $kind $blk $sign $text"
                ;;
        esac
    done <<<"$records"
    for row in "${LOCK_MOVES[@]}"; do
        read -r crate _ <<<"$row"
        if [[ "${DROPS[$crate]:-0}" != "${ADDS[$crate]:-0}" ]]; then
            bad "$name drops ${DROPS[$crate]:-0} references to $crate ${OLD[$crate]} and adds ${ADDS[$crate]:-0} to ${NEW[$crate]}"
        elif [[ "${DROPS[$crate]:-0}" != 0 ]]; then
            pass "and re-points the ${DROPS[$crate]} references to $crate by version"
        fi
    done
    lock_patch_audited "$name" "$records"
}

# lock_patch_audited <name> <records>: the entries the patch replaces, and
# the ones it writes, under cargo audit. --no-fetch and --no-yanked, so that
# nothing is asked of the network; --stale, since an old database is still
# evidence about the advisories it holds, and the first lock shows that it
# holds them. The skips each name what the machine lacks.
lock_patch_audited() {
    local name=$1 records=$2 db audit side lock report row crate old new ids id unlisted="" scratch
    db="${CARGO_HOME:-$HOME/.cargo}/advisory-db"
    audit=$(command -v cargo-audit) || audit=""
    if [[ -z "$audit" ]]; then
        echo "  skip $name under cargo audit not exercised: no cargo-audit"
        return
    elif ! command -v jq >/dev/null 2>&1; then
        echo "  skip $name under cargo audit not exercised: no jq to read its report"
        return
    elif [[ ! -d "$db/crates" ]]; then
        echo "  skip $name under cargo audit not exercised: no advisory database at $db"
        return
    fi
    for row in "${LOCK_MOVES[@]}"; do
        read -r crate old new ids <<<"$row"
        for id in ${ids//,/ }; do
            [[ -f "$db/crates/$crate/$id.md" ]] || unlisted+=" $id"
        done
    done
    if [[ -n "$unlisted" ]]; then
        echo "  skip $name under cargo audit not exercised: the database at $db does not hold$unlisted"
        return
    fi
    scratch=$(mktemp -d "${TMPDIR:-/tmp}/jayos-audio-lock.XXXXXX") || {
        echo "  skip $name under cargo audit not exercised: no scratch directory for its locks"
        return
    }
    # Each side's entries as the patch has them, less the dependency lists,
    # which would name packages these locks do not hold; an entry with no
    # version on a side is not written on it, and the checks below say so.
    for side in old new; do
        lock="$scratch/$side.lock"
        awk -v side="$side" '$1 == "move" && (side == "old" ? $3 : $4) != "-" { print $2, (side == "old" ? $3 : $4) }' \
            <<<"$records" > "$scratch/$side.entries"
        { echo 'version = 3'
          awk -v side="$side" '
              $1 == "move" && (side == "old" ? $3 : $4) != "-" {
                  v[$2] = (side == "old" ? $3 : $4); s[$2] = $5; order[++n] = $2
              }
              $1 == "sum" { c[$2] = (side == "old" ? $3 : $4) }
              END {
                  for (i = 1; i <= n; i++) {
                      k = order[i]
                      printf "\n[[package]]\nname = \"%s\"\nversion = \"%s\"\n", k, v[k]
                      if (s[k] != "-") printf "source = \"%s\"\n", s[k]
                      if (c[k] ~ /^[0-9a-f]+$/) printf "checksum = \"%s\"\n", c[k]
                  }
              }' <<<"$records"
        } > "$lock"
        report=$("$audit" audit --no-fetch --no-yanked --stale --db "$db" --file "$lock" --json 2>"$scratch/$side.err" \
                 | jq -r 'select(.database["advisory-count"] > 0)
                          | "ran", ((.vulnerabilities.list[]?, (.warnings // {} | .[]? | .[]?))
                                    | select(.advisory != null)
                                    | "\(.advisory.id) \(.package.name) \(.package.version)")' 2>/dev/null)
        if [[ "$(head -n 1 <<<"$report")" != ran ]]; then
            echo "  skip $name under cargo audit not exercised: cargo-audit did not run here: $(head -n 1 "$scratch/$side.err")"
            rm -rf "${scratch:?}"
            return
        fi
        printf '%s\n' "$report" > "$scratch/$side.report"
    done
    for row in "${LOCK_MOVES[@]}"; do
        read -r crate old new ids <<<"$row"
        for id in ${ids//,/ }; do
            if grep -qxF "$id $crate $old" "$scratch/old.report"; then
                pass "cargo audit reports $id against $crate $old, the entry the patch replaces"
            else
                bad "cargo audit does not report $id against $crate $old, so the entry the patch replaces is not the one $id is against"
            fi
            if ! grep -qxF "$crate $new" "$scratch/new.entries"; then
                bad "$name writes no $crate $new for cargo audit to find $id gone from"
            elif grep -q "^$id " "$scratch/new.report"; then
                bad "cargo audit still reports $id against what $name writes: $(grep "^$id " "$scratch/new.report" | paste -sd';' -)"
            else
                pass "and nothing against $crate $new, the entry it writes"
            fi
        done
    done
    rm -rf "${scratch:?}"
}

if (( ${#PATCH_FILES[@]} == 0 )); then
    bad "packaging/patches/ holds no patch; this guard examined nothing"
else
    lock_seen=0
    declare -A PRESENT=()
    for p in "${PATCH_FILES[@]}"; do
        name=${p##*/}
        PRESENT[$name]=1
        sum=$(sha256sum < "$p" | cut -d' ' -f1)
        if [[ -z "${PINNED[$name]:-}" ]]; then
            bad "$name is pinned by no sha256; a patch is applied to the fork only once its bytes are reviewed and pinned here"
        elif [[ "$sum" == "${PINNED[$name]}" ]]; then
            pass "$name is the patch reviewed, by its sha256"
        else
            bad "$name's sha256 is $sum, not the ${PINNED[$name]} reviewed; an edit is pinned only once it is reviewed"
        fi
        touched=$(sed -n -E 's|^diff --git a/([^ ]+) b/.*$|\1|p; s|^\+\+\+ b/(.*)$|\1|p' "$p" | awk '!seen[$0]++')
        if [[ -z "$touched" ]]; then
            bad "$name names no file; it is no patch git apply would read"
            continue
        fi
        if [[ "$name" == "$LOCK_PATCH" ]]; then
            lock_seen=1
            outside=$(grep -vxF 'Cargo.lock' <<<"$touched") || true
        else
            outside=$(grep -vE '^ladspa/(src|tests)/' <<<"$touched") || true
        fi
        if [[ -z "$outside" ]]; then
            pass "$name changes only $(joined <<<"$touched")"
        else
            bad "$name changes what no patch may: $(joined <<<"$outside")"
        fi
        if grep -qE '^Subject: .+' "$p"; then
            pass "$name says what it does in a Subject: line"
        else
            bad "$name has no Subject: line; git format-patch writes one, with the reason under it"
        fi
        if [[ -f "$DOC" ]] && grep -qF "$name" "$DOC"; then
            pass "docs/DEEPFILTERNET.md names $name"
        else
            bad "docs/DEEPFILTERNET.md does not name $name"
        fi
        [[ "$name" == "$LOCK_PATCH" ]] && lock_patch_holds "$p"
    done
    if (( ! lock_seen )); then
        bad "packaging/patches/$LOCK_PATCH, the one change the lock may take, is gone; the advisories it fixes are back in the build"
    fi
    # A pin whose patch is gone is a change to what the fork is built with
    # as much as an edit is, and is pinned away only once it is reviewed.
    while IFS= read -r name; do
        [[ -n "$name" && "$name" != "$LOCK_PATCH" && -z "${PRESENT[$name]:-}" ]] \
            && bad "packaging/patches/$name is pinned, and gone; a patch is taken away only with its pin"
    done < <(printf '%s\n' "${!PINNED[@]}" | LC_ALL=C sort)
fi

echo
echo "rust/.cargo/config.toml: mold links the programs"
# One setting, as a TOML reader reads it: mold's flag for the x86_64 target,
# which tools/check.sh's `cd rust && cargo` reads. packaging/steps.sh does not
# rely on it (makepkg's RUSTFLAGS replaces it) and appends the same flag
# itself, which tests/shell/test-steps.sh holds; the two spell it alike.
MOLD_CFG="$ROOT/rust/.cargo/config.toml"
if [[ ! -f "$MOLD_CFG" ]]; then
    bad "rust/.cargo/config.toml is gone, and nothing links the programs with mold"
elif python3 -c 'import tomllib' 2>/dev/null; then
    got=$(python3 -I -c 'import json, sys, tomllib; print(json.dumps(tomllib.load(open(sys.argv[1], "rb")), sort_keys=True))' "$MOLD_CFG" 2>&1)
    want='{"target": {"x86_64-unknown-linux-gnu": {"rustflags": ["-C", "link-arg=-fuse-ld=mold"]}}}'
    if [[ "$got" == "$want" ]]; then
        pass "it holds one setting: mold, as the x86_64 linker's argument"
    else
        bad "rust/.cargo/config.toml reads as $got, not $want"
    fi
else
    echo "  skip rust/.cargo/config.toml as TOML not exercised: no python3 with tomllib"
fi
if grep -qxF 'MOLD_FLAG="-C link-arg=-fuse-ld=mold"' <(grep -vE '^[[:space:]]*#' "$ROOT/packaging/steps.sh"); then
    pass "and packaging/steps.sh appends the same flag"
else
    bad "packaging/steps.sh's MOLD_FLAG is not the flag rust/.cargo/config.toml gives"
fi

# ── 9. the hosts' units: the sandboxing each host bears ─────────────────────
#
# Each unit runs its host under four of the six directives PipeWire's own
# filter-chain.service runs `pipewire -c` under, and under none the host is
# known not to bear or has not run under: RestrictRealtime refuses the real
# time a host is for, MemoryDenyWriteExecute and SystemCallFilter would end a
# host whose code they refused as the filter starts, ProtectHome would stop
# the channel host's watcher recording its device, and the namespaced ones a
# user unit is given only in a user namespace of its own. Each unit's comment
# gives the reasons. Where systemd-analyze is installed it reads each unit as
# systemd would, so that a directive misspelt, which systemd passes over with
# a warning and runs the host unsandboxed, fails here.
echo
echo "the hosts' units: the sandboxing each host bears"
SANDBOX=(NoNewPrivileges=yes LockPersonality=yes RestrictNamespaces=yes SystemCallArchitectures=native)
UNITS=("$ROOT/systemd/jayos-audio-denoise.service" "$ROOT/systemd/jayos-audio-channels.service")
for unit in "${UNITS[@]}"; do
    name=${unit##*/}
    if [[ ! -f "$unit" ]]; then
        bad "$name is gone"
        continue
    fi
    service=$(sed -n '/^\[Service\]$/,/^\[/p' "$unit" | grep -vE '^[[:space:]]*(#|$)')
    found "$name" "$service" '^ExecStart=/usr/lib/jayos-audio/jayos-audio ' "its [Service] section" || continue
    for d in "${SANDBOX[@]}"; do
        if [[ $(grep -cxF "$d" <<<"$service") == 1 ]]; then
            pass "$name: $d, once, in [Service]"
        else
            bad "$name: $d is not in [Service], once"
        fi
    done
    lacks "$name" "$service" '^(RestrictRealtime|MemoryDenyWriteExecute|SystemCallFilter|ProtectHome|ProtectSystem|PrivateUsers|PrivateTmp)=' \
        "it sets nothing the host is not known to bear"
done
if ! command -v systemd-analyze >/dev/null 2>&1; then
    echo "  skip the units as systemd reads them not exercised: no systemd-analyze"
else
    XDG_SCRATCH=$(mktemp -d "${TMPDIR:-/tmp}/jayos-audio-guards.XXXXXX") || XDG_SCRATCH=""
    for unit in "${UNITS[@]}"; do
        name=${unit##*/}
        [[ -f "$unit" && -n "$XDG_SCRATCH" ]] || continue
        read_as=$(XDG_RUNTIME_DIR="$XDG_SCRATCH" systemd-analyze security --offline=true --user "$unit" 2>&1)
        if ! grep -q 'Overall exposure level' <<<"$read_as"; then
            echo "  skip $name as systemd reads it not exercised: systemd-analyze security --offline did not run here"
            continue
        fi
        warned=$(grep -iE 'unknown (key|section)|ignoring' <<<"$read_as")
        untaken=""
        for d in 'NoNewPrivileges=' 'LockPersonality=' 'SystemCallArchitectures=' 'RestrictNamespaces=~user'; do
            grep -qF "✓ $d" <<<"$read_as" || untaken+=" $d"
        done
        if [[ -z "$warned" && -z "$untaken" ]]; then
            pass "$name: systemd reads every line, and takes the four"
        else
            bad "$name: systemd does not take it as written:${untaken:+ not set:$untaken}"
            show "$warned"
        fi
    done
    [[ -n "$XDG_SCRATCH" ]] && rm -rf "${XDG_SCRATCH:?}"
fi

echo
printf '%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
