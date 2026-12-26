# Milestone 2 – Advanced Kubernetes Deployment Strategies

## 1. Rolling Update Deployment

### Objective

Implement and validate Kubernetes RollingUpdate using Helm and Argo CD, allowing a new application version to be deployed while maintaining application availability.

### 2. Initial configuration

The frontend Deployment initially did not explicitly define a deployment strategy.

Kubernetes therefore used its default RollingUpdate strategy:

```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 25%
    maxUnavailable: 25%
```

Live configuration was verified using:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.strategy}"
```

### 3. Implementation

Updated `helm/goal-tracker/values.yaml`:

```yaml
frontend:
  enabled: true
  replicaCount: 1
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
```

Updated `helm/goal-tracker/templates/frontend-deployment.yaml`:

```yaml
spec:
  replicas: {{ .Values.frontend.replicaCount }}
  strategy:
    type: {{ .Values.frontend.strategy.type }}
    rollingUpdate:
      maxSurge: {{ .Values.frontend.strategy.rollingUpdate.maxSurge }}
      maxUnavailable: {{ .Values.frontend.strategy.rollingUpdate.maxUnavailable }}
```

**Configuration explanation**

- `type: RollingUpdate` – gradually replaces old Pods with new Pods.
- `maxSurge: 1` – permits one additional Pod above the desired replica count during rollout.
- `maxUnavailable: 0` – prevents the Deployment controller from intentionally reducing the number of available replicas during the rollout.

With one desired replica, the Deployment can temporarily run two Pods.

### 4. Helm validation

Command:

```powershell
helm template goal-tracker .\helm\goal-tracker
```

Verified rendered configuration:

```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1
    maxUnavailable: 0
```

Result: Helm rendering successful.

### 5. GitOps deployment

The Helm configuration changes were committed and pushed to GitHub.

Argo CD verification:

```powershell
kubectl get application goal-tracker -n argocd
```

Observed result:

```text
NAME           SYNC STATUS   HEALTH STATUS
goal-tracker   Synced        Healthy
```

Live AKS configuration:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.strategy}"
```

Observed result:

```json
{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0},"type":"RollingUpdate"}
```

### 6. Actual application version rollout

To demonstrate an actual version change, the frontend application was updated with a visible deployment version indicator.

Frontend version indicator:

```html
<p>Deployment Version: RollingUpdate Demo v3</p>
```

Footer branding was also updated to:

```html
Made with ❤️ by Sharieff
```

Application commit:

`b8a4ed9` – Update frontend branding and version for rolling update test.

The existing Azure DevOps Application CI pipeline was triggered.

Pipeline result: Succeeded.

New images published to ACR:

- Frontend: `portfolioaksacr2026.azurecr.io/goal-tracker-frontend:11`
- Backend: `portfolioaksacr2026.azurecr.io/goal-tracker-backend:11`

The pipeline automatically updated both image tags in Helm values and pushed the changes to GitHub.

CI-generated Git commit:

`8123cf7`

### 7. Argo CD and AKS verification

Argo CD:

```powershell
kubectl get application goal-tracker -n argocd
```

Result: Synced and Healthy.

Frontend image:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.template.spec.containers[0].image}"
```

Result:

```text
portfolioaksacr2026.azurecr.io/goal-tracker-frontend:11
```

Deployment status:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o wide
```

Observed:

```text
READY   UP-TO-DATE   AVAILABLE
1/1     1            1
```

ReplicaSet verification:

```powershell
kubectl get replicasets -n goal-tracker -l app=goal-tracker-frontend
```

The new ReplicaSet had one desired, current and ready replica. Previous ReplicaSets remained available with zero replicas.

Pod verification:

```powershell
kubectl get pods -n goal-tracker -l app=goal-tracker-frontend -o wide
```

Observed:

```text
READY   STATUS    RESTARTS
1/1     Running   0
```

Rollout verification:

```powershell
kubectl rollout status deployment/goal-tracker-frontend -n goal-tracker
```

Result:

```text
deployment "goal-tracker-frontend" successfully rolled out
```

### 8. Application availability testing

Frontend Service:

```powershell
kubectl get svc goal-tracker-frontend -n goal-tracker
```

Observed:

- Service type: LoadBalancer
- External IP: `4.187.136.202`
- Port: 80

Baseline HTTP test:

