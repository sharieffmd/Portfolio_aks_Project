# 05 – Helm and AKS Deployment

## 1. Objective

This document explains how the Goal Tracker application is deployed to Azure Kubernetes Service (AKS) using Helm and Argo CD.

It covers:

- Helm chart structure and configuration.
- Kubernetes resource templates.
- Argo CD Application configuration.
- GitHub integration.
- Automated synchronization and self-healing.
- ACR image pulling.
- Application deployment architecture.
- PostgreSQL persistent storage.
- Kubernetes Secret integration.
- Git-driven scaling.
- Deployment validation evidence.

## 2. Deployment Architecture

The project uses the following deployment flow:

```text
             Developer
                 |
                 v
          GitHub Repository
                 |
                 v
          Azure DevOps CI
                 |
                 v
       Azure Container Registry
                 |
                 v
        Updated Helm values.yaml
                 |
                 v
          GitHub Main Branch
                 |
                 v
              Argo CD
                 |
                 v
           Helm Rendering
                 |
                 v
                AKS
                 |
       +---------+---------+
       |         |         |
       v         v         v
    Frontend  Backend  PostgreSQL
       |         |         |
       +---------+---------+
                 |
                 v
         Persistent Storage
```

Azure DevOps builds and publishes application images. Argo CD monitors the Git repository and synchronizes the desired Kubernetes configuration into AKS.

## 3. Helm Chart Structure

Chart location:

`helm/goal-tracker/`

Directory structure:

```text
helm/
└── goal-tracker/
    ├── Chart.yaml
    ├── values.yaml
    └── templates/
        ├── _helpers.tpl
        ├── frontend-deployment.yaml
        ├── frontend-service.yaml
        ├── backend-deployment.yaml
        ├── backend-service.yaml
        ├── postgres-statefulset.yaml
        └── postgres-service.yaml
```

### Chart.yaml

```yaml
apiVersion: v2
name: goal-tracker
description: Helm chart for the Goal Tracker application on Azure Kubernetes Service
type: application
version: 0.1.0
appVersion: "v1.0"
```

Explanation:

| Field | Purpose |
|---|---|
| apiVersion | Helm chart format |
| name | Chart name |
| description | Chart description |
| type | Application chart |
| version | Helm chart version |
| appVersion | Application version represented by the chart |

Chart version and application version are different.

The chart version changes when chart templates or configuration change. The application version identifies the application version represented by the chart.

The actual frontend and backend Docker image tags are controlled through `values.yaml`.

## 4. values.yaml – Application Configuration

The `values.yaml` file contains configurable values consumed by Helm templates.

### Frontend configuration

| Setting | Value |
|---|---|
| Enabled | true |
| Replicas | 1 |
| Image | portfolioaksacr2026.azurecr.io/goal-tracker-frontend |
| Image tag | 9 |
| Pull policy | IfNotPresent |
| Service type | LoadBalancer |
| Service port configured in values | 3000 |
| Target port configured in values | 3000 |
| Container port | 3000 |
| CPU request | 100m |
| CPU limit | 500m |
| Memory request | 128Mi |
| Memory limit | 256Mi |

Frontend environment variables:

- PORT=3000
- BACKEND_URL=http://goal-tracker-backend:8080

### Backend configuration

| Setting | Value |
|---|---|
| Enabled | true |
| Replicas | 1 |
| Image | portfolioaksacr2026.azurecr.io/goal-tracker-backend |
| Image tag | 9 |
| Pull policy | IfNotPresent |
| Service type | ClusterIP |
| Service port | 8080 |
| Container port | 8080 |
| CPU request | 100m |
| CPU limit | 500m |
| Memory request | 128Mi |
| Memory limit | 256Mi |

Backend environment variables:

- PORT=8080
- DB_HOST=goal-tracker-postgres
- DB_PORT=5432
- DB_NAME=goalsdb
- DB_USERNAME=postgres
- SSL=disable

