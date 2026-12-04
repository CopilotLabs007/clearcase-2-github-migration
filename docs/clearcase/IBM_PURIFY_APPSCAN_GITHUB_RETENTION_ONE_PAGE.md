# Retaining IBM Rational Purify and HCL AppScan after ClearCase to GitHub Migration

> **Purpose:** Preserve the customer's existing Purify and on-premises AppScan security gates after migrating source from ClearCase to GitHub, without purchasing GitHub Advanced Security (GHAS). GitHub becomes the source and CI/CD control plane; the existing vendor tools continue to run scans and hold detailed findings.

## Target Architecture

```text
GitHub Enterprise Repository
            |
            v
GitHub Actions or Jenkins
            |
            +--> Approved Windows/Linux self-hosted runner
            |        |
            |        +--> IBM Rational Purify --> runtime memory report
            |        +--> HCL AppScan (Enterprise/Source) --> SAST/DAST/API scan report
            |
            v
GitHub workflow status + immutable run artifacts
AppScan Enterprise / console: central findings & policy management
```

- Use **GitHub Actions** for GitHub-native triggers, status checks, and artifact retention.
- Use **Jenkins** only when it is already the enterprise build controller or is required for network/licensing isolation.
- **No GHAS license required:** Findings stay in AppScan and pipeline artifacts; GHAS features (Code Scanning Security tab, secret push protection) are not included.
- Use approved **self-hosted runners** with network access to the Purify license server, AppScan Enterprise server, and isolated test targets.

## Integration by Tool

| Tool / scan | Pipeline integration | Result handling |
|---|---|---|
| **Purify (C/C++ runtime)** | Build with Purify instrumentation and execute automated tests on a compatible, licensed self-hosted runner via CLI script. | Archive Purify's native report; fail the check on agreed blocking memory/leak findings. |
| **AppScan SAST (Source)** | Invoke the on-premises AppScan Source CLI/API from the runner on pull requests or pushes. | Publish findings to AppScan Enterprise; return workflow pass/fail status and summary artifact to GitHub. |
| **AppScan DAST / API** | Deploy the build to an authorized, isolated test environment reachable by AppScan Enterprise, then trigger the scan via CLI/API. | Manage findings in AppScan Enterprise; report workflow status to GitHub. Never target production without authorization. |

Enforce the workflow check via GitHub branch protection so code cannot merge without passing Purify and AppScan gates. Store AppScan service credentials in GitHub Actions Secrets (or enterprise vault), and retain existing approved tools for any gaps outside Purify/AppScan (such as dependency or secret scanning).