```powershell
Invoke-WebRequest -Uri "http://4.187.136.202" -UseBasicParsing
```

Result:

```text
StatusCode        : 200
StatusDescription : OK
```

Continuous HTTP monitoring was performed using PowerShell for five minutes per run.

Primary monitoring result – Run 2:

```text
Successful requests: 257
Failed requests: 0
```

This monitoring run was initiated when the CI build was triggered, with the intention of monitoring availability during the release.

An additional monitoring run recorded:

```text
Successful requests: 261
Failed requests: 0
```

**Interpretation:** The primary monitoring run recorded zero failed HTTP requests during its five-minute window. This supports our zero-downtime demonstration. Exact timestamps were not recorded, so precise overlap with the Kubernetes Pod replacement cannot be independently established.

### 9. Final implementation status

| Item | Status |
|---|---|
| Explicit RollingUpdate strategy | Completed |
| Configurable Helm values | Completed |
| Helm rendering validation | Passed |
| GitOps synchronization | Passed |
| New frontend image deployment | Passed |
| ReplicaSet verification | Passed |
| Pod readiness verification | Passed |
| Rollout status verification | Passed |
| HTTP availability monitoring | 257 successful, 0 failed |

### 10. Interview explanation

"I configured Kubernetes RollingUpdate through Helm, setting maxSurge to one and maxUnavailable to zero. The configuration was committed to GitHub and deployed through Argo CD. I then triggered the Azure DevOps CI pipeline to build and publish a new frontend image. Argo CD synchronized the updated Helm image tag, and Kubernetes created a new ReplicaSet and successfully rolled out the application. During our five-minute HTTP monitoring test, we recorded 257 successful requests with zero failures."

### Evidence still to retain

- Azure DevOps successful Application CI run.
- ACR image tag 11.
- GitHub Helm values update.
- Argo CD Synced/Healthy output.
- Deployment and ReplicaSet outputs.
- PowerShell availability test results.
- Final frontend screenshot showing RollingUpdate Demo v3 and Sharieff branding.

---

**Next strategy:** Rollback – demonstrate how to recover from an unsuccessful application release while keeping Argo CD as the GitOps deployment manager.


Completed.

# Milestone 2 – Advanced Kubernetes Deployment Strategies

## 1. Rolling Update Deployment

### Objective

Implement and validate Kubernetes RollingUpdate using Helm and Argo CD, allowing a new application version to be deployed while maintaining application availability.

### Initial Configuration

The frontend Deployment initially did not explicitly define a deployment strategy.

Kubernetes therefore used its default RollingUpdate strategy:

```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 25%
    maxUnavailable: 25%
```

Live configuration was verified using:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.strategy}"
```

### Implementation

Updated `helm/goal-tracker/values.yaml`:

```yaml
frontend:
  enabled: true
  replicaCount: 1
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
```

Updated `helm/goal-tracker/templates/frontend-deployment.yaml`:

```yaml
spec:
  replicas: {{ .Values.frontend.replicaCount }}
  strategy:
    type: {{ .Values.frontend.strategy.type }}
    rollingUpdate:
      maxSurge: {{ .Values.frontend.strategy.rollingUpdate.maxSurge }}
      maxUnavailable: {{ .Values.frontend.strategy.rollingUpdate.maxUnavailable }}
```

**Configuration explanation**

- `type: RollingUpdate` – gradually replaces old Pods with new Pods.
- `maxSurge: 1` – permits one additional Pod above the desired replica count during rollout.
- `maxUnavailable: 0` – prevents the Deployment controller from intentionally reducing the number of available replicas during the rollout.

With one desired replica, the Deployment can temporarily run two Pods.

### Helm Validation

Command:

```powershell
helm template goal-tracker .\helm\goal-tracker
```

Verified rendered configuration:

```yaml
strategy:
  type: RollingUpdate
  rollingUpdate:
    maxSurge: 1
    maxUnavailable: 0
```

Result: Helm rendering successful.

### GitOps Deployment

The Helm configuration changes were committed and pushed to GitHub.

Argo CD verification:

```powershell
kubectl get application goal-tracker -n argocd
```

Observed result:

```text
NAME           SYNC STATUS   HEALTH STATUS
goal-tracker   Synced        Healthy
```

Live AKS configuration:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.strategy}"
```

Observed result:

```json
{"rollingUpdate":{"maxSurge":1,"maxUnavailable":0},"type":"RollingUpdate"}
```

