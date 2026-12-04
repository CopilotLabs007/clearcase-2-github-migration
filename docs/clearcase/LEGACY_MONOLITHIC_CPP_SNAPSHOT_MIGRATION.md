# Legacy Monolithic C++ Snapshot Migration and Cutover Guide

## Overview

Migrating a monolithic C++ repository from IBM Rational ClearCase to GitHub requires more than copying files and pushing them to Git.

Legacy monolithic C++ applications with many ClearCase versions are strong candidates for snapshot migration because:

- Snapshot migration is typically the safest starting point for legacy monoliths.
- The migration can establish a clean, buildable baseline without replaying all historical file versions.
- Complete history migration can be expensive and may not map cleanly to Git's atomic commit model because ClearCase tracks file versions and branches differently.

## Recommended Approaches

| Approach | What is migrated | When to use it |
|---|---|---|
| Snapshot migration | One selected baseline or config-spec result | Lowest risk; historical retention is not required in Git |
| Curated-history migration | Current baseline, major releases, key branches | Some release and audit history is required |
| Incremental migration | Source migrated in components or modules | The monolith is too large or has complex build dependencies |
| Full-history migration | File versions or reconstructed UCM activities | Regulatory or contractual records require detailed history |

For a large legacy codebase, prefer snapshot or curated-history migration. Replaying every ClearCase file version may create unusable commit history because ClearCase tracks individual file versions, not Git-style atomic changesets.

## Snapshot Migration Process

Export the selected integration baseline or approved config spec.

Identify source, binaries, third-party libraries, test data, and build dependencies.

Move prebuilt binaries and dependencies into an artifact repository or package manager.

Create the Git repository from the exported source.

Tag the ClearCase baseline in Git.

Remove ClearCase paths and build dependencies.

Build and test through CMake, MSBuild, Ninja, or Bazel.

Run ClearCase and GitHub builds in parallel.

Freeze writes, perform the final export, switch CI/CD, and lock ClearCase read-only.

Keep ClearCase available as an archive. Git does not need to reproduce every historical file version.

## Curated-History Alternative

Instead of migrating every version:

- Migrate the current integration baseline.
- Add tags for major releases.
- Reconstruct one Git commit for each major baseline or UCM activity.
- Preserve mappings between Git tags and ClearCase baselines.
- Leave detailed ClearCase history in the read-only archive.

This provides useful release history without converting years of file-level changes.

## Estimated Cutover Duration

The following are planning ranges, not commitments:

| Phase | Typical duration |
|---|---|
| Inventory and dependency analysis | 2–6 weeks |
| Pilot migration | 1–3 weeks |
| Build and CI decoupling | 4–12 weeks |
| Binary and dependency cleanup | 2–8 weeks |
| Final snapshot and parallel validation | 1–3 weeks |
| Production cutover and stabilization | 1–2 days, plus 2–4 weeks support |

Actual duration depends on repository size, build duration, number of platforms, test coverage, binary volume, ClearCase branch complexity, and compliance requirements.

## Cutover Window

A production cutover should usually involve:

- A source freeze of several hours to several days.
- A final baseline export.
- Automated source and binary validation.
- Independent GitHub builds on all required platforms.
- Output comparison and regression tests.
- Brief or no developer downtime if GitHub is prepared first.
- ClearCase rollback capability until stabilization is complete.

For a typical monolithic C++ repository, plan a reduced-activity cutover of 1–3 days. Full freeze, build, validation, and stabilization may require 1–2 weeks.

## Important Cutover Risks

- Large binaries may exceed GitHub's file-size limits.
- Config specs may depend on multiple UCM components or baselines.
- Builds may contain dynamic-view paths or clearmake dependencies.
- Third-party SDKs may not be reproducible without ClearCase.
- GitHub repository size and access model may require component splitting.
- Developer CI and release procedures must be changed together.

The safest recommendation is a pilot snapshot followed by controlled production cutover, with ClearCase retained read-only as the rollback and compliance archive.
