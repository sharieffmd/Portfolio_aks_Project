# 04 – ACR Image Build and Publish

## 1. Objective

This document explains how the Goal Tracker application frontend and backend Docker images are built, scanned, published to Azure Container Registry (ACR), and connected to the Helm-based GitOps deployment process.

The implementation uses:

- Azure DevOps Application CI pipeline
- Docker multi-stage builds
- Node.js 18 frontend
- Go 1.23 backend
- Distroless runtime images
- Azure Container Registry
- Trivy vulnerability scanning
- Helm charts
- GitHub repository
- Argo CD
- Azure Kubernetes Service (AKS)

## 2. Application Docker Images

Two application images are built:

| Component | Image name | Container port |
|---|---|---:|
| Frontend | goal-tracker-frontend | 3000 |
| Backend | goal-tracker-backend | 8080 |

PostgreSQL uses the official `postgres:15` image. It is configured separately through the Helm chart and is not built by the application CI pipeline.

## 3. Frontend Docker Image

Dockerfile location:

`application/goal-tracker/frontend/Dockerfile`

### Build stage

- Base image: `node:18-alpine`
- Sets working directory to `/app`.
- Copies package files.
- Installs dependencies using `npm install`.
- Copies the frontend source code.

### Production stage

- Base image: `gcr.io/distroless/nodejs:18`
- Copies only:
  - `server.js`
  - `node_modules`
  - `public` directory
- Exposes port 3000.
- Starts the application using `CMD ["server.js"]`.

### Why multi-stage builds?

The first stage prepares the application and dependencies. The second stage contains only the required runtime components and application files.

### Why Distroless?

Distroless images provide the necessary runtime components without a full operating-system userland, reducing the runtime image footprint and attack surface.

## 4. Backend Docker Image

Dockerfile location:

`application/goal-tracker/backend/Dockerfile`

### Builder stage

- Base image: `golang:1.23-alpine`
- Sets working directory to `/app`.
- Copies `go.mod` and `go.sum`.
- Downloads Go dependencies.
- Copies `main.go`.
- Compiles the application into `backend-app`.

Build command:

`CGO_ENABLED=0 go build -o backend-app`

CGO is disabled to produce a statically linked Go executable in this build configuration.

### Production stage

- Base image: `gcr.io/distroless/static-debian12`
- Copies the compiled `backend-app` binary from the builder stage.
- Exposes port 8080.
- Starts the application using `CMD ["./backend-app"]`.

### Why use a separate runtime stage?

The final image contains the compiled executable rather than the complete Go compiler and build environment.

## 5. Frontend and Backend Image Comparison

| Feature | Frontend | Backend |
|---|---|---|
| Builder | Node 18 Alpine | Go 1.23 Alpine |
| Runtime | Distroless Node.js 18 | Distroless Static Debian 12 |
| Runtime content | JavaScript and dependencies | Compiled binary |
| Container port | 3000 | 8080 |
| Build method | npm install in Dockerfile | go build |
| Runtime command | server.js | backend-app |

Note: The CI pipeline runs `npm ci` for frontend validation, while the frontend Dockerfile uses `npm install` during image construction.

## 6. Azure DevOps Application CI Pipeline

Pipeline file:

`pipelines/application/application-ci.yml`

### Pipeline triggers

The pipeline runs for changes to:

- `application/goal-tracker/**`
- `pipelines/application/application-ci.yml`

The trigger applies to the `main` branch. The YAML also defines a pull-request trigger targeting `main` for these paths.

### Pipeline agent

`ubuntu-latest`

### Stage 1 – Frontend validation

- Installs Node.js 18.
- Changes to the frontend directory.
- Runs `npm ci`.
- Runs `node --check server.js`.

### Stage 2 – Backend validation and build

- Installs Go 1.23.
- Downloads Go modules.
- Runs `go test ./...`.
- Runs `go vet ./...`.
- Builds the backend executable.

Note: The existing Go test command succeeds, but this should not be interpreted as proof of comprehensive application test coverage.

### Stage 3 – SonarQube integration

SonarQube steps are currently placeholders.

No SonarQube server or service connection is configured, and actual SonarQube analysis is not running.

### Stage 4 – Azure Container Registry authentication

The pipeline uses the Azure DevOps service connection:

`sc-portfolio-aks-wif`

Authentication uses Workload Identity Federation rather than a long-lived Azure client secret.

The pipeline executes:

`az acr login --name portfolioaksacr2026`

ACR details:

| Setting | Value |
|---|---|
| Registry name | portfolioaksacr2026 |
| Login server | portfolioaksacr2026.azurecr.io |
| SKU | Basic |
| Admin account | Disabled |

