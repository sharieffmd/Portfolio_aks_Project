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

## 4. Canary Deployment – Azure AKS Gateway API

### 4.1 Objective

Implement and validate Canary deployment on Azure Kubernetes Service (AKS) using Kubernetes Gateway API.

Gradually introduce a new application version to production traffic while keeping the existing version available.

For this implementation:
- Blue frontend represents the existing version (v2).
- Green frontend represents the new version (v3).
- Gateway API distributes traffic between both frontend services.
- Initial traffic distribution: 90% Blue and 10% Green.

**Implementation approach:** Gateway and HTTPRoute resources were created and managed manually using Kubernetes manifests and `kubectl apply`. They are not managed through Helm or Argo CD.

### 4.2 Gateway API Enablement on AKS

First, verified whether Gateway API resources were available:

```powershell
kubectl get crd | Select-String gateway.networking.k8s.io
kubectl get gatewayclass
```

Gateway API CRDs were not initially available.

Enabled the AKS App Routing Istio Gateway API implementation:

```powershell
az aks approuting gateway istio enable --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev
```

Enabled Gateway API on the AKS cluster:

```powershell
az aks update --resource-group rg-portfolio-aks-dev --name aks-portfolio-dev --enable-gateway-api
```

Verified Gateway API resources:

```powershell
kubectl get gatewayclass
kubectl get crd | Select-String gateway.networking.k8s.io
```

The following GatewayClass was available and accepted:

```text
approuting-istio
Controller: istio.aks.azure.com/gateway-controller
Accepted: True
```

Verified Istio control plane:

```powershell
kubectl get pods -n aks-istio-system
```

Istio control plane Pods were running successfully.

### 4.3 Gateway Configuration

Created the directory:

```text
kubernetes/
└── gateway/
    ├── gateway.yaml
    └── canary-httproute.yaml
```

Created `kubernetes/gateway/gateway.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: goal-tracker-gateway
  namespace: goal-tracker
spec:
  gatewayClassName: approuting-istio
  listeners:
    - name: http
      port: 80
      protocol: HTTP
      allowedRoutes:
        namespaces:
          from: Same
```

Applied the Gateway:

```powershell
kubectl apply -f .\kubernetes\gateway\gateway.yaml
```

Verified:

```powershell
kubectl get gateway -n goal-tracker
```

Gateway programming status:

```text
PROGRAMMED: True
```

The Gateway received the following public IP:

```text
20.235.193.141
```

The AKS Gateway implementation provisioned an Envoy LoadBalancer Service.

Verified:

```powershell
kubectl get svc -n goal-tracker
```

The Gateway Service was available with external IP `20.235.193.141`.

### 4.4 HTTPRoute Configuration – Canary Traffic Split

Created `kubernetes/gateway/canary-httproute.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: goal-tracker-canary
  namespace: goal-tracker
spec:
  parentRefs:
    - name: goal-tracker-gateway
  rules:
    - backendRefs:
        - name: goal-tracker-frontend
          port: 80
          weight: 90
        - name: goal-tracker-frontend-green
          port: 3000
          weight: 10
```

Applied the HTTPRoute:

```powershell
kubectl apply -f .\kubernetes\gateway\canary-httproute.yaml
```

Verified:

```powershell
kubectl get httproute -n goal-tracker
kubectl describe httproute goal-tracker-canary -n goal-tracker
```

Observed conditions:

```text
Accepted: True
Message: Route was valid

ResolvedRefs: True
Message: All references resolved
```

### 4.5 Traffic Routing Architecture

The Canary implementation uses the existing Blue and Green frontend services.

| Component | Service | Port | Application |
|---|---|---:|---|
| Blue | goal-tracker-frontend | 80 | v2 |
| Green | goal-tracker-frontend-green | 3000 | v3 |

The HTTPRoute distributes incoming traffic as follows:

| Environment | Traffic weight |
|---|---:|
| Blue – Existing version | 90% |
| Green – Canary version | 10% |

Traffic flow:

```text
Client
  |
  v
Gateway API – Public IP 20.235.193.141
  |
  v
Istio / Envoy Gateway
  |
  v
HTTPRoute – Canary Traffic Distribution
  |
  +-----------------------+
  |                       |
  v                       v
Blue Service          Green Service
90% traffic           10% traffic
  |                       |
  v                       v
Blue Frontend          Green Frontend
Demo v2                Demo v3
```

Both frontend environments continue using the shared backend and PostgreSQL database.

### 4.6 Canary Traffic Validation

Gateway API public endpoint:

```text
http://20.235.193.141
```

Executed 100 HTTP requests using PowerShell:

