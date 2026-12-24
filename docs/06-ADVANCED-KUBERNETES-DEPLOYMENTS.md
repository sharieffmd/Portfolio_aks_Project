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

## 2. Rollback Strategy – GitOps-Based Rollback

### Objective
Demonstrate how to roll back an application to a previously
working version using Git and Argo CD.

### Implementation
- Previous frontend image: tag 10
- Current frontend image: tag 11
- Updated frontend image tag in Helm values.yaml from 11 to 10.
- Backend remained at tag 11.
- PostgreSQL remained at tag 15.
- Committed the change as a486bab.
- Pushed the commit to GitHub main.

### Verification
- Argo CD: Synced
- Argo CD Health: Healthy
- Live frontend image: tag 10
- Kubernetes rollout: Successfully rolled out
- Application HTTP response: 200 OK
- Application version: RollingUpdate Demo v2

### Important Learning
In a GitOps-managed environment, rollback can be
performed by reverting the desired configuration in Git.

Argo CD detects the Git change and reconciles the
Kubernetes resources automatically.

Git remains the source of truth.

### Rollback Commands

kubectl rollout history deployment/goal-tracker-frontend -n goal-tracker

kubectl rollout history deployment/goal-tracker-frontend -n goal-tracker --revision=3

kubectl rollout status deployment/goal-tracker-frontend -n goal-tracker

kubectl get application goal-tracker -n argocd

### Result
Successfully restored the previous frontend version
through GitOps without manually changing the live Deployment.


