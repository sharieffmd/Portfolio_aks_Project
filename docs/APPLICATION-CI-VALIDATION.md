# Application CI – Validation and Evidence

## 1. Objective

Implemented an Azure DevOps Application CI pipeline to validate the Goal Tracker application, perform security scanning, build Docker images and push them to Azure Container Registry (ACR).

## 2. Pipeline Configuration

- Pipeline: Application CI pipeline
- YAML: `pipelines/application/application-ci.yml`
- Repository: `sharieffmd/Portfolio_aks_Project`
- Branch: `main`
- Agent: Microsoft-hosted Ubuntu (`ubuntu-latest`)
- Azure Service Connection: `sc-portfolio-aks-wif`
- Authentication: Workload Identity Federation

## 3. Pipeline Execution

- Build number: `20261222.1`
- Git commit: `2c8d931c`
- Result: Successful
- Execution time: Approximately 3 minutes 31 seconds

## 4. Implemented Pipeline Stages

1. Checkout application source code.
2. Install Node.js 18.
3. Install frontend dependencies using `npm ci`.
4. Validate frontend JavaScript using `node --check server.js`.
5. Install Go 1.23.
6. Download Go dependencies using `go mod download`.
7. Execute Go checks using `go test ./...` and `go vet ./...`.
8. Compile the backend using `go build`.
9. Authenticate to Azure using the existing service connection.
10. Install Trivy.
11. Scan application source code.
12. Build frontend and backend Docker images.
13. Scan both Docker images using Trivy.
14. Push images to ACR.

## 5. SonarQube Integration

SonarQube integration is reserved in the YAML pipeline.

The SonarQube server and service connection have not been configured. Actual SonarQube analysis is therefore not executed.

## 6. Trivy Security Scan Results

### Source Code Scan

| Target | Vulnerabilities | Misconfigurations |
|---|---:|---:|
| Go backend dependencies | 20 | - |
| Node.js frontend dependencies | 17 | - |
| Backend Dockerfile | - | 1 |
| Frontend Dockerfile | - | 1 |

### Frontend Docker Image

- Image: `goal-tracker-frontend`
- HIGH vulnerabilities: 25
- CRITICAL vulnerabilities: 0
- Base OS reported: Debian 11.6

### Backend Docker Image

- Image: `goal-tracker-backend`
- HIGH vulnerabilities: 49
- CRITICAL vulnerabilities: 1

### Security Scan Configuration

Trivy is configured to report HIGH and CRITICAL findings.

The `--exit-code 0` option means security findings do not currently fail the pipeline. This is a reporting-only configuration, not an enforced security gate.

The reported vulnerabilities remain a remediation item. The backend CRITICAL finding must be investigated before treating the image as production-ready.

## 7. ACR Image Verification

Registry: `portfolioaksacr2026.azurecr.io`

| Repository | CI image tag | Previous image tag |
|---|---|---|
| `goal-tracker-frontend` | `7` | `v1.0` |
| `goal-tracker-backend` | `7` | `v1.0` |

The CI image tag uses the Azure DevOps variable `$(Build.BuildId)`.

Images were verified in ACR using:

```powershell
az acr repository show-tags --name portfolioaksacr2026 --repository goal-tracker-frontend --output table

az acr repository show-tags --name portfolioaksacr2026 --repository goal-tracker-backend --output table
```

## 8. Application CI Validation Outcome

- Frontend dependency installation and syntax validation: Successful.
- Backend dependency download, Go checks and compilation: Successful.
- Trivy source scan: Executed.
- Frontend Docker image build and scan: Successful.
- Backend Docker image build and scan: Successful.
- ACR authentication and image push: Successful.
- Azure DevOps pipeline: Successful.

## 9. Known Limitations and Improvements

1. Frontend unit tests are not configured in the application.
2. No backend test files are currently configured.
3. SonarQube analysis is not yet enabled.
4. Trivy is currently configured in reporting-only mode.
5. HIGH and CRITICAL vulnerability remediation is pending, including investigation of the backend CRITICAL finding.
6. Future improvement: introduce a security gate after vulnerability remediation.

## 10. Interview Explanation

"I implemented an Azure DevOps Application CI pipeline for a Node.js frontend and Go backend. The pipeline validates the source, performs Go checks, builds multi-stage Docker images, scans the source and images using Trivy, and pushes versioned images to Azure Container Registry. I used the Azure DevOps Build ID as the Docker image tag, providing traceability between the CI execution and the published images. I also captured security findings for further remediation."