The database password is retrieved from a Kubernetes Secret.

### PostgreSQL configuration

| Setting | Value |
|---|---|
| Enabled | true |
| Image | postgres:15 |
| Replicas | 1, hardcoded in StatefulSet |
| Service type | ClusterIP |
| Database | goalsdb |
| Username | postgres |
| Service port | 5432 |
| Storage class | managed-csi |
| Storage size | 8Gi |
| Persistent storage | Enabled |

## 5. Helm Template Helpers

File:

`helm/goal-tracker/templates/_helpers.tpl`

The helpers define reusable Helm functions.

| Helper | Purpose |
|---|---|
| goal-tracker.name | Generates chart name |
| goal-tracker.fullname | Generates full release name |
| goal-tracker.chart | Combines chart name and version |
| goal-tracker.labels | Generates common labels |
| goal-tracker.selectorLabels | Generates selector labels |
| goal-tracker.serviceAccountName | Determines ServiceAccount name |

The helper functions support reusable naming and labeling logic.

Current implementation observation:

The application resource templates use explicit resource names and labels rather than calling all these helper functions.

The ServiceAccount helper references `serviceAccount.create` and `serviceAccount.name`, but these settings were not present in the inspected `values.yaml`. A custom ServiceAccount is therefore not claimed as deployed.

## 6. Kubernetes Resource Templates

Helm uses the templates under `templates/` to generate Kubernetes manifests.

### 6.1 Frontend Deployment

File:

`templates/frontend-deployment.yaml`

Resource type:

`Deployment`

Responsibilities:

- Creates and manages frontend Pods.
- Uses the frontend image repository and tag from `values.yaml`.
- Configures container port 3000.
- Injects PORT and BACKEND_URL.
- Configures readiness and liveness probes.
- Applies CPU and memory requests and limits.

Health checks:

- Readiness endpoint: `/`
- Liveness endpoint: `/`

### 6.2 Frontend Service

File:

`templates/frontend-service.yaml`

Resource type:

`Service`

Configuration:

| Setting | Value |
|---|---|
| Type | LoadBalancer |
| Service port | 80 |
| Target port | 3000 |
| Protocol | TCP |

The frontend Service exposes the application externally through the Kubernetes LoadBalancer integration.

Traffic flow:

```text
Internet
   |
   v
Azure Load Balancer
   |
   v
Frontend Service :80
   |
   v
Frontend Pod :3000
```

Implementation observation:

The Service template currently hardcodes port 80 and target port 3000. It does not consume the service port value configured in `values.yaml`.

### 6.3 Backend Deployment

File:

`templates/backend-deployment.yaml`

Resource type:

`Deployment`

Responsibilities:

- Creates and manages backend Pods.
- Uses the backend image repository and tag from `values.yaml`.
- Configures container port 8080.
- Injects database connection variables.
- Retrieves DB_PASSWORD from a Kubernetes Secret.
- Configures readiness and liveness probes.
- Applies CPU and memory requests and limits.

Health checks:

- Readiness endpoint: `/health`
- Liveness endpoint: `/health`

### 6.4 Backend Service

File:

`templates/backend-service.yaml`

Resource type:

`Service`

Configuration:

| Setting | Value |
|---|---|
| Type | ClusterIP |
| Service port | 8080 |
| Target port | 8080 |
| Protocol | TCP |

ClusterIP provides internal communication within the Kubernetes cluster.

The frontend communicates with the backend using:

`http://goal-tracker-backend:8080`

The backend does not need a separate public LoadBalancer endpoint.

### 6.5 PostgreSQL StatefulSet

File:

`templates/postgres-statefulset.yaml`

Resource type:

`StatefulSet`

PostgreSQL is deployed using a StatefulSet rather than a Deployment because it requires stable identity and persistent storage.

Configuration:

- Image: postgres:15
- Replicas: 1
- Container port: 5432
- Database: goalsdb
- Username: postgres
- Password: retrieved from Kubernetes Secret
- Readiness and liveness checks: pg_isready

