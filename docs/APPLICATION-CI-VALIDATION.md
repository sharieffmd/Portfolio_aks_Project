# Application CI – Implementation, Validation and Evidence

## 1. Objective

Implemented an Azure DevOps Application CI pipeline to validate the Goal Tracker application, perform security scanning, build Docker images and push them to Azure Container Registry (ACR).

The application consists of:
- Frontend: Node.js
- Backend: Go
- Database: PostgreSQL

The pipeline automates application validation, security scanning, Docker image creation and publishing.

## 2. Pipeline Configuration

| Configuration | Value |
|---|---|
| Pipeline | Application CI |
| YAML | `pipelines/application/application-ci.yml` |
| Repository | `sharieffmd/Portfolio_aks_Project` |
| Branch | `main` |
| Agent | Microsoft-hosted Ubuntu (`ubuntu-latest`) |
| Azure Service Connection | `sc-portfolio-aks-wif` |
| Azure Authentication | Workload Identity Federation |
| Container Registry | `portfolioaksacr2026` |

### Authentication

The pipeline uses the existing Azure DevOps service connection with Workload Identity Federation (WIF).

This avoids storing long-lived Azure client secrets in the pipeline.

## 3. Pipeline Execution Evidence

| Detail | Result |
|---|---|
| Build number | `20261222.1` |
| Git commit | `2c8d931c` |
| Result | Successful |
| Execution time | Approximately 3 minutes 31 seconds |
| ACR image tag | `7` |

**Important:** Azure DevOps Build Number and Build ID are different values. The pipeline uses `$(Build.BuildId)` as the Docker image tag. In this historical run, the image tag was `7`, while the displayed build number was `20261222.1`.

## 4. Implemented Pipeline Stages

### Stage 1 – Source checkout

Checks out the application source code from the GitHub repository.

### Stage 2 – Frontend validation

- Installs Node.js 18 using NodeTool.
- Installs dependencies using `npm ci`.
- Validates JavaScript syntax using `node --check server.js`.

`npm ci` provides a clean dependency installation based on the lock file, helping maintain consistent CI builds.

### Stage 3 – Backend validation

- Installs Go 1.23 using GoTool.
- Downloads dependencies using `go mod download`.
- Executes `go test ./...`.
- Executes `go vet ./...`.
- Compiles the backend using `go build`.

Purpose:
- `go test`: Executes available Go tests.
- `go vet`: Checks for suspicious constructs and common coding mistakes.
- `go build`: Verifies that the backend compiles.

**Testing limitation:** The application did not have a comprehensive backend test suite configured. A successful `go test ./...` execution must not be interpreted as proof of comprehensive application test coverage.

### Stage 4 – Azure authentication

Uses the existing `sc-portfolio-aks-wif` service connection to authenticate to Azure.

### Stage 5 – Trivy installation and source scanning

Installs Trivy and scans the application source and dependency configuration.

The source scan checks dependency vulnerabilities and Dockerfile misconfigurations.

### Stage 6 – Docker image builds

Builds separate Docker images for:
- Goal Tracker frontend
- Goal Tracker backend

Both Dockerfiles use multi-stage builds to separate the build environment from the runtime image.

### Stage 7 – Docker image security scanning

Trivy scans both generated Docker images for HIGH and CRITICAL vulnerabilities.

### Stage 8 – ACR authentication and image push

- Authenticates to ACR using Azure CLI.
- Builds image tags using `$(Build.BuildId)`.
- Pushes frontend and backend images to ACR.

This provides traceability between the CI build and the published container images.

## 5. SonarQube Integration

SonarQube integration is reserved in the YAML pipeline.

The SonarQube server and service connection have not been configured. Actual SonarQube analysis is therefore not executed.

It remains a planned future integration for static code analysis and quality reporting.

## 6. Trivy Security Scan Results

### 6.1 Source Code Scan

| Target | Vulnerabilities | Misconfigurations |
|---|---:|---:|
| Go backend dependencies | 20 | - |
| Node.js frontend dependencies | 17 | - |
| Backend Dockerfile | - | 1 |
| Frontend Dockerfile | - | 1 |

### 6.2 Frontend Docker Image

- Image: `goal-tracker-frontend`
- Base OS reported: Debian 11.6
- HIGH vulnerabilities: 25
- CRITICAL vulnerabilities: 0

