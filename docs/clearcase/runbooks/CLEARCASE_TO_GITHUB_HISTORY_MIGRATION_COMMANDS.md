# Detailed ClearCase history migration runbook

This runbook preserves ClearCase branches, labels, baselines, activities, and file versions in Git. ClearCase has no native Git history exporter, so it requires a ClearCase-aware extractor/converter that produces a valid Git fast-import stream.

It is the history-preserving companion to [the migration strategy](../planning/CLEARCASE_TO_GITHUB_MIGRATION_STRATEGY_AND_STEPS.md). Use the [snapshot runbook](CLEARCASE_TO_GITHUB_SNAPSHOT_RUNBOOK.md) when only current source is required.

## Scope and migration decisions

Before conversion, approve:

- VOB and component boundaries
- Base branch and branch naming
- Branches that map to Git branches
- Repository-wide labels and baselines that map to Git tags
- UCM project, stream, activity, and baseline mapping
- Commit grouping and activity attribution
- Author identity mapping
- Rename, delete, merge, symlink, and executable metadata handling
- Git LFS policy
- Migration cutoff and read-only period

Do not publish temporary branches or labels that do not represent a complete repository state.

![ClearTeam Explorer](../images/clear_team_explorer.png)

Use ClearTeam Explorer to identify active checkouts, branches, views, activities, and change sets.

![ClearCase Project Explorer](../images/clearcase_project_explorer.png)

Use Project Explorer to define UCM component boundaries.

![UCM objects](../images/ucm_objects.gif)

Use UCM project, stream, component, baseline, and activity objects to define the source and target model.

## 1. Prepare the migration workstation

Install and configure:

- IBM ClearCase client and access to source VOBs
- A valid dynamic or snapshot view
- `cleartool`, `git`, and PowerShell 5.1 or later
- An approved ClearCase-aware extractor/converter
- GitHub network and credential access
- Enough disk space for inventory, extraction, fast-import, and validation repositories

The converter must produce Git commit objects, refs, tags, authors, timestamps, file changes, merges, deletions, and executable metadata. GitHub cannot infer these objects from a normal snapshot.

## 2. Create the migration workspace

```powershell
$MigrationRoot = 'C:\migration\clearcase-history'
New-Item -ItemType Directory -Force -Path `
  "$MigrationRoot\inventory", `
  "$MigrationRoot\mapping", `
  "$MigrationRoot\export", `
  "$MigrationRoot\validation", `
  "$MigrationRoot\repo.git" | Out-Null
```

Keep one complete set of inventory and mapping artifacts for each migration run.

## 3. Inventory VOB and UCM objects

Set the VOB and approved view:

```powershell
$Vob = '\vobs\MyVob'
$View = 'C:\views\release_history'
Set-Location $View

cleartool pwv -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\pwv.txt"
cleartool catcs |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\config-spec.txt"
cleartool lscheckout -all -cview -long |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\checkouts.txt"

cleartool lstype -kind brtype -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\branches.txt"
cleartool lstype -kind lbtype -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\labels.txt"
cleartool lsproject -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\projects.txt"
cleartool lsstream -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\streams.txt"
cleartool lsactivity -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\activities.txt"
cleartool lsbl -invob $Vob -short |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\baselines.txt"
```

Inventory representative file history:

```powershell
cleartool find $Vob -all -print |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\all-elements.txt"
cleartool find $Vob -all -version 'lbtype(RELEASE_1)' -print |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\release-1-versions.txt"
cleartool lshistory -all -long "$Vob\path\to\file.cpp" |
  Set-Content -Encoding utf8 "$MigrationRoot\inventory\file-history.txt"
```

Resolve active checkouts before cutoff. A checked-out file is not committed source and must not be treated as a baseline version.

## 4. Define mapping files

Create the branch mapping:

```csv
ClearCaseRef,GitRef,Include
main,refs/heads/main,true
int,refs/heads/develop,true
release_1,refs/heads/release/1.0,true
temporary_old,refs/heads/archive/temporary_old,false
```

Create the tag mapping:

```csv
ClearCaseRef,GitTag,Include
RELEASE_1,release/1.0,true
RELEASE_2,release/2.0,true
DAILY_BUILD_20260101,archive/daily_build_20260101,false
```

Create the author mapping:

```csv
ClearCaseUser,GitName,GitEmail
jsmith,Jane Smith,jane.smith@example.com
bbrown,Bob Brown,bob.brown@example.com
```

For UCM, also create a component, stream, baseline, and activity mapping:

```csv
UcmType,ClearCaseName,GitTarget,Include
component,gizmo_01_integration,repo:gizmo,true
stream,gizmo_01_integration,refs/heads/main,true
baseline,BASELINE_1.0,tags/baseline/1.0,true
activity,activity_1234,commit:preserve-message,true
```

Multiple UCM components belong in one Git repository only after a monorepo design and shared ownership are approved.

## 5. Run a pilot conversion

The pilot must include:

- A main branch and one child branch
- A merge or rebase event
- A label or baseline
- Added, modified, renamed, and deleted files
- Binary and executable files
- UCM activities and one deliver or rebase operation

Do not approve the conversion solely because it completed. It must match known ClearCase versions.

## 6. Run the converter

The converter command, tool version, mapping files, VOB, view, and cutoff must be recorded in an export manifest. Capture its output:

```powershell
& $ConverterExe @ConverterArguments 2>&1 |
  Tee-Object -FilePath "$MigrationRoot\export\converter.log"
