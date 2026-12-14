# ClearCase to GitHub Migration: Customer Discovery Cheat Sheet

**Opening statement:**

> "We would like to understand your existing ClearCase environment, development workflows, repository structure, and integration landscape. Based on this discovery, we can recommend an appropriate migration strategy to GitHub, identify potential challenges, and provide a realistic effort and timeline estimate."

Use this guide during customer discovery calls. Each question explains what you are trying to understand, why it matters technically, and how the answer affects migration estimation.

## 1. Primary discovery questions

| # | Question to the customer | Why ask? (Technical understanding) | Migration / estimation impact |
|---|---|---|---|
| 1 | Are you using **Base ClearCase or UCM**? | Understand whether you use basic VOB, version, and branch management or UCM concepts such as Projects, Streams, Components, Activities, and Baselines. | Base ClearCase generally needs source and version conversion. UCM requires additional metadata and relationship mapping. |
| 2 | How many **VOBs and UCM Components** do you have? | Understand repository structure, number of applications, source-code distribution, and shared components. | More VOBs and Components mean more inventory, mapping, migration jobs, and validation. |
| 3 | Are developers using **Dynamic Views or Snapshot Views**? | Understand how developers access source code. Dynamic Views use config specs to select versions; Snapshot Views use load rules to populate local workspaces. | Config specs, load rules, and workspace dependencies need analysis. This affects migration design and developer transition. |
| 4 | Do you need **complete revision history or only the latest source code**? | Understand whether historical versions, branches, merges, and author information must be retained. | Latest source only is simpler. Full history requires historical conversion, branch mapping, and validation. |
| 5 | Do you need to preserve **UCM Activities, Baselines, and Release Labels**? | Understand audit, release-management, and traceability requirements, including whether teams need to trace changes to development activities and releases. | May require custom extraction scripts, metadata transformation, Git tags, and external traceability reports. |
| 6 | Are there **shared VOBs or cross-project dependencies**? | Identify common libraries, shared components, and applications that depend on other projects. | Affects GitHub repository structure, dependency mapping, migration sequence, and integration testing. |
| 7 | Which **CI/CD platform** are you currently using—Jenkins, Azure DevOps, or something else? | Understand how builds retrieve source code and whether pipelines use ClearCase commands, triggers, labels, or custom scripts. | Existing integrations need modification. Pipeline modernization or migration to GitHub Actions adds separate effort. |
| 8 | What is the **migration deadline and acceptable downtime**? | Understand business deadlines, release schedules, developer availability, and how long source control can be unavailable. | Determines phased migration, parallel runs, final delta synchronization, cutover, rollback, and resource planning. |

## 2. Additional questions to uncover hidden complexity

| # | Question | Why ask? | Estimation impact |
|---|---|---|---|
| 9 | What is the total repository size (GB/TB)? | Understand the volume of source code, historical data, and binary files. | Affects transfer duration, conversion performance, and infrastructure requirements. |
| 10 | How many developers and teams are involved? | Understand the number of users, teams, permissions, and development workflows. | Affects access migration, onboarding, training, and cutover coordination. |
| 11 | Do you have custom ClearCase triggers, scripts, or integrations? | Identify automation around check-in, checkout, builds, labels, and release processes. | Custom scripts may need redesign or replacement with GitHub APIs and Actions. |
| 12 | Are there regulatory, compliance, or audit requirements? | Understand whether historical changes, authorship, approvals, and release traceability must be retained. | Adds metadata preservation, evidence collection, and audit-validation effort. |
| 13 | Have you finalized your target GitHub repository structure? | Understand whether you want one repository per application, per component, or a monorepo. | Affects repository mapping, branching strategy, permissions, and migration sequencing. |

## 3. Quick complexity assessment

Use these indicators while listening to the customer.

| Area | Lower complexity | Higher complexity |
|---|---|---|
| ClearCase | Base ClearCase | UCM |
| VOBs | Few VOBs | Many VOBs |
| Views | Simple configuration | Complex Dynamic View config specs |
| History | Latest source only | Full history and branches |
| Metadata | No preservation | Activities, Baselines, and traceability |
| Dependencies | Independent projects | Shared VOBs or Components |
| CI/CD | Simple source checkout | Custom Jenkins integrations |
| Cutover | Flexible downtime | Minimal downtime |

*These are relative indicators, not a substitute for a technical assessment.*

## 4. What to capture before ending the call

### Discovery notes checklist

**0/11 captured**

- [ ] Base ClearCase / UCM confirmed
- [ ] Number of VOBs and Components
- [ ] Dynamic / Snapshot Views
- [ ] Latest source / Full history
- [ ] UCM metadata preservation requirements
- [ ] Shared VOBs and dependencies
- [ ] CI/CD platform and custom integrations
- [ ] Repository size and developer count
- [ ] Compliance and audit requirements
- [ ] Deadline and downtime
- [ ] Target GitHub repository structure

## 5. Your consulting approach

Keep this simple throughout the meeting:

1. **Discover** — Understand the existing ClearCase environment.
2. **Assess** — Identify complexity, dependencies, and risks.
3. **Recommend** — Define GitHub architecture and migration strategy.
4. **Estimate** — Calculate effort, resources, timeline, and cutover plan.

> "We should not estimate the migration purely based on the number of VOBs. We also need to understand historical data, UCM metadata, shared dependencies, developer workflows, and existing integrations. These factors determine the actual migration complexity."

This is the key distinction between simply collecting requirements and performing a proper migration advisory assessment.


## 6. Closing statement

> "Based on today's discussion, we will consolidate the current-state assessment, identify migration dependencies and risks, and propose a phased migration approach. We may need a follow-up technical assessment of selected VOBs and UCM Components before finalizing the estimates."
