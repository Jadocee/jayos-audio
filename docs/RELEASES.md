# Releases

A jayos-audio release is a signed tag, `vMAJOR.MINOR.PATCH`, on `main`, whose
`VERSION` file says `MAJOR.MINOR.PATCH`. JayOS builds a release and nothing
else: its recipe, `pkgbuilds/jayos-audio/PKGBUILD` there, pins one by tag and
by commit, and its suites hold its wrappers, its popup and its doctor to the
same release's `contract/`, which it vendors. Until 2026-11-12 the recipe
built whatever `main` held at the moment of the build, so two machines that
built a day apart could hold two packages under one version, and JayOS's copy
of the contract could name a commit `main` had moved past.

## Making one

On `main`, up to date with origin, with `VERSION` raised to the version to
release and that commit pushed:

    tools/release.sh            # a dry run: the version, and every refusal
    tools/release.sh --apply    # the signed tag, checked and pushed

It refuses a branch other than `main`, a `main` that is not `origin/main`,
changes to tracked files, a `VERSION` that is not `MAJOR.MINOR.PATCH` or not
newer than the newest release, a commit already released, a commit whose
`tools/check.sh` does not pass -- run in a worktree of the commit itself,
since this repository has no CI and that check is the gate a release stands
on -- signing that is not SSH, no signing key, and a
`.github/allowed_signers` on `origin/main` with no key in it. The releases
it counts are origin's tags, not the clone's: a tag made in a clone and never
pushed is no release. After the tag is made it is verified against
`origin/main`'s `.github/allowed_signers`, as the workflow will verify it,
and a tag that fails is deleted before anything is pushed.

`.github/workflows/release.yml` runs on the pushed tag. It holds no key and
makes no tag: `tools/publish-release.sh verify` asks again that the tag is
annotated, signed by a key `origin/main`'s `.github/allowed_signers` lists --
`main`'s, never the tag's own tree's, so a tag cannot bring the key that signs
it -- on `main`, and that `VERSION` at the tag is its version; `tools/check.sh`
runs at the tag; `notes` writes the release's notes, the commits since the
release before it, counting only tags that verify as releases; and `publish`
makes the GitHub release with them.

The check and the publishing are two jobs. The check builds and runs code
from crates.io, build scripts and all, so its job's token may read the
repository and nothing more; only the job after it, which verifies the tag
again and runs nothing but `tools/publish-release.sh`, holds a token that
writes. In one job, the token that makes the release was in the runner's
memory for every build script to read. `tests/shell/test-release.sh` holds
each job's permissions, the order of the steps and what the publishing job
runs.

Ubuntu's runner has no mold, the linker the recipe builds with, so the
workflow installs it from Ubuntu's archive before the check. Without it the
check links with Rust's own linker and lists that link as not exercised.
Nor has it numpy, which `tests/shell/test-measure.sh` measures with, so the
same step installs `python3-numpy`: without it that suite examines nothing
and exits 2, and the check with it.

The check holds every shell script to ShellCheck with
`--extended-analysis=false`, an option ShellCheck took from 0.10.0, since
2027-01-01. Ubuntu 24.04's archive carries 0.9.0, which refuses it, so the
workflow installs 0.12.0 from the project's own release before the check,
refused unless its tarball has the sha256 pinned beside the step. The machine
a release is made on needs ShellCheck 0.10 or later as well: without it the
check ends with that step not exercised, exit 2, and `tools/release.sh`
refuses the release.

Then, in JayOS, `tools/jayos-audio-release.sh <version> --apply` pins the
release: it fetches the tag, verifies it against JayOS's own
`.github/allowed_signers`, writes its version and commit into the recipe, and
vendors its `contract/` and scripts into `tools/fixtures/jayos-audio-contract/`
there, with their sums. That is a change to JayOS, made and committed there,
and its suites say whether the release still fits.

## The steps taken by hand

Once, before the first release:

1. An SSH key that signs, the same one that signs JayOS's releases if it has
   one: `git config gpg.format ssh` and `git config user.signingkey
   <the public key's file>`.
2. Its public half in `.github/allowed_signers`, one line in ssh-keygen's
   ALLOWED SIGNERS format with `namespaces="git"`, committed and merged to
   `main`. The file is empty until then, and every release is refused.
3. The same line in JayOS's `.github/allowed_signers`, which its
   `tools/jayos-audio-release.sh` verifies a release against.

For each release: raise `VERSION`, merge to `main`, then `tools/release.sh`,
then `tools/release.sh --apply`, then JayOS's `tools/jayos-audio-release.sh`.

## What has run, and what has only been read

RUN, by `tests/shell/test-release.sh` on 2026-11-12, against scratch
repositories, a bare origin, and two keys `ssh-keygen` made for the run:
every refusal above, a release made, signed, verified and pushed, two more
after it, a stranger's key refused with the tag deleted unpushed, a local
tag that is no release not counted, `verify` over a lightweight tag, an
unsigned one, a stranger's, one off `main` and one whose `VERSION` says
otherwise, the notes counted from the release before, and `publish`'s call of
`gh release create` against a stand-in. Ten mutations of the three scripts
were made; nine failed the suite, and the tenth -- a lightweight tag let
through the library's own check -- changes nothing, since `git verify-tag`
refuses one itself.

RUN, on GitHub's runners, the workflow for `v2.0.0` and `v2.0.1` on
2026-11-16. `v2.0.0`'s check failed on one case of
`tests/shell/test-contract.sh`, and nothing was published. `v2.0.1`'s passed,
with five cases listed as not exercised, the link through mold among them,
and `gh release create` published the release.

RUN, on GitHub's runners, the workflow for `v2.1.0` on 2026-12-04: its
check exited 2, since `tests/shell/test-measure.sh` found no numpy and
examined nothing, so no release was published. RUN here: that suite
passes under numpy 1.26.4, the version Ubuntu 24.04 carries. A workflow
runs from the file at its tag, and `v2.1.0`'s is not run again: `2.2.0`
follows it, with numpy in the check, the hosts' sandboxing and the fixes
made since. `2.2.1` reads what `pw-dump` adds as the graph changes
while it prints, which could restart a host in the middle of a sound.

Read, not run: the step that installs mold before the check, added on
2026-12-03; `python3-numpy` in it, and the two jobs the workflow has been
split into, since 2026-12-06.