### Stage 5 – Docker image tagging

The pipeline defines:

`IMAGE_TAG = $(Build.BuildId)`

This means the Azure DevOps Build ID is used as the Docker image tag.

Image naming format:

`portfolioaksacr2026.azurecr.io/goal-tracker-frontend:<BuildID>`

`portfolioaksacr2026.azurecr.io/goal-tracker-backend:<BuildID>`

Using the Build ID makes it possible to associate an image with a particular pipeline execution.

### Stage 6 – Trivy security scanning

Trivy is installed on the hosted Ubuntu agent.

Two types of scanning are performed.

**Source scanning**

Scans the application source directory:

`application/goal-tracker`

Scanners:

- Vulnerability scanning
- Secret scanning
- Misconfiguration scanning

**Docker image scanning**

Scans both generated images:

- Frontend Docker image
- Backend Docker image

Severity filter:

`HIGH,CRITICAL`

Important pipeline configuration:

`--exit-code 0`

This makes the scans report-only. Findings are displayed, but HIGH/CRITICAL findings do not fail the pipeline through Trivy's exit-code mechanism.

### Recorded scan findings

The documented initial scan results were:

| Scan target | Recorded findings |
|---|---|
| Backend go.mod | 20 vulnerabilities |
| Frontend package-lock.json | 17 vulnerabilities |
| Frontend Dockerfile | 1 misconfiguration |
| Backend Dockerfile | 1 misconfiguration |
| Frontend image tag 7 | 25 HIGH, 0 CRITICAL |
| Backend image tag 7 | 49 HIGH, 1 CRITICAL |

The initial image scan used Debian 11.6 runtime-image findings.

These are historical findings from the recorded scan, not a statement about the current vulnerability status of every image tag.

Detailed remediation remains a backlog item.

## 7. Pushing Images to ACR

After image building and scanning, the pipeline pushes both images:

`docker push "$ACR_LOGIN_SERVER/$(FRONTEND_IMAGE):$(IMAGE_TAG)"`

`docker push "$ACR_LOGIN_SERVER/$(BACKEND_IMAGE):$(IMAGE_TAG)"`

The images are stored in ACR and can subsequently be pulled by AKS.

AKS uses its kubelet identity with the AcrPull role assignment to pull images from the registry.

The ACR admin account is disabled.

## 8. Helm Image Configuration

Helm configuration:

`helm/goal-tracker/values.yaml`

### Frontend

```yaml
frontend:
  image:
    repository: portfolioaksacr2026.azurecr.io/goal-tracker-frontend
    tag: "9"
    pullPolicy: IfNotPresent
```

### Backend

```yaml
backend:
  image:
    repository: portfolioaksacr2026.azurecr.io/goal-tracker-backend
    tag: "9"
    pullPolicy: IfNotPresent
```

The recorded configuration uses image tag `9` for both application components.

PostgreSQL uses the official image:

```yaml
postgres:
  image:
    repository: postgres
    tag: "15"
```

## 9. How Helm Converts Values into Kubernetes Resources

Helm templates are located under:

`helm/goal-tracker/templates/`

The chart contains:

| Template | Kubernetes resource |
|---|---|
| frontend-deployment.yaml | Frontend Deployment |
| frontend-service.yaml | Frontend Service |
| backend-deployment.yaml | Backend Deployment |
| backend-service.yaml | Backend Service |
| postgres-statefulset.yaml | PostgreSQL StatefulSet |
| postgres-service.yaml | PostgreSQL Service |
| _helpers.tpl | Reusable Helm helper definitions |

### Frontend Deployment

- Deployment manages frontend Pods.
- Reads image repository and tag from Helm values.
- Uses container port 3000.
- Configures PORT and BACKEND_URL.
- Includes readiness and liveness HTTP probes against `/`.
- Applies configured CPU and memory resources.

### Frontend Service

- Service type: LoadBalancer.
- Service port: 80.
- Target port: 3000.
- Selects frontend Pods using application labels.

### Backend Deployment

- Deployment manages backend Pods.
- Reads image repository and tag from Helm values.
- Uses container port 8080.
- Configures database connection environment variables.
- Reads DB_PASSWORD from a Kubernetes Secret.
- Includes readiness and liveness HTTP probes against `/health`.
- Applies configured CPU and memory resources.

### Backend Service

- Service type: ClusterIP.
- Service port: 8080.
- Target port: 8080.
- Provides internal backend connectivity.

### PostgreSQL StatefulSet

