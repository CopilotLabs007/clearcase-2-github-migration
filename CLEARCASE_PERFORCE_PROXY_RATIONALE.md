# Perforce as a Proxy for IBM ClearCase – GitHub Migration POC

| Version | Date | Status | Audience |
|---|---|---|---|
| 1.0 | 2026-11-30 | Final – for review | Internal team and customer |

**Purpose:** Explain why Perforce Helix Core is used as a stand-in for IBM ClearCase in the GitHub Enterprise Cloud (GHEC) migration POC, how closely the two match, and what the POC does and does not prove.
**Context:** We could not set up a ClearCase environment because of licensing constraints. Perforce is the closest freely available (trial) system with the same centralized source-control model.

---

## 1. Summary

| Item | Position |
|---|---|
| Overall similarity (weighted, see §3) | **~75%** architectural/workflow overlap |
| Downstream pipeline reuse (Git history → GHEC) | **~85–90%** reusable for ClearCase |
| Upstream extraction reuse (source system → Git) | **~10%**. ClearCase needs its own extractor (no `git-p4` equivalent) |
| Verdict | Perforce is a valid proxy for proving the **target-side migration pipeline**. It is **not** proof of ClearCase extraction fidelity. |

> These are indicative engineering estimates, not vendor compatibility scores. Perforce is not a drop-in replacement for ClearCase.

---

## 2. Why Perforce is the closest proxy

1. **Same paradigm:** both are centralized, server-authoritative version control systems with client/server checkout. Git is the only distributed system in the pipeline.
2. **Large, multi-project repositories:** a ClearCase VOB and a Perforce depot both hold large monorepo-style trees with many components. Both force the same decision: how to split them into GitHub repositories.
3. **Per-file version history:** ClearCase elements and Perforce files are both versioned individually. Converting either into repository-wide Git commits raises the same issues.
4. **Stream-based branching:** UCM streams and Perforce streams both use parent/child flows (main → release → feature) that map to Git branches.
5. **Granular access control:** ClearCase ACLs and Perforce protections both work at path level. GitHub works at repository level, so both need an access redesign.
6. **No native GitHub importer:** GitHub can't import either system directly. Both need a conversion step (`git-p4` for Perforce, a custom `git fast-import` converter for ClearCase).
7. **Available now:** a Perforce Helix Core trial can be installed without a commercial license.

---

## 3. Concept mapping and similarity score

| # | Dimension (weight) | IBM ClearCase | Perforce Helix Core | GitHub (target) | Match |
|---|---|---|---|---|---|
| 1 | Architecture (15) | Centralized, VOB server + registry | Centralized, `p4d` server | Distributed Git + GHEC | 95% |
| 2 | Repository / monorepo (10) | VOB (multi-component) | Depot | Repository (split by ownership) | 80% |
| 3 | Versioned unit / history (10) | Element → versions | File → revisions | Commit (snapshot) | 90% |
| 4 | Change grouping (10) | UCM Activity / change set (Base: non-atomic) | Changelist (atomic) | Commit | 70% |
| 5 | Branching (15) | Per-element branches; UCM streams | Streams / branch specs | Branches | 75% |
| 6 | Release markers (10) | Label / UCM Baseline (per-element) | Label | Tag / Release | 70% |
| 7 | Workspaces / views (10) | Snapshot & **Dynamic** views, Config Specs | Client workspace + view mapping | Clone, sparse checkout | 45% |
| 8 | Permissions (10) | OS/ACL, element-level | Protections table, path-level | Org/Team/Repo roles, rulesets | 70% |
| 9 | Triggers / hooks (5) | ClearCase triggers | Server triggers | Git hooks, Actions, webhooks | 80% |
| 10 | Binaries / locking (5) | Supported; reserved checkouts; derived objects | Strong support; exclusive lock (`+l`) | Git LFS (+ LFS locking) | 85% |
| | **Weighted total** | | | | **≈ 76%** |

**Formula:** Σ(weight × match) / 100. Scores above 70% mean the migration behaviour can be represented well. Scores below 50% need separate ClearCase validation.

---

## 4. What the POC proves and what it does not