The StatefulSet manages the PostgreSQL Pod and its persistent volume claim.

Expected Pod name:

`goal-tracker-postgres-0`

### 6.6 PostgreSQL Persistent Storage

The StatefulSet uses `volumeClaimTemplates`.

Configuration:

| Setting | Value |
|---|---|
| Access mode | ReadWriteOnce |
| Storage class | managed-csi |
| Requested storage | 8Gi |
| Container mount path | /var/lib/postgresql/data |

The PVC is generated using the StatefulSet naming convention.

Previously verified PVC:

`postgres-data-goal-tracker-postgres-0`

Status: Bound

Storage: 8Gi

Storage class: managed-csi

The persistent volume allows database data to survive PostgreSQL Pod recreation, provided the underlying PVC and disk are retained.

Important: Do not casually delete the PostgreSQL PVC. It contains persistent application data.

### 6.7 PostgreSQL Service

File:

`templates/postgres-service.yaml`

Resource type:

`Service`

Configuration:

| Setting | Value |
|---|---|
| Type | ClusterIP |
| Service port | 5432 |
| Target port | 5432 |
| Protocol | TCP |

The backend connects to PostgreSQL through:

`goal-tracker-postgres:5432`

Kubernetes DNS resolves this Service name inside the cluster.

## 7. Kubernetes Secret Integration

The backend Deployment and PostgreSQL StatefulSet both reference an existing Secret:

`goal-tracker-db`

Secret key:

`DB_PASSWORD`

Backend:

- Reads the Secret key as the DB_PASSWORD environment variable.

PostgreSQL:

- Reads the same Secret key as the POSTGRES_PASSWORD environment variable.

The Secret was verified in the `goal-tracker` namespace.

The verified Base64-encoded value decoded to the current password `postgres`.

Security observations:

- Base64 encoding is not encryption.
- The password must not be committed to Git.
- The Secret creation mechanism is not present in the repository.
- Secret provisioning needs a documented and reproducible process.
- Stronger secret management and access controls remain security improvements.

## 8. Argo CD GitOps Configuration

File:

`argocd/goal-tracker-application.yaml`

Argo CD Application:

`goal-tracker`

Configuration:

| Setting | Value |
|---|---|
| Application name | goal-tracker |
| Argo CD namespace | argocd |
| Project | default |
| GitHub repository | sharieffmd/Portfolio_aks_Project |
| Branch | main |
| Helm path | helm/goal-tracker |
| Helm release name | goal-tracker |
| Destination | kubernetes.default.svc |
| Application namespace | goal-tracker |

### Source configuration

```yaml
source:
  repoURL: https://github.com/sharieffmd/Portfolio_aks_Project.git
  targetRevision: main
  path: helm/goal-tracker
  helm:
    releaseName: goal-tracker
```

Argo CD monitors the GitHub `main` branch and reads the Helm chart from the configured path.

### Destination configuration

```yaml
destination:
  server: https://kubernetes.default.svc
  namespace: goal-tracker
```

The destination is the Kubernetes cluster where Argo CD is running.

The application resources are deployed into the `goal-tracker` namespace.

## 9. Namespace Prerequisite

The Argo CD Application includes:

```yaml
syncPolicy:
  syncOptions:
    - CreateNamespace=false
```

This means Argo CD does not automatically create the destination namespace.

The `goal-tracker` namespace must already exist before application synchronization.

Repository inspection confirmed:

- No Kubernetes Namespace manifest exists.
- No namespace creation command exists in the inspected repository files.
- The namespace was previously verified to exist in AKS.

The exact original namespace creation method has not been established.

Future improvement:

Add a documented namespace provisioning step or an appropriate declarative namespace management process.

## 10. Argo CD Synchronization and Self-Heal

The previously live-verified Argo CD Application configuration included:

| Setting | Verified live configuration |
|---|---|
| Automated synchronization | Enabled |
| Self-Heal | Enabled |
| Prune | Disabled |

