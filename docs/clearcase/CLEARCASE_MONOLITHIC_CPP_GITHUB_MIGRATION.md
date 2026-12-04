# Monolithic C++ Migration from ClearCase to GitHub

## Executive Summary

Migrating a monolithic C++ repository from IBM Rational ClearCase to GitHub requires more than copying files and pushing them to Git. The migration must account for ClearCase VOB structure, UCM or Base ClearCase branching, config specs, binary assets, build dependencies, developer workflows, and GitHub repository constraints.

For large or tightly coupled C++ systems, a phased approach is recommended:

1. Inventory VOBs, components, branches, baselines, labels, and config specs.
2. Decide whether to retain a monorepo or split it into component repositories.
3. Externalize large binaries and third-party dependencies.
4. Export a validated snapshot or selected history from ClearCase.
5. Modernize build and CI dependencies so builds no longer require ClearCase views.
6. Run parallel ClearCase and GitHub builds before cutover.
7. Preserve the ClearCase repositories as read-only archives after migration.

A snapshot migration is often the safest starting point for legacy monoliths. Complete ClearCase history migration can be expensive and may not map cleanly to Git commits because ClearCase tracks file versions and branches differently from Git's atomic commit model.

## Repository Strategy

### Keep One GitHub Monorepo

Keep the system in one repository when components share a common build graph, frequently change together, and are released as a unit.

Typical examples include:

- A C++ application with tightly coupled modules
- Shared internal libraries that do not have independent release cycles
- A unified CMake, MSBuild, or Bazel build
- A product whose source must be built and validated together

GitHub can support this model, but large repositories should use:

- `git clone --filter=blob:none` for partial-clone support
- Git sparse checkout for developers who need only selected directories
- Scalar or similar Git optimization tools where supported
- Path-filtered CI workflows to avoid rebuilding unrelated components
- C/C++ build caches such as `ccache` or `sccache`

### Split the Monolith

Consider multiple GitHub repositories when components have independent ownership, release cycles, security boundaries, or read-access requirements.

A split may use:

- GitHub repositories for independently owned components
- Conan or vcpkg for third-party and internal C++ dependencies
- Git submodules only for components that truly require a tightly coupled source checkout
- GitHub Packages or a separate artifact repository for compiled libraries and binaries

Git submodules add operational complexity and should not be used merely to recreate ClearCase UCM components.

## ClearCase Content Assessment

Before migration, inventory:

- VOB names and mount points
- ClearCase branches and UCM streams
- UCM components and activities
- Baselines and labels
- Config specs
- Large and binary files
- ClearCase-specific path assumptions
- Dynamic-view and snapshot-view dependencies
- `clearmake`, `omake`, wink-ins, and derived objects
- External build tools and environment variables
- Per-component ownership and permissions
- Supported C++ platforms and toolchains

Document how config specs select component versions. Replace that implicit selection with explicit Git branches, tags, package versions, or dependency manifests in the target workflow.

## History Migration

### Recommended Approach: Baseline or Snapshot Migration

For most legacy monoliths, migrate:

- The current integration stream or recommended baseline
- Key release baselines or labels
- Active development and release branches
- Required audit history

Retain ClearCase in read-only mode as the historical archive. This reduces migration risk and avoids converting every file-level change into misleading Git commit history.

### What a Snapshot Migration Means

A snapshot migration exports the repository state at one or more selected ClearCase baselines or labels and imports those files into Git as the starting commit. It does not migrate the complete ClearCase file-version history.

For example:

```text
ClearCase VOB
  ├── Integration stream
  ├── Baseline: REL_2026_10
  └── Baseline: REL_2026_12
        |
        v
Export the files and directories in REL_2026_12
        |
        v
One or more Git commits
        |
        v
GitHub main branch
```

The initial Git state might contain one import commit and a Git tag corresponding to the ClearCase baseline:

```text
Git commit 1: Import ClearCase baseline REL_2026_12
Git tag: REL_2026_12
```

Future changes use normal Git commits, pull requests, and Git release tags. ClearCase remains read-only as the historical archive unless the organization requires a selected history to be reconstructed in Git.

A snapshot migration usually includes:

- Source code selected by the chosen baseline or config spec
- Directory structure and permissions that can be represented in Git
- Development and release files from the selected state
- Text and binary assets belonging to that baseline
- Git tags for key ClearCase baselines or labels

A snapshot migration usually excludes:

- Individual ClearCase file versions
- Historical branch changes and intermediate states
- ClearCase UCM activities
- ClearCase metadata and derived objects
- Build changes that exist only because of the old ClearCase environment

Snapshot migration is useful when ClearCase history is primarily needed for archival or compliance, the repository has complex historical branches or merges, or complete history conversion is too expensive or difficult to validate.

