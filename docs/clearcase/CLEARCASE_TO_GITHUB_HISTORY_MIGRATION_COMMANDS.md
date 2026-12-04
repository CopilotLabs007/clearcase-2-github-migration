# ClearCase to GitHub history migration commands

This guide is the history-preserving companion to [ClearCase to GitHub migration strategy](CLEARCASE_TO_GITHUB_MIGRATION_STRATEGY_AND_STEPS.md). It covers inventory and importing a converter-generated Git fast-import stream. ClearCase commands alone do not convert VOB history into Git commits; a ClearCase-aware extractor and converter are required.

## 1. Inventory the VOB

Run these commands from a ClearCase view. Replace `MyVob` and the example release label with your VOB and label names:

```powershell
$Vob = '\vobs\MyVob'
New-Item -ItemType Directory -Force migration-inventory | Out-Null

cleartool pwv -short
cleartool catcs

cleartool lstype -kind brtype -invob $Vob -short |
  Set-Content -Encoding utf8 migration-inventory\branches.txt

cleartool lstype -kind lbtype -invob $Vob -short |
  Set-Content -Encoding utf8 migration-inventory\labels.txt

cleartool lscheckout -all -cview -long |
  Set-Content -Encoding utf8 migration-inventory\checkouts.txt
```

List the versions selected by an important release label and inspect history for representative elements:

```powershell
cleartool find $Vob -version 'lbtype(RELEASE_1)' -print |
  Set-Content -Encoding utf8 migration-inventory\RELEASE_1-versions.txt

cleartool lshistory -all -long "$Vob\path\to\file.cpp"
```

These commands inventory and sample ClearCase data; they do not perform conversion. Review the output and decide which ClearCase branches map to Git branches. Map only labels that identify a consistent repository-wide state to Git tags; a label applied to only some elements may not represent a complete snapshot.

## 2. Convert ClearCase history

Use a ClearCase-aware extractor and converter to enumerate element versions and collect their contents and metadata. The converter must group related changes into Git commits, map ClearCase branches to Git refs, and emit the selected release labels or UCM baselines as tags. Agree on author identities and how to represent merges, renames, and deleted files before converting the full VOB.

The commands below assume the converter has produced a valid fast-import stream at `C:\migration\export.fi`. They do not generate that stream.

## 3. Import into a new local repository

Run from PowerShell. Use a fresh, empty destination repository and update the paths for your environment:

```powershell
git init --bare C:\migration\repo.git
Set-Location C:\migration\repo.git
cmd.exe /d /c "git fast-import --stats < C:\migration\export.fi"
```

Review the converted refs and history before publishing:

```powershell
git log --all --graph --decorate --oneline
git branch --all
git tag --list
git fsck --full
```

Compare representative Git checkouts and tags against known ClearCase versions and baselines. Confirm branch tips, commit authors, timestamps, messages, and file content before pushing.

## 4. Push branches and tags to GitHub

Create an empty GitHub repository, then push all converted branches and tags:

```powershell
git remote add origin https://github.com/ORG/REPO.git
git push --all origin
git push --tags origin
```

Keep the ClearCase VOB read-only until the migrated history has been reviewed and accepted.