| In POC scope (transferable; status in §5) | Not proven (ClearCase-specific, Stage 2) |
|---|---|
| Centralized history → Git commit conversion (authors, timestamps, messages) | VOB extraction (`cleartool`) and custom converter |
| Stream/branch → Git branch mapping and naming conventions | Per-element branch topology collapsing into repo-wide branches |
| Label → Git tag conversion and validation against builds | UCM Baselines and Activities fidelity |
| Monorepo split strategy and push to GHEC | Config Specs and Dynamic Views (no Git equivalent, workflow redesign) |
| Large/binary file handling (Git LFS) | Derived objects / clearmake build avoidance |
| Permission redesign to GHEC teams and rulesets | Element-level ACLs, ClearCase triggers, MultiSite replicas |
| Validation checklist (file hash, history, branch, and tag parity) | ClearQuest integration (issues/work items) |

**Out of scope for both systems:** PRs, issues, and CI/CD run history. Neither ClearCase nor Perforce stores these. They are migrated from their own source systems (Jira/ClearQuest, Jenkins), or the pipelines are rebuilt as GitHub Actions.

**Merge requests and review metadata:** ClearCase has no native merge-request or pull-request concept, and Perforce Helix Core similarly stores source history as submitted changelists rather than native merge requests. Perforce review tools such as Helix Swarm maintain review data separately. Conversion tools and bridges such as `git-p4`, `p4-fusion`, and Git Fusion migrate or synchronize submitted source-control changes, branches, and tags; open shelves and external review metadata are not migrated as GitHub pull requests. GitHub pull requests must be recreated or not recreated according to the approved workflow.

**ClearCase pipelines and integrations (possible paths):**
- **CI/CD:** Jenkins/ClearCase plugin or clearmake builds → GitHub Actions (or Jenkins repointed to GitHub). Build avoidance (derived objects) → Actions caching and artifacts.
- **Triggers:** pre/post-op triggers → branch protection/rulesets, required status checks, Actions workflows, or webhooks.
- **ClearQuest / work items:** export via API/CSV → GitHub Issues/Projects or Jira, with commit-message keys to keep traceability. **Release baselines** → GitHub Releases; **binaries/artifacts** → Git LFS, GitHub Packages, or Artifactory.

---

## 5. POC pipeline (as executed)

```
Perforce depot (//streamsDepot)  →  git p4 clone --detect-branches --import-labels
   →  local Git repo (Main, mainline, Release-1.2, feature_1.2.3)  →  git push  →  GHEC
```
Equivalent ClearCase pipeline: `VOB → cleartool extraction → custom converter (git fast-import) → local Git → GHEC`. Only the first two stages differ.

| Check | Perforce source | GitHub result | Status |
|---|---|---|---|
| Streams → branches | 4 streams (Main, mainline, Release-1.2, feature_1.2.3) | 4 branches; heads match local refs | Done |
| Labels → tags | 4 labels | 4 annotated tags (`The_Matrix`, `feat-1.2.3`, `phoenix-rises-1.2.3`), each on the expected branch tip | Done |
| Changelist history | Submitted changelists | 13 commits across all branches | Done (author/date spot-check recommended) |
| Large/binary files (LFS) | None in sample | 0 LFS objects | Pending: add a binary sample |
| Permissions / rulesets | Protections table | Not configured yet | Pending |
| Build/test on migrated code | n/a | Not run | Pending |

**Perforce metadata handling (`git-p4`):**
- **Migrated:** file content and revisions, changelist description → commit message (with `[git-p4: depot-paths ... change = N]` trailer for traceability), submitter and date → author and timestamp (via `git-p4.mapUser` / P4 user table → name and email), streams → branches, labels → tags, executable bit.
- **Approximated:** integrations/merges become linear commits per branch (merge parents are not always reconstructed); renames show as delete + add.
- **Not migrated (rebuild or archive):** protections, triggers, stream/client specs, shelved and pending changelists, jobs, Swarm reviews, and RCS keyword expansion. Keep Perforce read-only for audit.

---

