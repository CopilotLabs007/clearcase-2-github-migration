# Native IBM EWM Bridge for ClearCase to GitHub Migration

## Overview

The IBM-recommended native bridge connects:

**DOORS Next requirements → EWM work items → GitHub Enterprise repositories**

If the organization already uses IBM Engineering Lifecycle Management (ELM), EWM acts as the traceability and workflow layer between requirements and GitHub source activity. IBM describes this as linking Git commits to EWM work items through repository registration, Git authorization, and a GitHub Enterprise webhook: [IBM EWM basic GitHub integration](https://www.ibm.com/docs/en/engineering-lifecycle-management-suite/workflow-management/7.1?topic=enterprise-configuring-basic-integration-github), [Historical IBM Rational/GitHub integration example](https://gist.github.com/barlowm/a3d530f66e4463887d0994c8af630fb9).

## Problem It Solves

ClearCase migration can otherwise leave requirements, work items, source changes, reviews, and releases disconnected.

The bridge enables GitHub commits and pull requests to reference EWM work items linked to DOORS Next requirements. It preserves an auditable path from a requirement to implementation and approval.

## Migration Architecture

```text
DOORS Next
    ↓
EWM stories/tasks/defects
    ↓
GitHub commits and pull requests
```

GitHub becomes the source-control and code-review system. DOORS Next remains the requirements system.

## Benefits

- Preserves requirements traceability during ClearCase migration.
- Provides navigation from requirements to code, reviews, builds, and tests.
- Supports audits and release evidence.
- Allows migration in stages without replacing existing IBM requirements management.

## Migration and Integration Requirements

IBM EWM must be part of the solution. DOORS Next alone does not provide the work-item-to-GitHub bridge.

- Register and authorize the GitHub Enterprise repository in EWM.
- Configure the GitHub Enterprise webhook and required network access.
- Define OSLC links between DOORS Next requirements and EWM work items.
- Require EWM work-item identifiers in commits or pull-request descriptions.
- Map ClearCase streams, branches, labels, and baselines to Git branches and tags.
- Verify historical ClearCase traceability before cutover.

This is a traceability integration, not a ClearCase migration tool. It does not extract ClearCase history or automatically associate legacy changes with requirements. Historical relationships must be mapped and validated during migration.
