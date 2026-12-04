# ClearCase to GitHub migration strategy

There is no native one-command ClearCase-to-GitHub migration. First decide whether you need **the latest approved source only** or **historical versions, branches, labels, and UCM data**.

## 1. Inventory and choose a migration approach

Run these from a ClearCase view:

```powershell
cleartool pwv
cleartool catcs
cleartool lscheckout -long
cleartool lsbranch -short
```

- **Snapshot migration:** Move the latest approved contents into Git. This is simpler and often best for a first migration.
- **History migration:** Convert ClearCase versions, branches, labels, and—if using UCM—activities and baselines. This needs a ClearCase-aware conversion process and a proof of concept; GitHub does not import ClearCase directly.

For the history-migration inventory, import, and push commands, see [ClearCase to GitHub history migration commands](../runbooks/CLEARCASE_TO_GITHUB_HISTORY_MIGRATION_COMMANDS.md).

For history migration, agree on mappings first: ClearCase branches to Git branches, labels or UCM baselines to Git tags, and authors to Git identities. Keep the original VOB read-only for audit until the migration is verified.

## 2. Prepare and export the source

1. Choose the exact ClearCase view/config spec or UCM baseline to migrate.
2. Freeze check-ins during final export.
3. Export only the source tree—not ClearCase view storage or administrative metadata.
4. Record the selected config spec/baseline and export date.

For a snapshot migration, open a PowerShell terminal at the exported source root and check for generated files, secrets, and large binaries before committing.

## 3. Create and validate the Git repository

Add an appropriate `.gitignore` and configure Git LFS **before** staging if the project contains large files.

```powershell
git init -b main
git status --short
git add -A
git diff --cached --stat
git diff --cached
git commit -m "Initial migration from ClearCase"
```

Review the staged changes carefully. Confirm that required files are present and that ClearCase administrative files, build output, credentials, and machine-specific files are excluded.

## 4. Push to GitHub

Create an empty private repository on GitHub, then push:

```powershell
git remote add origin https://github.com/ORG/REPO.git
git push -u origin main
```

Alternatively, if GitHub CLI is installed and authenticated:

```powershell
gh repo create ORG/REPO --private --source=. --remote=origin --push
```

## 5. Validate and cut over

- Compare file counts and key files against the ClearCase export.
- Build and run tests from a fresh clone.
- Confirm GitHub access, branch protections, CI, and required secrets.
- Tell contributors to use GitHub for new work; retain ClearCase read-only for the agreed audit period.

For a history-preserving migration, test a representative VOB—including a branch, a merge, labels, and deleted/renamed files—before converting everything. Validate commit authorship and history before the final push.