```powershell
$results = 1..100 | ForEach-Object { (Invoke-WebRequest -Uri "http://20.235.193.141" -UseBasicParsing).Content }; [PSCustomObject]@{Blue=($results | Select-String -Pattern "Demo v2" -AllMatches | Measure-Object).Count; Green=($results | Select-String -Pattern "Demo v3" -AllMatches | Measure-Object).Count}
```

Observed result:

```text
Blue  : 88
Green : 12
```

**Interpretation:**

The test demonstrated traffic reaching both application versions, with an observed distribution close to the configured 90/10 weights.

The observed request count is not expected to match the configured weights exactly in every sample. Gateway weights describe routing proportions, not guaranteed exact counts.

### 4.7 Comparing the Original LoadBalancer and Gateway API

Two public endpoints were available for validation.

| Endpoint | Public IP | Routing behaviour |
|---|---|---|
| Original LoadBalancer Service | `4.187.136.202` | Blue only |
| Gateway API | `20.235.193.141` | Blue/Green weighted routing |

Original LoadBalancer:

```text
http://4.187.136.202
```

This endpoint continued selecting Blue frontend Pods through the existing Kubernetes Service selector.

Gateway API:

```text
http://20.235.193.141
```

This endpoint distributed requests between Blue and Green using HTTPRoute weights.

Both endpoints were intentionally retained to demonstrate the difference between traditional Service-based traffic routing and Gateway API traffic management.

### 4.8 Canary Rollback Strategy

If the Green application starts showing errors or unacceptable latency, production traffic can be shifted back to Blue by changing the HTTPRoute weights.

For example:

```yaml
backendRefs:
  - name: goal-tracker-frontend
    port: 80
    weight: 100
  - name: goal-tracker-frontend-green
    port: 3000
    weight: 0
```

Apply the updated manifest:

```powershell
kubectl apply -f .\kubernetes\gateway\canary-httproute.yaml
```

Verify the route:

```powershell
kubectl describe httproute goal-tracker-canary -n goal-tracker
```

This changes traffic distribution without requiring a new image build.

**Important distinction:**

- Canary traffic rollback changes which application version receives traffic.
- Application rollback changes the deployed image version itself.

The two operations solve related but different problems.

### 4.9 Final Implementation Status

| Item | Status |
|---|---|
| AKS Gateway API enablement | Completed |
| App Routing Istio implementation | Enabled |
| Gateway API CRDs | Available |
| GatewayClass | Accepted |
| Gateway creation | Programmed |
| Gateway public IP | Available |
| HTTPRoute creation | Completed |
| Blue/Green backend references | Resolved |
| 90/10 Canary weights | Configured |
| 100-request traffic test | Passed |
| Blue and Green responses | Verified |
| Manual rollback configuration | Documented |

### 4.10 Important Learning

- Gateway API provides a Kubernetes-native way to manage traffic routing.
- Gateway defines the entry point and listeners.
- HTTPRoute defines how incoming requests are routed to backend services.
- Backend weights allow gradual traffic distribution between application versions.
- Canary deployments reduce release risk by exposing a new version to a smaller portion of production traffic.
- Traffic distribution should be monitored using application errors, response latency, resource utilization and business metrics.
- A traffic-weight rollback does not require rebuilding application images.

### 4.11 Interview Explanation

"In our AKS project, I implemented Canary deployment using Azure AKS Gateway API with the managed App Routing Istio implementation.

I created a Gateway and an HTTPRoute. The HTTPRoute referenced our existing Blue and Green frontend services and configured a 90/10 traffic split.

Blue continued serving the existing v2 application, while Green served the new v3 version.

I validated the implementation by sending 100 HTTP requests to the Gateway public IP. We observed 88 responses from Blue and 12 from Green, which was close to the configured traffic distribution.

I also verified that the original LoadBalancer continued serving Blue independently.

For rollback, we can update the HTTPRoute weights to 100% Blue and 0% Green, restoring traffic to the existing version without rebuilding the application."

### Evidence to Retain

- AKS Gateway API enablement command and output.
- GatewayClass Accepted status.
- Istio control plane Pod status.
- Gateway manifest and Programmed status.
- HTTPRoute manifest and Accepted/ResolvedRefs conditions.
- Gateway public IP and Envoy LoadBalancer Service.
- PowerShell 100-request traffic distribution result.
- Screenshots of Blue and Green application versions.
- Original LoadBalancer versus Gateway endpoint comparison.

---

**Milestone 2 – Advanced Kubernetes Deployment Strategies: Completed**

Implemented and validated:

1. Rolling Update
2. GitOps-based Rollback
3. Blue-Green Deployment
4. Canary Deployment using Gateway API