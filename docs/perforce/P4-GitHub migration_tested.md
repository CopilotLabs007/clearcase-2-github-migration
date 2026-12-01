# 🔄 Migrating a Perforce Repository to GitHub

> 🟦 **Repository migration runbook**  
> Convert a Perforce depot into a local Git repository and publish it to GitHub.

## 🧭 Overview

GitHub does not provide a direct Perforce-to-GitHub importer.

```text
Perforce depot
      |
      v
git-p4 conversion
      |
      v
Local Git repository
      |
      v
GitHub.com or GitHub Enterprise Cloud
```

> 🟩 **Concept mapping**
>
> - A Perforce **depot** is comparable to a GitHub **repository**.
> - A Perforce **stream** is comparable to a Git **branch**.

## 🗺️ Stream-to-Branch Mapping

| Perforce stream | Git branch | Status |
|---|---|---|
| `//streamsDepot/Main` | `main` | <span style="color:#0969da">**Primary**</span> |
| `//streamsDepot/mainline` | `mainline` | <span style="color:#1a7f37">**Active**</span> |
| `//streamsDepot/Release-1.2` | `release/1.2` | <span style="color:#9a6700">**Release**</span> |
| `//streamsDepot/feature-1.2.3` | `feature/1.2.3` | <span style="color:#8250df">**Feature**</span> |

## 1️⃣ Clone the Depot

Create a migration directory:

```powershell
mkdir C:\Migration
cd C:\Migration
```

Clone the depot root and enable branch and label detection:

```powershell
git p4 clone --detect-branches --import-labels --destination=streamsDepot `
  //streamsDepot/...@all

cd C:\Migration\DepotName
```

> 🟨 **Tip:** Run the migration in a clean directory so validation results are easy to compare and troubleshoot.

## 2️⃣ Check the Imported Repository

```powershell
cd C:\Perforce\p4-git-migration\streamsDepot

git status
git branch -a
git log --all --oneline -n 10
git remote -v
git config --get core.bare
```

Confirm that:

- [ ] The repository is not bare.
- [ ] The expected stream refs are present.
- [ ] The recent changelist history is visible.
- [ ] No remote is configured unless it is intended for the migration.

## 3️⃣ Create Local Branches

Create a local branch for each imported `git-p4` stream ref:

```powershell
git branch Main p4/streamsDepot/Main/fmt-12.2.1
git branch Release-1.2 p4/streamsDepot/Release-1.2/fmt-12.2.1
git branch feature_1.2.3 p4/streamsDepot/feature_1.2.3/fmt-12.2.1
git branch mainline p4/streamsDepot/mainline/fmt-12.2.1
```

Verify the branch set:

```powershell
git branch -a
```

## 4️⃣ Connect GitHub

Check out the primary branch:

```powershell
git checkout Main
```

### Option A: Add an existing GitHub repository

```powershell
git remote add origin https://github.com/InterstellarLabs/p4-test-fmt.git
git remote -v
git branch
```

### Option B: Create a GitHub repository with GitHub CLI

```powershell
gh repo create InterstellarLabs/p4-test-fmt-011 `
  --source=. `
  --public `
  --remote=github
```

> 🟧 **Before pushing:** Confirm the repository visibility and destination organization or owner.

## 5️⃣ Push the Branches

Push all local branches to the `origin` remote:

```powershell
git push -u origin Main Release-1.2 feature_1.2.3 mainline
```

Or, when using the GitHub CLI remote named `github`:

```powershell
git push -u github --all
```

## 6️⃣ Push the Tags (Labels in Perforce)

Push all imported tags to the `origin` remote:

```powershell
git push origin --tags
```

## ✅ Post-Migration Validation

```powershell
git remote -v
git branch -r
git log --oneline --decorate --graph --all -n 20
```

Verify in GitHub:

- [ ] Every intended branch is visible.
- [ ] Commit history matches the migration scope.
- [ ] The repository does not contain unintended Perforce-only content.
- [ ] The default branch is set to the intended primary branch.
- [ ] Repository permissions, branch protection, and actions are configured.

---

<sub>🟦 Perforce migration · Git conversion · GitHub delivery</sub>
