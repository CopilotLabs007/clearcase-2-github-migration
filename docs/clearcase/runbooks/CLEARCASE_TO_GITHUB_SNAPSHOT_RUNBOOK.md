# ClearCase to GitHub snapshot migration runbook

This runbook migrates the source selected by an IBM ClearCase view into a new Git repository. It is designed for snapshot migration, where the approved baseline or config-spec result becomes Git `main`. It does not convert ClearCase version history into Git commits.

Use the history migration runbook with a ClearCase-aware converter when branches, labels, activities, baselines, or merge history must be retained.

## ClearCase structures used in the migration

The screens below show the source structures that should be inventoried before export:

![ClearTeam Explorer](../images/clear_team_explorer.png)

*ClearTeam Explorer shows VOBs, view/config-spec state, checkouts, activities, and change sets. Inventory the view and its checkout state before freezing the migration source.*

![ClearCase Project Explorer](../images/clearcase_project_explorer.png)

*Project Explorer shows components inside a UCM project. Components, not the entire ClearCase hierarchy, are the main unit to define repository boundaries and ownership.*

![UCM objects](../images/ucm_objects.gif)

*UCM objects include a project VOB, projects, components, streams, baselines, and activities. These objects require explicit mapping if history or release state must be preserved.*

## Decide the migration mode

| ClearCase object | Snapshot migration | History migration |
|---|---|---|
| Dynamic or snapshot view | Copy the view-selected source | Supply the view, config spec, and selected versions to a converter |
| Component | Include its view-visible source in the repository mapping | Import component versions and planned Git repository boundaries |
| UCM stream | Freeze one stream/baseline and copy its result | Map the stream to a Git branch |
| UCM baseline | Copy the baseline-selected source | Map the baseline to a Git tag |
| Activity/change set | Record its metadata for audit | Group included versions into a Git commit if the converter can establish a meaningful mapping |
| ClearCase branch | Record the branch inventory | Map approved branches to Git branches |
| ClearCase label | Record the label and selected versions | Map repository-wide labels to Git tags |

Do not use a UCM label or baseline as a tag until the selected versions represent the complete repository at that point.

## Prerequisites

Run the migration from a Windows workstation that has:

- ClearCase client and access to the source VOB
- A valid, populated dynamic or snapshot view
- `cleartool` in `PATH`
- `git` in `PATH`
- `robocopy`
- GitHub CLI or an authenticated Git credential, if pushing from the script
- A selected UCM baseline or view config spec
- An empty destination directory outside the ClearCase view

Before the final run, freeze check-ins or obtain approval for a final-content cutoff.

## Script

The automation script is:

[scripts/powershell/Migrate-ClearCaseSnapshot.ps1](../../../scripts/powershell/Migrate-ClearCaseSnapshot.ps1)

It creates a manifest, inventories the view/config spec, optionally inventories VOB branches, labels, projects, streams, activities, and baselines, mirrors the view-selected source, initializes Git `main`, adds `.gitignore` exclusions, and optionally commits and pushes.

## 1. Inventory and prove the selected source

Open a PowerShell terminal inside or associated with the approved ClearCase view.

```powershell
$viewPath = "C:\views\release_1.0"
$vob = "\vobs\MyVob"
$destination = "C:\migration\MyVob-github"

cleartool pwv -short
cleartool catcs
cleartool lscheckout -all -cview -long
```

Save the exact baseline or config spec. For UCM, identify the project, stream, and baseline in the migration manifest and obtain signoff that they form a complete source state.

## 2. Dry run

Run the script without copying or creating Git data:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\powershell\Migrate-ClearCaseSnapshot.ps1 `
  -SourceViewPath $viewPath `
  -DestinationRepository $destination `
  -Vob $vob `
  -DryRun
```

Review `manifest.json`, `config-spec.txt`, `checkouts.txt`, `projects.txt`, `streams.txt`, `activities.txt`, and `baselines.txt`. Resolve any active checkout or missing baseline before cutover.

## 3. Export and create the Git repository

For an initial import without pushing:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\powershell\Migrate-ClearCaseSnapshot.ps1 `
  -SourceViewPath $viewPath `
  -DestinationRepository $destination `
  -Vob $vob `
  -CommitAuthorName "Migration Bot" `
  -CommitAuthorEmail "migration@example.com"
```

The script uses `robocopy` to copy view-visible files outside ClearCase metadata. It does not copy the VOB database or `.vobs` storage.

Review the repository before commit:

```powershell
Set-Location $destination
git status --short
git diff --cached --stat
```

Check for:

- Secrets and private keys
- Build output and generated directories
- Large binaries
- Vendor or third-party source that has separate licensing
- ClearCase administrative files
- Machine-specific absolute paths
- Files changed or missing because of the config spec

Add project-specific exclusions to `.gitignore` before approval.

## 4. Push to GitHub

Create an empty private repository, then rerun or push after reviewing the local repository:

```powershell
$githubUrl = "https://github.com/ORG/REPO.git"

Set-Location $destination
git remote add origin $githubUrl
git push -u origin main
```

Or pass `-Push -GitHubUrl` to the script:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\powershell\Migrate-ClearCaseSnapshot.ps1 `
  -SourceViewPath $viewPath `
  -DestinationRepository $destination `
  -Vob $vob `
  -GitHubUrl $githubUrl `
  -Push
```

Configure branch protection, required status checks, code owners, secret scanning, and access before developer cutover.

## 5. Validate

Validate from a fresh clone rather than the migration working directory:

```powershell
$clone = "C:\migration\validation"
git clone $githubUrl $clone
Set-Location $clone
git status --short
git branch --show-current
```

At minimum, verify:

- Source file count and size against the migration manifest
- Key source files and dependencies against the ClearCase view
- Build and test commands
- Third-party and license metadata
- No credentials or private build assets were published
- CI/CD, branches, permissions, and required secrets are available
- Release tags or baseline records are stored externally if this is a snapshot migration

## 6. Cut over

1. Freeze ClearCase check-ins for the final export.
2. Repeat the snapshot export and update `main` only after comparing inventory records.
3. Obtain the migration acceptance record and freeze the source VOB.
4. Direct developers to GitHub for new work.
5. Keep ClearCase read-only for the retention and audit period.
6. Archive the config spec, baseline, inventory, validation report, and GitHub commit SHA.

## Large files and history

If Git warns about large files or binary assets, add them to Git LFS before the first commit and push. Do not enable LFS after the files have already been committed when the repository can be rebuilt cleanly.

This snapshot method creates one migration commit. A later history-preserving migration should use a separate, reviewed repository and the [history migration commands](CLEARCASE_TO_GITHUB_HISTORY_MIGRATION_COMMANDS.md).
