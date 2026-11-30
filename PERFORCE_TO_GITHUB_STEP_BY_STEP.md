# Perforce to GitHub Migration: Step-by-Step Runbook

This runbook describes the supported **source and history** migration path for a Perforce depot:

```text
Perforce depot
    -> git-p4 conversion
    -> local Git repository
    -> GitHub.com or GitHub Enterprise Cloud
```

GitHub's migration overview identifies `git-p4` followed by the Git CLI as the tooling for an [Any Perforce repository to GitHub.com migration](https://docs.github.com/en/enterprise-cloud@latest/migrations/overview/migration-paths-to-github#any-perforce-repository-to-githubcom).

## What this migration includes

The migration preserves the source and Git history that `git-p4` can convert. It does **not** automatically migrate:

- Perforce changelists as GitHub issues or pull requests
- GitHub pull requests, code-review history, or team discussions
- GitHub issues, projects, wikis, or actions
- Perforce users, permissions, groups, protections, and client specs
- Shelves, triggers, workflows, and Stream topology
- Perforce merge/branching metadata beyond what `git-p4` recognizes

Plan separate follow-up work for integrations and permissions.

## 1. Inventory the Perforce depot

Inventory each Git repository you intend to create. Do not send an entire unrelated depot to one Git repository unless it is genuinely one product.

```powershell
set P4PORT=perforce.example.com:1666
set P4USER=<your-user>
p4 login
p4 info

p4 dirs //depot/*
p4 branches
p4 labels
p4 changes -m 20 //depot/*
p4 files //depot/PRODUCT/...@all
p4 sizes -s //depot/PRODUCT/...@all
```

Record:

- Depot and branch paths
- Stream or branch topology
- Changelist range
- Labels and their change revisions
- Repository size and largest files
- Binary files and generated artifacts
- Symlinks, executable modes, and line-ending rules
- Owners and teams
- Build, test, release, and CI dependencies
- Secrets that must be removed before publication

For one Git repository, use a depot path that defines a clean repository boundary, such as `//depot/PRODUCT/...`.

## 2. Prepare the tools

Install Git, Python, the Perforce command-line client, and GitHub CLI. `git-p4` is distributed with Git but may need to be added to `PATH` or installed with Git on Windows.

Verify the tools:

```powershell
git --version
python --version
p4 -V
git p4
gh --version
gh auth login
gh auth status
```

Test Perforce access before starting:

```powershell
p4 where
p4 changes -m 5 //depot/PRODUCT/...@all
```

## 3. Choose the migration scope

### Full history

Use `@all` to import the complete changelist history:

```powershell
git p4 clone --detect-branches --import-labels `
  --destination=PRODUCT //depot/PRODUCT/...@all
```

### Limited test migration

Use a changelist range or a changelist limit for a pilot:

```powershell
git p4 clone --destination=PRODUCT-PILOT `
  //depot/PRODUCT/...@1,1000
```

For a full-range test limited to the latest 1000 changes:

```powershell
git p4 clone --max-changes=1000 --destination=PRODUCT-PILOT `
  //depot/PRODUCT/...@all
```

If no revision range is supplied, `git-p4 clone` imports the head revision as a single commit rather than complete history.

Use the smallest representative pilot, then perform a production migration using the approved scope.

## 4. Map Perforce branches

For classic Perforce branches, `--detect-branches` asks `git-p4` to use its branch-detection rules and create Git branches. Start with:

```powershell
git p4 clone --detect-branches --destination=PRODUCT `
  //depot/PRODUCT/...@all
```

Then inspect:

```powershell
cd C:\Migration\PRODUCT
git branch -a
git log --graph --decorate --oneline --all
git for-each-ref --format="%(refname:short)" refs/remotes/p4 refs/heads
```

The branch detector may not recognize every naming convention or Stream layout. Correct the mapping before pushing:

- Rename a branch with `git branch -m OLD NEW`.
- Choose a clear Git branch for the primary line, usually `main`.
- Decide whether release or support lines should be long-lived Git branches or tags.
- Document branches that cannot be represented unambiguously.
- Do not use `git-p4`'s submit or unshelve features for a one-way cutover.

