# Migrating a Perforce Repository to GitHub

## Overview

GitHub does not provide a direct Perforce-to-GitHub importer. The official migration path is:

```text
Perforce repository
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

This process migrates source code and Git history. It does not automatically migrate:

- Perforce changelists as native GitHub objects
- Pull requests or code-review discussions
- Issues or GitHub projects
- Wikis
- Perforce permissions
- Perforce Streams topology
- Shelved changelists
- Perforce merge policies
- CI/CD configuration
- Perforce triggers or automation

Official GitHub reference:

- [Migration paths to GitHub](https://docs.github.com/en/enterprise-cloud@latest/migrations/overview/migration-paths-to-github)
- [git-p4 documentation](https://git-scm.com/docs/git-p4)
- [Adding locally hosted code to GitHub](https://docs.github.com/en/enterprise-cloud@latest/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github)

## 1. Plan the Migration

Create a migration inventory that records:

- Perforce depot path
- Repository or stream name
- Repository owner
- Total changelist count
- Repository size
- Largest file size
- Branches and labels
- Team owners
- External integrations
- Build and release dependencies
- Sensitive files or credentials
- Applications that reference the repository URL

Decide whether to migrate:

- The complete depot history with `@all`
- A specific changelist range
- Only the latest snapshot

A complete migration is recommended for an audit trail. A snapshot migration is faster and may be sufficient if historical fidelity is not required.

Test the process on a pilot repository before migrating production repositories.

## 2. Prepare the Environment

Install and verify:

- Git
- Python
- Perforce command-line client, `p4`
- GitHub CLI or Git
- Optionally, `git-sizer` for repository-size analysis

Verify Git and `git-p4`:

```powershell
git --version
git p4
```

Configure access to Perforce:

```powershell
set P4PORT=perforce.example.com:1666
set P4USER=your-perforce-user
p4 login
p4 info
```

Replace `perforce.example.com:1666` with the actual Perforce server.

Authenticate GitHub CLI:

```powershell
gh auth login
gh auth status
```

## 3. Inventory the Perforce Path

Inspect the depot path before migration:

```powershell
p4 files //depot/fmt/...@all
p4 changes -m 10 //depot/fmt/...@all
p4 labels
p4 dirs //depot/fmt/*
```

Choose the repository mapping. For example:

```text
Perforce: //depot/fmt/...
GitHub:   my-org/fmt
Git branch: main
```

If one depot path contains multiple unrelated products, migrate them as separate GitHub repositories rather than combining them.

## 4. Measure Repository Size

Repository size affects migration time and GitHub limits.

Measure the source depot approximately:

```powershell
p4 sizes -s //depot/fmt/...@all
```

After conversion, inspect the Git repository:

```powershell
git sizer --no-progress
git count-objects -vH
```

Large files must be handled carefully. GitHub recommends avoiding files larger than 100 MB and supports Git LFS for large binary assets.

## 5. Import Perforce History with git-p4

Create a clean migration directory:

```powershell
mkdir C:\Migration
cd C:\Migration

git p4 clone --destination=fmt //depot/fmt/...@all
cd fmt
```

For a depot path without a branch import requirement:

```powershell
git p4 clone //depot/fmt/...@all
```

`@all` imports the complete changelist history. A changelist range can be used for testing or partial migration:

```powershell
git p4 clone --destination=fmt //depot/fmt/...@1,1000
```

If no revision range is specified, `git-p4 clone` can import the head revision as a single commit.

## 6. Import Branches and Labels

Use branch detection for mapped Perforce branches:

```powershell
git p4 clone --detect-branches --destination=fmt //depot/fmt/...@all
```

Import Perforce labels as Git tags:

```powershell
git p4 clone --import-labels --destination=fmt //depot/fmt/...@all
```

Inspect the result:

```powershell
git branch -a
git tag -n
git for-each-ref --format="%(refname:short)"
git log --graph --decorate --oneline --all
```

Perforce branches and streams do not always map cleanly to Git branches. Review and document any manual adjustments.

## 7. Prepare the Git Repository

The imported repository may use `master` as the default branch:

```powershell
git branch -m master main
```

Verify repository state:

```powershell
git status
git log -10 --oneline --decorate
git branch -a
git tag -n
git remote -v
```

Check executable files, symbolic links, line endings, binary files, submodules, and external build dependencies.

## 8. Create the GitHub Repository

Create an empty private or internal repository in the destination GitHub organization:

```text
Organization: my-org
Repository: fmt
Visibility: private, internal, or public
```

Do not initialize the GitHub repository with a README, license, or `.gitignore`. GitHub recommends this when importing an existing repository from the command line.

## 9. Push to GitHub

Using GitHub CLI:

```powershell
cd C:\Migration\fmt