### 6.3 Backend Docker Image

- Image: `goal-tracker-backend`
- HIGH vulnerabilities: 49
- CRITICAL vulnerabilities: 1

### 6.4 Security Scan Configuration

Trivy is configured to report HIGH and CRITICAL findings.

The `--exit-code 0` option means security findings do not currently fail the pipeline.

This is a reporting-only configuration, not an enforced security gate.

The reported vulnerabilities remain a remediation item. The backend CRITICAL finding must be investigated before treating the image as production-ready.

## 7. ACR Image Verification

Registry:

`portfolioaksacr2026.azurecr.io`

Historical CI image tags:

| Repository | CI image tag | Previous image tag |
|---|---|---|
| `goal-tracker-frontend` | `7` | `v1.0` |
| `goal-tracker-backend` | `7` | `v1.0` |

The CI image tag uses the Azure DevOps variable:

`$(Build.BuildId)`

### Verification commands

```powershell
az acr repository show-tags --name portfolioaksacr2026 --repository goal-tracker-frontend --output table

az acr repository show-tags --name portfolioaksacr2026 --repository goal-tracker-backend --output table
```

Both repositories were verified in ACR.

## 8. Application CI Validation Outcome

| Validation | Result |
|---|---|
| Frontend dependency installation | Successful |
| Frontend JavaScript syntax validation | Successful |
| Backend dependency download | Successful |
| Go test command execution | Successful |
| Go vet | Successful |
| Backend compilation | Successful |
| Trivy source scan | Executed |
| Frontend Docker image build | Successful |
| Backend Docker image build | Successful |
| Frontend image security scan | Successful |
| Backend image security scan | Successful |
| Azure authentication | Successful |
| ACR image push | Successful |
| Azure DevOps pipeline | Successful |

A successful scan execution means the scan completed; it does not mean the images were vulnerability-free.

## 9. Known Limitations and Improvements

1. Frontend unit tests are not configured in the application.
2. No comprehensive backend test suite is currently configured.
3. SonarQube analysis is not yet enabled.
4. Trivy is currently configured in reporting-only mode.
5. HIGH and CRITICAL vulnerability remediation is pending.
6. The backend CRITICAL finding must be investigated.
7. Future improvement: introduce an appropriate security gate after vulnerability remediation.
8. Future improvement: add automated application tests and code coverage reporting.

## 10. Troubleshooting and Lessons Learned

The following implementation considerations are important when maintaining this pipeline:

- Keep frontend and backend validation steps separate so failures can be identified by component.
- Use `npm ci` with the committed lock file for reproducible frontend dependency installation.
- Use Go validation commands before building Docker images.
- Authenticate to Azure through the existing WIF service connection instead of storing Azure credentials in YAML.
- Use Build ID tags instead of relying only on a static image tag.
- Treat successful Trivy execution separately from successful security remediation.
- Do not describe a pipeline as having a security gate when `--exit-code 0` allows findings without failing the build.

## 11. Relationship with GitOps Deployment

This document covers the Application CI implementation and initial ACR image publishing.

The subsequent CI/CD + GitOps integration extends this pipeline by:
1. Automatically updating the frontend and backend image tags in Helm values.
2. Committing and pushing the updated Helm configuration to GitHub.
3. Allowing Argo CD to detect and synchronize the Git changes.
4. Deploying the corresponding images to AKS.

Refer to:

`docs/CICD-GITOPS-INTEGRATION.md`

## 12. Interview Explanation

"I implemented an Azure DevOps Application CI pipeline for a Node.js frontend and Go backend. The pipeline validates the source, performs Go checks, builds multi-stage Docker images, scans the source and images using Trivy, and pushes versioned images to Azure Container Registry.

I used the Azure DevOps Build ID as the Docker image tag, providing traceability between the CI execution and the published images. Azure authentication is handled through Workload Identity Federation. I also captured security findings for further remediation rather than treating a successful scan as a vulnerability-free result."

## 13. Completion Summary

Application CI implementation and validation are complete.

The pipeline successfully validates the application, builds and scans its Docker images, and publishes them to ACR.

**Next related milestone:** CI/CD + GitOps integration, documented separately in `CICD-GITOPS-INTEGRATION.md`.