if ($LASTEXITCODE -ne 0) {
  throw 'ClearCase history converter failed.'
}

if (-not (Test-Path "$MigrationRoot\export\export.fi")) {
  throw 'Converter did not produce export.fi.'
}
```

The converter output should include:

- The Git fast-import stream
- Source-to-ref mapping report
- Commit mapping report
- Ambiguous or omitted history warnings
- Author mapping exceptions
- Export manifest

## 7. Import with fast-import

Create a fresh bare repository:

```powershell
$BareRepo = "$MigrationRoot\repo.git"
Remove-Item -Recurse -Force $BareRepo -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force -Path $BareRepo | Out-Null

git init --bare --initial-branch=main $BareRepo
if ($LASTEXITCODE -ne 0) { throw 'git init --bare failed.' }

Set-Location $BareRepo
cmd.exe /d /c "git fast-import --stats --done < C:\migration\clearcase-history\export\export.fi"
if ($LASTEXITCODE -ne 0) { throw 'git fast-import failed.' }

git fsck --full --strict
if ($LASTEXITCODE -ne 0) { throw 'git fsck found repository corruption.' }
```

A fast-import stream must contain a valid `done` command. Never import into a repository that will later be mistaken for the production repository.

## 8. Review refs and history

```powershell
Set-Location $BareRepo
git show-ref
git branch --all
git tag --list
git log --all --graph --decorate --date=iso --pretty=fuller
git count-objects -v
git fsck --full --strict
```

Verify:

- No unwanted temporary branches or private labels are public refs
- Branch tips match expected ClearCase versions
- Baseline tags point to complete repository states
- Commit counts match the converter report
- Authors and timestamps are mapped correctly
- Deleted and renamed files have expected paths
- Binary, executable, and symlink metadata is retained
- Merge structure is retained or documented as intentionally flattened

## 9. Validate content

Clone the bare repository into a normal validation repository:

```powershell
$ValidationRepo = "$MigrationRoot\validation\repo"
git clone $BareRepo $ValidationRepo
Set-Location $ValidationRepo

foreach ($branch in (git for-each-ref --format='%(refname:short)' refs/heads)) {
  git switch $branch
  git status --porcelain
}

foreach ($tag in (git tag --list)) {
  git switch --detach $tag
  git status --porcelain
}
```

Compare representative file hashes against a controlled ClearCase export or baseline manifest. Record source counts, byte totals, commit-to-version mappings, build results, converter warnings, author exceptions, and GitHub validation evidence.

## 10. Perform final cutoff

1. Stop or approve every in-flight check-in.
2. Confirm no active checkout remains or document the approved exception.
3. Freeze the VOB or stream and record the cutoff timestamp.
4. Rerun inventory and conversion with the approved mapping files.
5. Create a fresh bare repository for final import.
6. Compare final refs and commit count with the accepted pilot.
7. Run build and tests from a fresh clone.
8. Obtain migration acceptance.

## 11. Push to GitHub

Create an empty private repository, then use one of these approaches:

```powershell
git remote add origin https://github.com/ORG/REPO.git
git push --all origin
git push --tags origin
```

Use `--mirror` only after every ref in the bare repository has been reviewed:

```powershell
git push --mirror origin
```

Confirm the remote state:

```powershell
git ls-remote --heads origin
git ls-remote --tags origin
git fsck --full
```

Configure branch protection, required status checks, code owners, secret scanning, and access before announcing cutover.

## 12. Cut over and retain evidence

1. Make the source VOB or stream read-only.
2. Announce GitHub as the authoritative source.
3. Retain export logs, mappings, inventory, build evidence, and the accepted bare repository.
4. Keep ClearCase read-only for the contractual audit period.
5. Archive the config spec, baseline, and converter version.
6. Record the Git commit SHA for every published baseline tag.

## Rollback

Before cutover:

- Keep ClearCase writable or restore its approved writable state.
- Stop the migration candidate from receiving GitHub pushes.
- Quarantine or delete a failed GitHub trial repository.
- Repeat conversion from the same frozen cutoff.

After contributors create work in GitHub, use the organization-approved incident process rather than deleting history casually.