| Approach | ClearCase history migrated | Migration complexity | Risk | Git result |
|---|---|---|---|---|
| Snapshot | Little or none | Low to medium | Lower | Clean baseline followed by normal Git history |
| Selected history | Key baselines and branches | Medium to high | Medium | A smaller, curated Git history |
| Full history | Every file version or activity | High | Highest | Large history that may be difficult to interpret accurately |

ClearCase tracks file versions and branches differently from Git's atomic commit model. Replaying every file version independently can create artificial commits or lose the meaning of UCM activities and source-change units.

### Selected History Migration

Where audit history is required, use ClearCase history tools to extract meaningful change sets from activities or file histories. Group related file versions into Git commits using author, timestamp, comment, baseline, and branch information.

Validate the conversion on a pilot before importing production systems. A Git commit should represent a reviewable source change, not a mechanical replay of one file version at a time.

## C++ Build and Dependency Changes

The target repository must build independently of ClearCase.

Recommended changes include:

- Replace `clearmake` or `omake` dependencies with CMake, MSBuild, Ninja, or Bazel
- Replace dynamic-view paths with repository-relative paths
- Convert build configuration selected by config specs into CMake presets, Conan profiles, vcpkg manifests, or environment-specific CI settings
- Move third-party packages to Conan, vcpkg, or an approved package repository
- Externalize SDKs and prebuilt binaries
- Add `.gitattributes` for consistent line endings and platform-specific source formats
- Add clear build documentation and repeatable bootstrap scripts

## GitHub Repository Size and File Constraints

GitHub repository size and file limits affect migration planning.

- Avoid pushing files larger than GitHub's supported thresholds. GitHub warns at 50 MB and rejects files larger than 100 MB.
- GitHub enforces repository and push limits that make a very large initial push unsafe. Push history in manageable batches when required.
- GitHub recommends keeping repository size reasonable for reliable clones and pulls.
- Git LFS can store large assets, but it introduces storage, bandwidth, and recurring cost considerations.
- For C++ libraries and SDK artifacts, an artifact repository or package manager is usually preferable to Git LFS.

Measure the Git repository before publishing it:

```powershell
git count-objects -vH
git rev-list --objects --all
```

GitHub repository access is repository-level. If different teams require source isolation between components, split the monolith into repositories with separate permissions. Branch Rulesets and `CODEOWNERS` can control changes within a repository but cannot prevent a repository collaborator from reading files in the same repository.

## CI/CD and Build Infrastructure

A monolithic C++ repository can overwhelm standard CI runners and unfiltered workflows.

Recommended controls:

- Use GitHub Larger Runners or self-hosted Windows and Linux runners for full builds
- Provide sufficient disk, memory, CPU, and local cache storage
- Use path-filtered workflows for component-level validation
- Cache package downloads and compiler output
- Use separate build jobs for platform, configuration, and test suites
- Publish artifacts to an artifact repository rather than committing binaries
- Preserve build reproducibility with pinned toolchains and dependency versions

GitHub Actions is a downstream replacement for ClearCase-integrated automation, but build scripts must first be made independent of ClearCase.

## Access Control and Governance

ClearCase permissions and config specs do not map directly to GitHub controls.

Translate ClearCase governance into:

- GitHub teams and repository roles
- Protected branches and Branch Rulesets
- `CODEOWNERS` for component review
- Required CI checks and pull-request approvals
- Signed or verified commits where policy requires them
- Repository-level secret and environment protection
- Separate repositories for components that require confidentiality or strict read isolation

GitHub records pull-request and review decisions in GitHub, so ClearCase review or approval activity may require separate migration if it is a compliance requirement.

## Validation and Cutover

### Pilot Migration

First migrate a representative C++ component or VOB. Validate:

- Source integrity
- Branch and tag mapping
- Binary handling
- C++ build reproducibility
- Test results
- CI runtime and caching
- Developer clone and checkout experience
- Permission mapping
- Release and packaging workflows

### Production Cutover

1. Freeze or reduce ClearCase writes for the migration window.
2. Complete a final snapshot or selected-history export.
3. Analyze binary and large-file content.
4. Push branches and tags to GitHub.
5. Run independent GitHub CI builds.
6. Compare GitHub build outputs and test results against ClearCase builds.
7. Update developer documentation and build scripts.
8. Switch CI/CD and release automation to GitHub.
9. Lock ClearCase VOBs to read-only archive mode.
10. Retain rollback and rollback-validation procedures until production stabilization is complete.

## Recommended Decision

Use a **GitHub monorepo** only when the C++ system is genuinely unified and GitHub repository size, source isolation, and CI performance remain acceptable.

Use **multiple GitHub repositories** when component boundaries support independent build, ownership, release, or access-control needs.

In both cases, migrate a tested baseline or snapshot first, keep ClearCase history as an archive, and decouple the C++ build from ClearCase before production cutover.