### Actual Application Version Rollout

To demonstrate an actual version change, the frontend application was updated with a visible deployment version indicator.

Frontend version indicator:

```html
<p>Deployment Version: RollingUpdate Demo v3</p>
```

Footer branding was also updated to:

```html
Made with ❤️ by Sharieff
```

Application commit:

`b8a4ed9` – Update frontend branding and version for rolling update test.

The existing Azure DevOps Application CI pipeline was triggered.

Pipeline result: Succeeded.

New images published to ACR:

- Frontend: `portfolioaksacr2026.azurecr.io/goal-tracker-frontend:11`
- Backend: `portfolioaksacr2026.azurecr.io/goal-tracker-backend:11`

The pipeline automatically updated both image tags in Helm values and pushed the changes to GitHub.

CI-generated Git commit:

`8123cf7`

### Argo CD and AKS Verification

Argo CD:

```powershell
kubectl get application goal-tracker -n argocd
```

Result: Synced and Healthy.

Frontend image:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o jsonpath="{.spec.template.spec.containers[0].image}"
```

Result:

```text
portfolioaksacr2026.azurecr.io/goal-tracker-frontend:11
```

Deployment status:

```powershell
kubectl get deployment goal-tracker-frontend -n goal-tracker -o wide
```

Observed:

```text
READY   UP-TO-DATE   AVAILABLE
1/1     1            1
```

ReplicaSet verification:

```powershell
kubectl get replicasets -n goal-tracker -l app=goal-tracker-frontend
```

The new ReplicaSet had one desired, current and ready replica. Previous ReplicaSets remained available with zero replicas.

Pod verification:

```powershell
kubectl get pods -n goal-tracker -l app=goal-tracker-frontend -o wide
```

Observed:

```text
READY   STATUS    RESTARTS
1/1     Running   0
```

Rollout verification:

```powershell
kubectl rollout status deployment/goal-tracker-frontend -n goal-tracker
```

Result:

```text
deployment "goal-tracker-frontend" successfully rolled out
```

### Application Availability Testing

Frontend Service:

```powershell
kubectl get svc goal-tracker-frontend -n goal-tracker
```

Observed:

- Service type: LoadBalancer
- External IP: `4.187.136.202`
- Port: 80

Baseline HTTP test:

```powershell
Invoke-WebRequest -Uri "http://4.187.136.202" -UseBasicParsing
```

Result:

```text
StatusCode        : 200
StatusDescription : OK
```

Continuous HTTP monitoring was performed using PowerShell for five minutes per run.

Primary monitoring result – Run 2:

```text
Successful requests: 257
Failed requests: 0
```

An additional monitoring run recorded:

```text
Successful requests: 261
Failed requests: 0
```

**Interpretation:** The primary monitoring run recorded zero failed HTTP requests during its five-minute window. This supports our availability demonstration. Exact timestamps were not recorded, so precise overlap with Kubernetes Pod replacement cannot be independently established.

### Final Implementation Status

| Item | Status |
|---|---|
| Explicit RollingUpdate strategy | Completed |
| Configurable Helm values | Completed |
| Helm rendering validation | Passed |
| GitOps synchronization | Passed |
| New frontend image deployment | Passed |
| ReplicaSet verification | Passed |
| Pod readiness verification | Passed |
| Rollout status verification | Passed |
| HTTP availability monitoring | 257 successful, 0 failed |

### Interview Explanation

"I configured Kubernetes RollingUpdate through Helm, setting maxSurge to one and maxUnavailable to zero. The configuration was committed to GitHub and deployed through Argo CD. I then triggered the Azure DevOps CI pipeline to build and publish a new frontend image. Argo CD synchronized the updated Helm image tag, and Kubernetes created a new ReplicaSet and successfully rolled out the application. During our five-minute HTTP monitoring test, we recorded 257 successful requests with zero failures."

---

## 2. Rollback Strategy – GitOps-Based Rollback

### Objective

Demonstrate how to roll back an application to a previously working version using Git and Argo CD.

### Implementation

- Previous frontend image: tag 10.
- Current frontend image: tag 11.
- Updated the frontend image tag in `helm/goal-tracker/values.yaml` from 11 to 10.
- Backend remained at tag 11.
- PostgreSQL remained at tag 15.
- Committed the change as `a486bab`.
- Pushed the commit to GitHub `main`.

### Verification

- Argo CD: Synced.
- Argo CD Health: Healthy.
- Live frontend image: tag 10.
- Kubernetes rollout: Successfully rolled out.
- Application HTTP response: 200 OK.
- Application version: RollingUpdate Demo v2.

### Important Learning

In a GitOps-managed environment, rollback can be performed by reverting the desired configuration in Git.

Argo CD detects the Git change and reconciles the Kubernetes resources automatically.

Git remains the source of truth.

### Rollback Commands

```powershell
kubectl rollout history deployment/goal-tracker-frontend -n goal-tracker