gh repo create my-org/fmt --source=. --private --remote=origin --push
```

Alternatively, create the repository first and configure it as a remote:

```powershell
git remote add origin https://github.com/my-org/fmt.git
git remote -v
git push -u origin main
git push origin --tags
```

Push all detected local branches:

```powershell
git push origin --all
git push origin --tags
```

Do not use `git push --mirror` unless you intentionally want to copy all refs, including internal `git-p4` references.

## 10. Validate the Migration

Compare the source and destination:

```powershell
git ls-files
git rev-list --all --count
git ls-remote --heads origin
git ls-remote --tags origin
git fsck --full
```

Validate:

- Repository file count
- Commit count
- Latest file versions
- Directory structure
- Branch names
- Tag names
- Executable attributes
- Submodules and external dependencies
- Large and binary files
- Build and test results
- CI/CD behavior

Run the project build and test workflow from a clean checkout.

The Git commit count may differ from the Perforce changelist count. Git commits are generated differently, and a changelist that does not change the selected depot path may not appear in the imported repository.

## 11. Scan for Secrets and Large Files

Before making the repository broadly available, scan Git history:

```powershell
git log --all --stat
git grep -n -E "(password|secret|api[_-]?key|token)" $(git rev-list --all)
```

If sensitive data is found, remove it before exposing the repository. Follow GitHub's [removing sensitive data guidance](https://docs.github.com/en/enterprise-cloud@latest/authentication/keeping-your-account-and-data-secure/removing-sensitive-data-from-a-repository).

For large binary assets, configure Git LFS before the production push:

```powershell
git lfs install
git lfs track "*.zip"
git lfs track "*.bin"
git add .gitattributes
git commit -m "Configure Git LFS"
git push origin main
```

## 12. Perform the Final Cutover

1. Schedule a Perforce write freeze.
2. Stop writers or restrict submissions.
3. Re-run the migration or update the local Git repository.
4. Push the updated branches and tags.
5. Verify the latest source state.
6. Lock the GitHub repository as read-only if needed.
7. Notify development teams.

If the repository is continuously updated:

```powershell
cd C:\Migration\fmt
git p4 rebase
git push origin --all
git push origin --tags
```

Do not run `git p4 submit` during the migration unless the Git changes are explicitly intended to be submitted back to Perforce.

## 13. Update Integrations

After migration, update:

- CI/CD repository URLs
- Jenkins, Azure Pipelines, Buildkite, and deployment credentials
- IDE and workstation remotes
- Branch protection rules
- CODEOWNERS
- Teams and repository permissions
- Dependabot and security policies
- GitHub Actions secrets and environments
- Developer setup documentation
- Deployment and release scripts
- Build and artifact servers

Recreate pull requests, issue tracking, review workflows, permissions, and automation outside `git-p4` where required.

## 14. Rollback and Retention

Keep the following until the cutover has been accepted:

- The original Perforce server
- The converted Git repository
- Migration logs
- Validation reports
- Repository inventory
- LFS and binary-file inventory

If the migration fails, restore normal Perforce operations and correct the Git conversion or mapping. Do not delete the Perforce source until the GitHub repository has passed build, test, security, and user acceptance checks.

## 15. Pilot Migration Checklist

- [ ] Perforce depot path confirmed
- [ ] Migration scope approved
- [ ] Perforce access verified
- [ ] Git and `git-p4` installed
- [ ] Branch and label requirements documented
- [ ] Repository size measured
- [ ] Sensitive data scan completed
- [ ] Large files or LFS identified
- [ ] GitHub organization and repository access confirmed
- [ ] Pilot repository imported
- [ ] GitHub branches and tags verified
- [ ] Build succeeds
- [ ] Tests pass
- [ ] Integrations updated
- [ ] Final Perforce freeze completed
- [ ] Final synchronization completed
- [ ] Cutover announced
- [ ] Perforce repository retained for rollback