Classic branch mappings can also be configured with `git-p4.branchList`, when the depot branch names and target Git branch names need explicit mapping. Verify this syntax against the installed Git version before using it:

```powershell
git help git-p4
```

For Helix Streams, consider migrating the workspace root or each Stream view as a separate Git repository. `git-p4` does not recreate Perforce Streams topology or policies.

### Example: migrate the displayed `streamsDepot` structure

The example depot structure is:

```text
//streamsDepot/
├── Main
│   └── Main Stream
├── mainline
│   └── mainline Stream
├── feature-1.2.3
└── Release-1.2
```

Before cloning, confirm the exact Stream names and types:

```powershell
p4 streams //streamsDepot/...
p4 stream -o //streamsDepot/Main
p4 stream -o //streamsDepot/mainline
p4 stream -o //streamsDepot/feature-1.2.3
p4 stream -o //streamsDepot/Release-1.2
```

Choose the Git mapping explicitly:

| Perforce Stream | Git branch |
|---|---|
| `//streamsDepot/Main` | `main` |
| `//streamsDepot/mainline` | `mainline` |
| `//streamsDepot/Release-1.2` | `release/1.2` |
| `//streamsDepot/feature-1.2.3` | `feature/1.2.3` |

Do not use Stream display names such as `Main (Main)` as Git branch names. Use the depot Stream names and create the desired Git branch names afterward.

#### Recommended approach: one Git repository

Clone the depot root and enable branch and label detection:

```powershell
mkdir C:\Migration
cd C:\Migration

git p4 clone --detect-branches --import-labels `
  --destination=streamsDepot //streamsDepot/...@all
```

Then inspect the imported refs:

```powershell
cd C:\Migration\streamsDepot
git branch -a
git tag -n
git log --graph --decorate --oneline --all
```

For a Stream layout, it is safer to run a pilot and verify that `git-p4`
detects the expected refs. `git-p4` is designed for depot paths and
branch paths, not as a converter for Perforce Stream inheritance. If the
root clone produces only `master`, or places each Stream under its own
Perforce remote, continue with explicit Stream clones.

If `git-p4` does not detect the Streams correctly, clone each Stream into a temporary repository and copy the history into one Git repository:

```powershell
mkdir C:\Migration\streams
cd C:\Migration\streams

git p4 clone --import-labels --destination=Main `
  //streamsDepot/Main/...@all

git p4 clone --import-labels --destination=mainline `
  //streamsDepot/mainline/...@all

git p4 clone --import-labels --destination=Release-1.2 `
  //streamsDepot/Release-1.2/...@all

git p4 clone --import-labels --destination=feature-1.2.3 `
  //streamsDepot/feature-1.2.3/...@all
```

This creates four independent Git repositories. It is useful for validating one Stream at a time, but the temporary repositories must be merged or remapped carefully before creating a single final repository.

To combine the validated Stream clones into one Git repository, use
`Main` as the repository base:

```powershell
cd C:\Migration\streams

git clone C:\Migration\streams\Main streamsDepot
cd C:\Migration\streamsDepot
git branch -m master main

git remote add mainline C:\Migration\streams\mainline
git remote add release C:\Migration\streams\Release-1.2
git remote add feature C:\Migration\streams\feature-1.2.3

git fetch mainline master:refs/heads/mainline
git fetch release master:refs/heads/release/1.2
git fetch feature master:refs/heads/feature/1.2.3

git fetch mainline --tags
git fetch release --tags
git fetch feature --tags
git branch -a
git tag -n
git log --graph --decorate --oneline --all
```

The final tag fetch sequence can conflict if several Streams use the
same label name. Before pushing, resolve tag names by comparing
`git tag -n` with `p4 labels`. Prefer unique Git tag names, or prefix a
tag with the Stream name, for example `mainline-<label>` or
`release/1.2-<label>`, when label names collide.

#### Recommended approach: one Git repository per Stream

For an environment where the Streams represent independent release and feature lines, migrate each Stream into its own GitHub repository:

```powershell
mkdir C:\Migration\Main
cd C:\Migration\Main
git p4 clone --import-labels //streamsDepot/Main/...@all