## 6. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Overstating that POC results apply to ClearCase | Report the proxy score and the §4 boundary explicitly in all deliverables |
| ClearCase Base (non-UCM) has non-atomic check-ins | Converter groups versions by user, comment, and time window. Validate on a pilot VOB. |
| Per-element labels don't match any single Git commit | Migrate only consistent release labels/baselines as tags |
| Dynamic view / config-spec workflows | Define a branch/tag strategy and a documented checkout/build process |
| Excluded history or metadata | Keep ClearCase read-only for archival access |

---

## 7. Recommendation

- **Stage 1 (current):** complete the Perforce → GHEC POC to prove the conversion, branch/tag mapping, LFS, permissions, and validation approach.
- **Stage 2 (when a ClearCase license is available):** run a pilot VOB through the custom extractor. Validate the 30–55% gap areas (views, config specs, UCM activities/baselines, element-level branching and ACLs). Reuse the Stage 1 downstream pipeline and checklist unchanged.

**Bottom line:** Perforce matches about 75% of ClearCase's architecture and workflow. This makes it a sound, low-cost proxy for de-risking the GitHub side of the migration. It does not prove the ClearCase extraction step, so that still needs its own validation.

---

## 8. Glossary and references

**VOB:** Versioned Object Base (ClearCase repository). 
**UCM:** Unified Change Management (ClearCase streams, activities, baselines). 
**Config Spec:** rules that select which element versions a view shows. 
**Depot / Stream / Changelist:** Perforce repository, branch-like line of development, and atomic change. 
**GHEC:** GitHub Enterprise Cloud. **Git LFS:** Git Large File Storage.

References: 
Git docs – `git-p4` and `git fast-import`; 
GitHub Docs – GitHub Importer and GitHub Enterprise Importer (scope: neither supports Perforce or ClearCase natively); 
Perforce Helix Core docs (streams, protections); internal: *ClearCase_Perforce_GitHub_Migration_POC.docx*, *ClearCase_to_GitHub_Migration_Matrix_One_Page.docx*, *P4-GitHub migration.docx*.

## 9. Pipelines and Integration Tools

**Top 3 CI/CD tools used with ClearCase:** the tools most often paired with ClearCase are Jenkins, IBM Rational Build Forge and IBM UrbanCode. This ranking comes from general industry knowledge, not from anything tested in this POC.

| # | Tool | How it works with ClearCase | Why teams pick it | Path to GitHub |
|---|---|---|---|---|
| 1 | **Jenkins** (earlier Hudson) | The ClearCase plugin and the ClearCase UCM plugin check out snapshot views, watch for changes, and can create baselines after a build | Free, the most widely used, and has a large plugin ecosystem | **Easiest.** Keep Jenkins and point it at GitHub, or rewrite the jobs as GitHub Actions workflows. |
| 2 | **IBM Rational Build Forge** | Runs `cleartool` and `clearmake` steps from build projects; often linked to ClearQuest records | Common in IBM Rational shops on legacy enterprise and C/C++ builds | **Moderate.** Build Forge is outdated, so rebuild its projects as GitHub Actions or Jenkins pipelines and replace `clearmake` with Make, CMake or MSBuild. |
| 3 | **IBM UrbanCode Build / Deploy** (now sold by HCL) | UrbanCode Build pulls source from ClearCase; UrbanCode Deploy promotes builds through environments based on UCM baselines | Release and deployment orchestration with approvals | **Low effort** for UrbanCode Deploy, since it can take artifacts from GitHub Actions. Replace UrbanCode Build with Actions. |

*Honourable mentions:* TeamCity and Atlassian Bamboo also had ClearCase support, but it is less common and their ClearCase connectors are largely out of support.

## 10. Migration Summary

**Migrated**

1. **History:** all files and changelists (13 commits).
2. **Commit details:** descriptions, changelist numbers, authors and dates carried over (not yet spot-checked).
3. **Streams:** `Main`, `mainline`, `Release-1.2`, `feature_1.2.3` are now GitHub branches.
4. **Labels:** 4 labels are now tags.
5. **Large/binary files:** LFS (Git Large File Storage) can be used, but it is untested in this migration.

**Not migrated**

1. **Stream relationships:** parent/child links lost; merges are plain commits; renames show as delete + add.
2. **Perforce-only items:** permissions, triggers, workspace specs, shelved/pending changelists, jobs, reviews. Executable bit likely lost on Windows; 