kubectl rollout history deployment/goal-tracker-frontend -n goal-tracker --revision=3

kubectl rollout status deployment/goal-tracker-frontend -n goal-tracker

kubectl get application goal-tracker -n argocd
```

### Result

Successfully restored the previous frontend version through GitOps without manually changing the live Deployment.

---

## 3. Blue-Green Deployment Strategy

### Objective

Implement Blue-Green deployment on Azure Kubernetes Service (AKS) using Helm and Argo CD.

Maintain two separate frontend environments simultaneously and switch production traffic between them through a Kubernetes Service selector.

The objective is to deploy and test a new application version without immediately replacing the existing production version, while retaining the ability to switch traffic back if required.

### 3.1 Architecture and Design

The Blue-Green strategy uses two independent frontend Deployments:

| Environment | Kubernetes Deployment | Frontend Image | Application Version |
|---|---|---|---|
| Blue | `goal-tracker-frontend` | Tag 10 | RollingUpdate Demo v2 |
| Green | `goal-tracker-frontend-green` | Tag 11 | RollingUpdate Demo v3 |

Both environments run simultaneously.

**Shared components:**

- Backend Deployment: `goal-tracker-backend`, image tag 11.
- PostgreSQL: image tag 15.
- Existing PostgreSQL database and PVC.
- Existing public LoadBalancer Service: `goal-tracker-frontend`.

Both frontend environments communicate with the same backend and database. We did not create a separate database for Green.

### 3.2 Traffic Routing Design

The existing public Kubernetes Service is:

`goal-tracker-frontend`

Service configuration:

- Type: LoadBalancer.
- Public IP: `4.187.136.202`.
- Port: 80.
- Target port: 3000.

The Service uses a selector to identify which frontend Pods receive production traffic.

**Blue Deployment Pod label:**

```yaml
app: goal-tracker-frontend
```

**Green Deployment Pod label:**

```yaml
app: goal-tracker-frontend-green
```

Initially, the public Service selected Blue:

```yaml
selector:
  app: goal-tracker-frontend
```

After switching to Green, the selector became:

```yaml
selector:
  app: goal-tracker-frontend-green
```

Only Pods matching the Service selector receive traffic through this Service.

The inactive Deployment remains running but is not selected by the public Service.

### 3.3 Helm Configuration

Added the Green frontend configuration to:

`helm/goal-tracker/values.yaml`

```yaml
# Green Frontend - Blue-Green Deployment
frontendGreen:
  enabled: true
  replicaCount: 1
  image:
    repository: portfolioaksacr2026.azurecr.io/goal-tracker-frontend
    tag: "11"
    pullPolicy: IfNotPresent
  service:
    port: 3000
  env:
    PORT: "3000"
    BACKEND_URL: "http://goal-tracker-backend:8080"
  resources:
    requests:
      cpu: 100m
      memory: 128Mi
    limits:
      cpu: 500m
      memory: 256Mi
```

Created the following Helm templates:

- `helm/goal-tracker/templates/frontend-green-deployment.yaml`
- `helm/goal-tracker/templates/frontend-green-service.yaml`

The Green Deployment uses its own Pod label and image tag.

The Green Service is an internal ClusterIP Service, allowing Green to be tested without directing public traffic to it.

### 3.4 Configurable Traffic Switching

Added `activeColor` under the existing frontend configuration in:

`helm/goal-tracker/values.yaml`

```yaml
frontend:
  enabled: true
  activeColor: blue
```

Modified:

`helm/goal-tracker/templates/frontend-service.yaml`

The LoadBalancer Service selector now uses a Helm conditional:

```yaml
selector:
  app: {{ ternary "goal-tracker-frontend-green" "goal-tracker-frontend" (eq .Values.frontend.activeColor "green") }}