### Automated synchronization

When a change is committed to the monitored Git branch, Argo CD detects the desired configuration change and synchronizes it with AKS.

### Self-Heal

Self-Heal helps Argo CD restore the Git-defined configuration when a managed Kubernetes resource is changed manually.

Example:

```powershell
kubectl scale deployment goal-tracker-backend -n goal-tracker --replicas=2
```

If Git specifies one replica and Self-Heal is enabled, Argo CD can reconcile the Deployment back to one replica.

The self-heal demonstration is recorded in the existing GitOps validation outline, but detailed command output is not preserved there.

### Prune disabled

Prune controls whether Argo CD automatically deletes resources that are no longer present in the desired Git configuration.

In this project, Prune was disabled to avoid automatic deletion of persistent resources.

Prune disabled does not replace PVC protection, backups or retention policies.

## 11. Git Configuration and Live Argo CD Difference

The current Git file and original Git commit contain only:

```yaml
syncPolicy:
  syncOptions:
    - CreateNamespace=false
```

The live Argo CD Application was previously verified with:

- Automated synchronization enabled.
- Self-Heal enabled.
- Prune disabled.

These automated settings are not declared in the current Git Application manifest.

Git history shows that the Argo CD Application YAML was originally added in commit:

`e84f6b4`

The file has no subsequent recorded changes.

Therefore, the live configuration and Git configuration are not fully aligned.

The original method used to configure the live automated settings has not been established.

Recommended improvement:

Bring the Git manifest into alignment with the intended live configuration through a controlled GitOps change.

Do not assume the live settings will remain unchanged if the Application is reapplied from the current Git file.

## 12. ACR Image Pull Integration

Registry:

`portfolioaksacr2026.azurecr.io`

The AKS kubelet identity has the `AcrPull` role assignment at the ACR scope.

This allows AKS worker nodes to retrieve private application images from ACR without enabling the ACR admin account.

Application images:

- `goal-tracker-frontend`
- `goal-tracker-backend`

Previously validated application image tag:

`9`

The Helm chart references these image repositories and tags in `values.yaml`.

## 13. Complete Application Traffic Flow

```text
              Internet
                  |
                  v
       Frontend LoadBalancer Service
                  |
                  v
             Frontend Pod
              Port 3000
                  |
                  v
        Backend ClusterIP Service
              Port 8080
                  |
                  v
              Backend Pod
              Port 8080
                  |
                  v
       PostgreSQL ClusterIP Service
              Port 5432
                  |
                  v
        PostgreSQL StatefulSet
                  |
                  v
          Persistent Volume
                8Gi
```

Only the frontend is exposed through the LoadBalancer Service.

Backend and PostgreSQL use internal ClusterIP Services.

## 14. Git-Driven Scaling Validation

GitOps scaling was demonstrated by changing the backend replica count in `values.yaml`.

### Scale-up: One to Two Replicas

Commit:

`929bb07688b004f43ef1ebdd7a47c16c485f711d`

Commit message:

`Scale backend replicas to two through GitOps`

Date:

21 December 2026

File changed:

`helm/goal-tracker/values.yaml`

Change:

```diff
backend:
-  replicaCount: 1
+  replicaCount: 2
```

This demonstrates changing the desired backend replica count through Git.

### Scale-down: Two to One Replica

Commit:

`d5b683b8580b66d2d86e2c8ff91385a764b309c6`

Commit message:

`Scale backend replicas back to one through GitOps`

Date:

21 December 2026

Change:

```diff
backend:
-  replicaCount: 2
+  replicaCount: 1
```

This demonstrates returning the desired replica count to one through Git.

These commits confirm the Git configuration changes. The detailed Argo CD sync output for these individual commits is not preserved in the current evidence document.

## 15. Live Deployment Validation

The project was previously deployed and validated while AKS was running.

### Argo CD Application status

Command:

```powershell
kubectl get application goal-tracker -n argocd
```