mkdir C:\Migration\mainline
cd C:\Migration\mainline
git p4 clone --import-labels //streamsDepot/mainline/...@all

mkdir C:\Migration\Release-1.2
cd C:\Migration\Release-1.2
git p4 clone --import-labels //streamsDepot/Release-1.2/...@all

mkdir C:\Migration\feature-1.2.3
cd C:\Migration\feature-1.2.3
git p4 clone --import-labels //streamsDepot/feature-1.2.3/...@all
```

Rename each primary branch to `main` as needed:

```powershell
cd C:\Migration\Main
git branch -m master main

cd C:\Migration\mainline
git branch -m master mainline

cd C:\Migration\Release-1.2
git branch -m master release/1.2

cd C:\Migration\feature-1.2.3
git branch -m master feature/1.2.3
```

Create and push each repository:

```powershell
cd C:\Migration\Main
gh repo create <organization>/Main --source=. --private --remote=origin
git push origin --all
git push origin --tags

cd C:\Migration\mainline
gh repo create <organization>/mainline --source=. --private --remote=origin
git push origin --all
git push origin --tags

cd C:\Migration\Release-1.2
gh repo create <organization>/Release-1.2 --source=. --private --remote=origin
git push origin --all
git push origin --tags

cd C:\Migration\feature-1.2.3
gh repo create <organization>/feature-1.2.3 --source=. --private --remote=origin
git push origin --all
git push origin --tags
```

Create only the repositories that match the approved GitHub design. Do not create these as four repositories automatically if they are intended to remain as branches in one repository.

## 5. Import Perforce labels as Git tags

Import labels during the clone:

```powershell
git p4 clone --detect-branches --import-labels `
  --destination=PRODUCT //depot/PRODUCT/...@all
```

List the imported tags:

```powershell
git tag -n
git for-each-ref --sort=refname --format="%(refname:short) %(objectname:short) %(contents:subject)" refs/tags
git ls-files
```

Compare the Git tags with Perforce labels:

```powershell
p4 labels -e "*"
p4 files //depot/PRODUCT/...@LABEL_NAME
```

Review label scope and names. A Perforce label can be fixed or movable, while a Git tag can be lightweight or annotated. `git-p4` may not preserve the original label semantics exactly. Rename or convert tags locally before the final push if required.

`--detect-labels` is deprecated in favor of `--import-labels`.

## 6. Normalize the local Git repository

Run these checks in the converted repository:

```powershell
cd C:\Migration\PRODUCT
git status
git remote -v
git rev-list --all --count
git fsck --full
git branch -a
git tag -n
```

Set the intended default branch:

```powershell
git branch -m master main
```

If the repository already uses `main` or another name, rename it consistently across build scripts and documentation.

Review:

- Binary and text file classification
- Executable modes and symbolic links
- `.gitignore`, `.gitattributes`, and line-ending configuration
- Files larger than 100 MB
- Git LFS candidates
- Nested dependencies or submodules
- Credentials and proprietary information

Configure Git LFS before production push where needed:

```powershell
git lfs install
git lfs track "*.zip"
git lfs track "*.bin"
git lfs track "*.dll"
git add .gitattributes
git commit -m "Configure Git LFS"
```

If sensitive data is found in the imported history, remove or rotate it before making the repository public or broadly available. GitHub's guidance is at [Removing sensitive data from a repository](https://docs.github.com/en/enterprise-cloud@latest/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository).

## 7. Create the destination GitHub repository

Create an empty private or internal repository in the destination organization. Do not initialize it with a README, license, or `.gitignore`.

Using GitHub CLI:

```powershell
cd C:\Migration\PRODUCT
gh repo create <organization>/PRODUCT --source=. --private --remote=origin
```

Or create it in the GitHub web interface and add the remote:

```powershell
git remote add origin https://github.com/<organization>/PRODUCT.git
git remote -v
```

For GitHub Enterprise Cloud with SSO, authorize the organization and authentication method before pushing.

## 8. Push branches and tags