```

**How it works:**

| Helm value | Rendered Service selector |
|---|---|
| `activeColor: blue` | `app: goal-tracker-frontend` |
| `activeColor: green` | `app: goal-tracker-frontend-green` |

Helm translates the configured color into the corresponding Kubernetes Pod label.

Kubernetes Service then selects the matching Pods and routes traffic to them.

**Important:** Changing `activeColor` does not start, stop, or recreate either Deployment. Both Deployments remain independently managed by Kubernetes.

### 3.5 Initial Blue-Green Deployment

The Green Deployment and its internal ClusterIP Service were committed and pushed to GitHub.

Commit:

`f9fa6ac` – Add green frontend deployment for blue-green strategy.

Argo CD successfully reconciled the change.

Verified resources:

```powershell
kubectl get deployments -n goal-tracker
```

Both frontend Deployments were available:

```text
goal-tracker-frontend
goal-tracker-frontend-green
```

Green Pod verification:

```powershell
kubectl get pods -n goal-tracker -l app=goal-tracker-frontend-green
```

Observed:

```text
READY   STATUS
1/1     Running
```

Green Service:

```text
goal-tracker-frontend-green
Type: ClusterIP
Port: 3000
```

### 3.6 Green Environment Testing

Before switching production traffic, the Green environment was tested independently.

Command:

```powershell
kubectl port-forward svc/goal-tracker-frontend-green -n goal-tracker 8082:3000
```

Local test URL:

```text
http://localhost:8082
```

The Green application successfully loaded and displayed:

```text
Deployment Version: RollingUpdate Demo v3
```

The existing public endpoint continued serving Blue v2 during this test.

This confirmed that Green was available for production traffic switching without disturbing the existing Blue environment.

### 3.7 Traffic Switching Configuration

Added configurable traffic selection to the Helm chart.

Commit:

`3c2fbe1` – Add blue-green traffic switching through Helm.

Argo CD was refreshed and verified:

```powershell
kubectl get application goal-tracker -n argocd -o jsonpath="{.status.sync.status}{' | '}{.status.health.status}{' | '}{.status.sync.revision}"
```

Observed:

```text
Synced | Healthy | 3c2fbe127e83281d3b1e57d19a161fed64a6cc03
```

The live Service selector was verified:

```powershell
kubectl get service goal-tracker-frontend -n goal-tracker -o jsonpath="Type: {.spec.type}{' | '}External IP: {.status.loadBalancer.ingress[0].ip}{' | '}Selector: {.spec.selector.app}"
```

Observed:

```text
Type: LoadBalancer | External IP: 4.187.136.202 | Selector: goal-tracker-frontend
```

Blue remained active before the traffic switch.

### 3.8 Switch Production Traffic from Blue to Green

Updated the Helm value:

```yaml
frontend:
  activeColor: green
```

Helm rendering was validated:

```powershell
helm template goal-tracker .\helm\goal-tracker
```

Rendered LoadBalancer selector:

```yaml
type: LoadBalancer
selector:
  app: goal-tracker-frontend-green
```

Committed and pushed to GitHub:

`443885f` – Switch frontend traffic from blue to green.

Argo CD verification:

```powershell
kubectl get application goal-tracker -n argocd -o jsonpath="{.status.sync.status}{' | '}{.status.health.status}{' | '}{.status.sync.revision}"
```

Observed:

```text
Synced | Healthy | 443885fe875c0869630aeb3522413d3e9d00a74c
```

Live Service verification:

```powershell
kubectl get service goal-tracker-frontend -n goal-tracker -o jsonpath="Type: {.spec.type}{' | '}External IP: {.status.loadBalancer.ingress[0].ip}{' | '}Selector: {.spec.selector.app}"
```

Observed:

```text
Type: LoadBalancer | External IP: 4.187.136.202 | Selector: goal-tracker-frontend-green
```

Public application verification:

```powershell
(Invoke-WebRequest -Uri "http://4.187.136.202" -UseBasicParsing).Content
```

Observed application version:

```text
Deployment Version: RollingUpdate Demo v3
```

Result: Production traffic successfully switched from Blue to Green.

The existing public IP remained unchanged.

### 3.9 GitOps-Based Traffic Rollback – Green to Blue

After validating Green, a rollback demonstration was performed by restoring the original Blue traffic selection.

Updated:

`helm/goal-tracker/values.yaml`

Changed:

```yaml
activeColor: green
```

To:

```yaml
activeColor: blue
```

Helm rendering confirmed that the LoadBalancer Service selector returned to:

```yaml
selector:
  app: goal-tracker-frontend