- Uses PostgreSQL image `postgres:15`.
- Runs one replica.
- Uses container port 5432.
- Reads database name and username from Helm values.
- Reads database password from a Kubernetes Secret.
- Uses `pg_isready` for readiness and liveness checks.
- Creates a PersistentVolumeClaim through `volumeClaimTemplates`.
- Uses storage class `managed-csi`.
- Requests 8Gi storage.
- Mounts persistent storage at `/var/lib/postgresql/data`.

### PostgreSQL Service

- Service type: ClusterIP.
- Service port: 5432.
- Target port: 5432.
- Provides internal database connectivity.

## 10. Kubernetes Secret Integration

The backend Deployment and PostgreSQL StatefulSet both reference an existing Secret:

`goal-tracker-db`

Both read the key:

`DB_PASSWORD`

The backend receives it as the `DB_PASSWORD` environment variable.

PostgreSQL receives it as the `POSTGRES_PASSWORD` environment variable.

The Secret was verified in the `goal-tracker` namespace.

The verified key value was Base64-encoded and decoded to the current password `postgres`.

Security note:

- Base64 encoding is not encryption.
- Do not commit the actual password to Git.
- The Secret creation mechanism is not currently present in the repository.
- Secret provisioning and stronger secret-management practices remain documentation and security improvements.

## 11. Automated Helm Image Tag Update

After pushing images to ACR, the CI pipeline updates:

`helm/goal-tracker/values.yaml`

The pipeline uses Python regular expressions to update the `tag` field under both:

- `frontend.image`
- `backend.image`

The tag is taken from the current `IMAGE_TAG` environment variable.

The pipeline then:

1. Configures Git commit identity.
2. Stages `helm/goal-tracker/values.yaml`.
3. Checks whether there are changes.
4. Commits the updated image tags.
5. Authenticates to GitHub using the `GH_TOKEN` secret.
6. Pushes the commit to the `main` branch.

GitHub authentication uses the Azure DevOps variable group:

`vg-portfolio-github`

The token is stored as a secret variable and is not included in the repository.

## 12. CI-to-GitOps Deployment Flow

```text
Developer pushes application changes
              |
              v
        GitHub Repository
              |
              v
     Azure DevOps CI Pipeline
              |
       +------+------+
       |             |
       v             v
 Frontend         Backend
 validation       validation
       |             |
       +------+------+
              |
              v
       Trivy Source Scan
              |
              v
       Docker Image Build
              |
              v
       Trivy Image Scan
              |
              v
       Push Images to ACR
              |
              v
     Update Helm values.yaml
              |
              v
      Commit and Push to GitHub
              |
              v
            Argo CD
              |
              v
        Helm Chart Sync
              |
              v
             AKS
              |
              v
       Updated Application
```

CI builds and publishes images and updates the desired image tags in Git.

Argo CD monitors the configured Git repository and Helm chart path. When it detects the Git change, it reconciles the Kubernetes application with the desired configuration.

This separates CI responsibilities from CD deployment responsibilities.

## 13. Validation Evidence

The successful application CI run recorded in the project:

| Item | Recorded value |
|---|---|
| Build number | 20261222.1 |
| Build ID | 7 |
| Commit | 2c8d931c |
| Duration | Approximately 3 minutes 31 seconds |

The later successful integration validation confirmed:

- Frontend and backend images were available in ACR.
- Helm image tags were updated to `9`.
- The CI pipeline committed and pushed the Helm values update.
- Argo CD reported the application as Synced and Healthy.
- Frontend and backend Deployments were running image tag `9`.

This was live validation performed before AKS was intentionally stopped for cost control.

Current AKS stopped status should not be confused with a deployment failure.

## 14. Implementation Observations and Follow-up Items

1. Trivy scans are currently report-only because `--exit-code 0` is used.
2. SonarQube is not configured or executing analysis.
3. The frontend Dockerfile uses `npm install`, while CI validation uses `npm ci`.
4. The frontend Service template currently hardcodes port 80, although `values.yaml` contains a service port value of 3000.
5. The PostgreSQL StatefulSet currently hardcodes one replica.
6. The Kubernetes Secret is referenced by the chart, but its creation process is not included in the repository.
7. Detailed vulnerability remediation remains a backlog item.
8. The PostgreSQL PVC must be protected from accidental deletion.

These observations should be addressed in the relevant future security, resilience and documentation milestones.

## 15. Summary

The application CI pipeline automates frontend and backend validation, Docker image creation, Trivy scanning, ACR publishing and Helm image-tag updates.

The GitOps deployment process then uses the updated Helm configuration in GitHub to synchronize the application through Argo CD into AKS.

This completes the application image build and publish integration with the Helm and GitOps deployment workflow.