Push the default branch and track it:

```powershell
git push -u origin main
```

Push every converted branch and every tag:

```powershell
git push origin --all
git push origin --tags
```

Do not use `git push --mirror` unless you intentionally want to copy every internal ref. A normal migration should push branch refs and tags, not `refs/remotes/p4/*` or `git-p4` implementation refs.

If some Perforce branches are not exposed as `refs/heads/*`, create or rename the corresponding Git branches locally before pushing.

## 9. Validate source and history

Validate the GitHub destination:

```powershell
git ls-remote --heads origin
git ls-remote --tags origin
git rev-list --all --count
git fsck --full
```

Check:

- Commit count and commit range
- Default branch
- All expected branches
- All expected tags
- Latest file versions
- Repository size and large files
- LFS objects
- File mode and symlink behavior
- Clean checkout build
- Unit, integration, and release tests
- CI/CD behavior
- Release packaging and artifact output

The number of Git commits may differ from Perforce changelist count. `git-p4` creates Git commits differently and may combine or omit changes that do not affect the selected depot path.

## 10. Configure GitHub

After the first successful push:

1. Set the default branch to `main`.
2. Configure branch protection.
3. Set required status checks and review rules.
4. Add teams and repository permissions.
5. Add `CODEOWNERS`.
6. Configure Actions, secrets, environments, Dependabot, and security features.
7. Add required repository files.
8. Update build and release systems to use the GitHub remote.
9. Create issue, project, review, and release workflows where required.

Perforce permissions are not copied. Test access with representative users and teams.

## 11. Synchronize the final cutover

Plan a write freeze at the cutover.

1. Announce the freeze.
2. Restrict or stop Perforce submissions.
3. Re-run the same `git-p4 clone` command in a clean directory, or synchronize an existing converted repository.
4. Review and normalize new branches and tags.
5. Push `--all` and `--tags`.
6. Verify the latest changelist, commit, branch, and tag versions.
7. Run a clean build and tests.
8. Announce GitHub as the source of truth.

For an existing migration repository that is kept synchronized:

```powershell
cd C:\Migration\PRODUCT
git p4 rebase
git push origin --all
git push origin --tags
```

Do not run `git p4 submit` during a one-way cutover. That submits Git commits back to Perforce.

## 12. Rollback and retention

Keep until migration acceptance:

- The original Perforce depot
- Conversion logs
- The local Git repository
- Branch and label mapping records
- Validation and test reports
- Repository and team inventory
- LFS inventory

If cutover validation fails:

1. Resume Perforce writes.
2. Keep GitHub in read-only or draft state.
3. Fix the missing history, branch, tag, or file mapping.
4. Repeat synchronization and validation.
5. Do not retire Perforce until users accept GitHub.

## 13. Production cutover checklist

- [ ] Depot and repository boundaries approved
- [ ] Perforce access and client configuration verified
- [ ] Full or pilot changelist scope approved
- [ ] Branch mapping reviewed
- [ ] Stream mapping or repository split reviewed
- [ ] Label inventory reviewed
- [ ] Tag mapping reviewed
- [ ] Large files identified
- [ ] Git LFS configured where needed
- [ ] Sensitive data scan completed
- [ ] GitHub organization and repository access confirmed
- [ ] Branches pushed
- [ ] Tags pushed
- [ ] Default branch set
- [ ] Branch protection configured
- [ ] Permissions recreated
- [ ] Clean build passes
- [ ] Tests pass
- [ ] CI/CD remotes updated
- [ ] IDE and workstation instructions updated
- [ ] Final Perforce freeze completed
- [ ] Final synchronization completed
- [ ] Rollback source retained
- [ ] Cutover announced

## Official references

- [GitHub migration paths](https://docs.github.com/en/enterprise-cloud@latest/migrations/overview/migration-paths-to-github)
- [Adding locally hosted code to GitHub](https://docs.github.com/en/enterprise-cloud@latest/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)
- [Git `git-p4` documentation](https://git-scm.com/docs/git-p4)
- [GitHub command line repository creation](https://cli.github.com/manual/gh_repo_create)