Recorded result:

```text
NAME           SYNC STATUS   HEALTH STATUS
goal-tracker   Synced        Healthy
```

### Kubernetes Deployment verification

Command:

```powershell
kubectl get deployments -n goal-tracker -o wide
```

Recorded result:

```text
NAME                    READY   UP-TO-DATE   AVAILABLE   IMAGES
goal-tracker-backend    1/1     1            1           portfolioaksacr2026.azurecr.io/goal-tracker-backend:9
goal-tracker-frontend   1/1     1            1           portfolioaksacr2026.azurecr.io/goal-tracker-frontend:9
```

Both application Deployments were previously running successfully with image tag `9`.

### Live validation summary

| Validation | Result |
|---|---|
| Argo CD Application | Synced |
| Argo CD Health | Healthy |
| Frontend Deployment | 1/1 Ready |
| Backend Deployment | 1/1 Ready |
| Frontend image tag | 9 |
| Backend image tag | 9 |
| PostgreSQL PVC | Bound |
| PVC storage | 8Gi |
| ACR pull permission | Verified |

These are historical live-validation results. AKS is currently intentionally stopped for cost control, so they should not be interpreted as the current running state.

## 16. Helm Commands – Reference

The following commands are useful for future deployment and troubleshooting.

### Check Helm version

```powershell
helm version
```

### Validate chart structure

```powershell
helm lint ./helm/goal-tracker
```

### Render Kubernetes manifests locally

```powershell
helm template goal-tracker ./helm/goal-tracker -n goal-tracker
```

This renders the Helm templates into Kubernetes YAML without deploying them.

### Inspect generated manifests

```powershell
helm template goal-tracker ./helm/goal-tracker -n goal-tracker --debug
```

### Check Argo CD Application

```powershell
kubectl get application goal-tracker -n argocd
```

### Check deployments

```powershell
kubectl get deployments -n goal-tracker -o wide
```

### Check Pods

```powershell
kubectl get pods -n goal-tracker -o wide
```

### Check Services

```powershell
kubectl get services -n goal-tracker
```

### Check persistent volume claims

```powershell
kubectl get pvc -n goal-tracker
```

### Inspect Argo CD Application details

```powershell
kubectl describe application goal-tracker -n argocd
```

These Kubernetes commands require a running cluster and a valid kubeconfig connection. Do not start AKS just for documentation.

## 17. Implementation Gaps and Future Improvements

The following items were identified during the implementation review.

| Area | Current observation | Follow-up |
|---|---|---|
| Namespace | No namespace manifest or setup command in Git | Document provisioning |
| Argo CD sync settings | Live and Git configurations differ | Align Git manifest with intended settings |
| Kubernetes Secret | Existing Secret referenced but creation process absent | Document secure provisioning |
| Frontend Service | Port 80 hardcoded in template | Align with values configuration |
| PostgreSQL replicas | One replica hardcoded | Keep single replica unless a suitable database HA design is implemented |
| PVC protection | Prune disabled | Maintain backup and retention safeguards |
| Monitoring | Not covered by this deployment document | Address in monitoring milestone |
| Security | Secret-management improvements pending | Address in security milestone |

## 18. Summary

The Goal Tracker application uses Helm to package and configure Kubernetes resources and Argo CD to implement GitOps-based deployment into AKS.

The application consists of:

- Frontend Deployment and LoadBalancer Service.
- Backend Deployment and ClusterIP Service.
- PostgreSQL StatefulSet and ClusterIP Service.
- Persistent storage through an 8Gi PVC.
- Kubernetes Secret integration for database credentials.

Azure DevOps builds and publishes images to ACR, updates Helm image tags in GitHub, and Argo CD synchronizes the desired configuration into AKS.

Previous live validation confirmed successful synchronization and healthy frontend and backend Deployments.

Git-driven backend scale-up and scale-down changes are also preserved in Git history.

This completes the Helm and AKS deployment documentation.