```

Committed and pushed to GitHub:

`f6e41fa` – Switch frontend traffic from green back to blue.

Argo CD verification:

```powershell
kubectl get application goal-tracker -n argocd -o jsonpath="{.status.sync.status}{' | '}{.status.health.status}{' | '}{.status.sync.revision}"
```

Observed:

```text
Synced | Healthy | f6e41fa026d3c8e846dc6677ded3b804196ae649
```

Live Service verification:

```powershell
kubectl get service goal-tracker-frontend -n goal-tracker -o jsonpath="Type: {.spec.type}{' | '}External IP: {.status.loadBalancer.ingress[0].ip}{' | '}Selector: {.spec.selector.app}"
```

Observed:

```text
Type: LoadBalancer | External IP: 4.187.136.202 | Selector: goal-tracker-frontend
```

Public application verification returned the previous application version:

```text
Deployment Version: RollingUpdate Demo v2
```

Result: Production traffic successfully switched back to Blue.

Green remained deployed and running after the rollback.

### 3.10 Final Implementation Status

| Item | Status |
|---|---|
| Separate Blue frontend Deployment | Completed |
| Separate Green frontend Deployment | Completed |
| Green internal ClusterIP Service | Completed |
| Independent Green application testing | Passed |
| Configurable Helm traffic selector | Completed |
| Helm rendering validation for Blue | Passed |
| Helm rendering validation for Green | Passed |
| GitHub traffic-switch commit | Completed |
| Argo CD synchronization for Green switch | Synced / Healthy |
| Public traffic switched to Green | Passed |
| Public Green v3 verification | Passed |
| GitOps traffic rollback to Blue | Passed |
| Public Blue v2 verification | Passed |
| Public LoadBalancer IP retained | Passed |
| Both environments retained | Implemented |

### 3.11 Important Learning

Blue-Green deployment maintains two separate application environments simultaneously.

- Blue represents the existing production version.
- Green represents the new application version.
- Both environments run independently.
- Green can be tested using its internal Service before production traffic is switched.
- A Kubernetes Service selector determines which environment receives public traffic.
- Helm values control the selector configuration.
- Argo CD applies the Git-defined desired state to AKS.

**Difference between Rolling Update rollback and Blue-Green rollback:**

In the earlier GitOps rollback demonstration, we changed the frontend image tag from 11 back to 10 within the existing Deployment configuration.

In Blue-Green deployment, both frontend versions remain deployed simultaneously. We change the public Service selector to switch traffic between the two existing environments.

No image rebuild is required for the Blue-Green traffic rollback.

### 3.12 Interview Explanation

"In our AKS project, I implemented Blue-Green deployment using two separate frontend Deployments managed through Helm. Blue was running frontend image tag 10, while Green was running image tag 11.

I created a separate ClusterIP Service for Green and tested the new version internally before switching production traffic.

I then introduced a configurable activeColor Helm value that controlled the public LoadBalancer Service selector. By changing the value from Blue to Green in Git, Argo CD detected the change and updated the Kubernetes Service selector.

We verified that the existing public IP served the Green v3 application. I also demonstrated rollback by changing the value back to Blue through GitOps. The public endpoint then returned the previous v2 application, while Green remained deployed.

This demonstrated controlled production traffic switching and rollback without rebuilding the application images or deleting the inactive environment."

### 3.13 Evidence to Retain

- Blue and Green Deployment outputs.
- Green Pod and ClusterIP Service outputs.
- Green application screenshot through localhost port-forward.
- Helm rendering output for Blue and Green selectors.
- GitHub commit `3c2fbe1`.
- GitHub commit `443885f`.
- Argo CD Synced/Healthy output for Green traffic switch.
- Live Service selector showing Green.
- Public application screenshot showing RollingUpdate Demo v3.
- GitHub commit `f6e41fa`.
- Argo CD Synced/Healthy output for rollback.
- Live Service selector showing Blue.
- Public application screenshot showing RollingUpdate Demo v2.

---

**Next strategy:** Canary Deployment – gradually introduce a new application version to production traffic while monitoring its behaviour before completing the rollout.