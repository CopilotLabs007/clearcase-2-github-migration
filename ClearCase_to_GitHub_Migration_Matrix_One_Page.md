# 🔄 ClearCase to GitHub Enterprise Cloud Migration Matrix

> 🟦 **One-page feasibility assessment**  
> What moves, what does not, and how to handle each migration area.

## 🧭 Migration Overview

ClearCase has no native direct importer for GitHub. Source history generally requires extraction and custom conversion with a tool such as `git fast-import`, followed by a push to GitHub Enterprise Cloud.

```text
ClearCase / UCM / VOBs
      |
      v
Custom extraction and conversion
      |
      v
Git repository
      |
      v
GitHub Enterprise Cloud
```

> 🟨 **Scope note:** GitHub Enterprise Importer is for supported GitHub-to-GitHub migrations. GitHub Importer handles Git repositories. Neither is a native ClearCase-to-Git migration tool.

## 🗺️ Migration Feasibility Matrix

| ClearCase item / capability | GitHub equivalent | Can it migrate? | Migration method / tool | Reason / key limitation | Resolution / recommendation |
|---|---|---|---|---|---|
| **Commits / file versions** | Git commits and file history | <span style="color:#1a7f37">**Yes — with conversion**</span> | ClearCase extraction + custom converter; generate Git history with `git fast-import`, then push to GHEC | ClearCase is not Git; no native GitHub importer. Atomic change sets may not map cleanly. | Pilot history depth; validate authors, timestamps, comments, renames, deletes, and representative versions. |
| **Branches / UCM streams** | Git branches | <span style="color:#0969da">**Yes — with mapping**</span> | Extract branch/stream topology and create Git refs during conversion | ClearCase supports per-element branching; Git branches represent repository-wide snapshots. | Define a branch strategy and map selected Base branches or UCM streams; document excluded or collapsed branches. |
| **Labels / UCM baselines** | Git tags / release tags | <span style="color:#9a6700">**Partially**</span> | Custom conversion script maps selected labels or baselines to Git tags | ClearCase labels can apply to individual elements; Git tags point to a repository commit. | Prefer consistent build/release labels or UCM baselines; validate each tag against a known build. |
| **Pull Requests** | GitHub Pull Requests | <span style="color:#cf222e">**No — not in ClearCase**</span> | Export or recreate records separately if PR data exists in another platform | ClearCase has no PR review or merge-request object. | Identify the review system, if any, and migrate only required records selectively. |
| **Issues / work items** | GitHub Issues / Projects | <span style="color:#cf222e">**No — not in ClearCase**</span> | Use the actual tracker’s API, exporter, or CSV import | ClearCase itself does not manage issues or work-item lifecycle data. | Assess ClearQuest or the actual tracker separately; map IDs, statuses, owners, links, and attachments. |
| **CI/CD pipelines and build history** | GitHub Actions, runs, and artifacts | <span style="color:#cf222e">**No — not from ClearCase**</span> | Rebuild pipeline definitions as GitHub Actions YAML; migrate scripts separately; retain legacy logs as needed | Pipelines usually live in Jenkins or UCM build tooling; ClearCase is only a source-control dependency. | Inventory build servers, scripts, agents, secrets, artifacts, and approvals. Recreate and test workflows; run history is generally not portable. |
| **Triggers / hooks** | Git hooks, GitHub Actions, or webhooks | <span style="color:#9a6700">**Partially — rewrite**</span> | Inventory ClearCase triggers and reimplement logic in Git hooks, Actions, or external automation | Trigger APIs, execution context, and event models differ. | Classify each trigger by purpose, then redesign and test it rather than copying it directly. |
| **Config specs / views** | Branches, tags, sparse checkout, or worktrees | <span style="color:#cf222e">**No direct equivalent**</span> | Redesign selection rules and developer workflow | Dynamic views and config-spec evaluation have no direct Git equivalent. | Replace them with an agreed branch/tag model and a documented checkout and build process. |
| **VOB structure / permissions** | Repositories, teams, and rulesets | <span style="color:#9a6700">**Partially — redesign**</span> | Plan VOB-to-repository boundaries and configure teams, repository permissions, and rulesets in GHEC | VOBs and element-level ACLs do not map one-to-one to repositories and GitHub permissions. | Split repositories by ownership, access boundary, and lifecycle; recreate governance and access controls. |
| **Binary files / derived objects** | Git LFS, Packages, or Actions artifacts | <span style="color:#9a6700">**Partially / no direct equivalent**</span> | Assess file types and sizes; use Git LFS for suitable versioned binaries; replace build avoidance with CI caching or artifacts | ClearCase derived objects and clearmake build-avoidance data are not Git source history. | Identify large binaries and generated outputs; exclude or rebuild generated content where appropriate; plan LFS capacity. |

## 🚀 Recommended Migration Approach

1. **Assess** Base ClearCase versus UCM, VOBs, branches, streams, labels, baselines, triggers, binaries, and connected tools.
2. **Choose the history scope:** full history, baseline/release-centric history, or tip-only migration.
3. **Convert source history** to Git using a custom extraction process such as `git fast-import`, then push to GHEC.
4. **Rebuild CI/CD** and recreate governance, permissions, and repository rules.
5. **Validate builds and release snapshots** against known ClearCase baselines or labels.
6. **Keep ClearCase read-only** for archival access if metadata or history is excluded.

> 🟧 **Architecture rule:** Pull Requests, Issues, pipelines, and review systems should be treated as separate migrations whenever they are owned by another platform.

## ✅ Final Decision Checklist

- [ ] VOB and repository boundaries are approved.
- [ ] History depth and baseline scope are selected.
- [ ] Branch and stream mapping is documented.
- [ ] Label and baseline conversion is validated.
- [ ] Binary and generated-file handling is planned.
- [ ] CI/CD dependencies are inventoried.
- [ ] Permissions and governance are mapped to GHEC.
- [ ] ClearCase archival access is retained when required.

---

<sub>🟦 ClearCase assessment · Feasibility matrix · GitHub Enterprise Cloud</sub>
