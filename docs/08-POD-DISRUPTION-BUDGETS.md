# 08 – AKS Pod Disruption Budget (PDB) Validation

## 1. Objective

The objective of this milestone was to understand and validate Kubernetes Pod Disruption Budgets (PDB) in the Azure Kubernetes Service (AKS) cluster.

The practical exercise demonstrated how PDBs control voluntary pod disruptions and help maintain application availability during maintenance activities.

Topics covered:

- PDB configuration using `minAvailable`.
- Allowed disruptions.
- Kubernetes Eviction API.
- Successful pod eviction.
- Blocked pod eviction.
- Deployment replica recovery.

## 2. Environment

| Component | Configuration |
|---|---|
| Cloud | Microsoft Azure |
| Kubernetes | AKS |
| Cluster | `aks-portfolio-dev` |
| Namespace | `scaling-lab` |
| Test Deployment | `cpu-load` |
| Container image | `nginx:1.27` |
| Initial replicas | 2 |

## 3. Existing PDB Inspection

Existing PDBs were inspected across the cluster.

Command:

```powershell
kubectl get pdb -A
```

Existing PDBs included:

| Namespace | PDB | Min Available |
|---|---|---:|
| aks-istio-system | istiod | 1 |
| goal-tracker | goal-tracker-gateway-approuting-istio | 1 |
| kube-system | coredns-pdb | 1 |
| kube-system | konnectivity-agent | 1 |
| kube-system | metrics-server-pdb | 1 |

These existing PDBs were not modified.

## 4. Test Deployment Preparation

The existing `cpu-load` Deployment in the `scaling-lab` namespace was reused.

It was scaled to two replicas:

```powershell
kubectl scale deployment cpu-load -n scaling-lab --replicas=2
```

Pod status was verified:

```powershell
kubectl get pods -n scaling-lab -l app=cpu-load -o wide
```

Both replicas reached Running and Ready status.

## 5. PDB Configuration – Test 1

A PDB was created with `minAvailable: 1`.

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: cpu-load-pdb
  namespace: scaling-lab
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: cpu-load
```

Apply the configuration:

```powershell
kubectl apply -f pdb.yaml
```

Verify:

```powershell
kubectl get pdb cpu-load-pdb -n scaling-lab
```

Observed result:

| Metric | Value |
|---|---:|
| Healthy replicas | 2 |
| Minimum available | 1 |
| Allowed disruptions | 1 |

### Eviction Test 1 – Successful eviction

A voluntary eviction was requested using the Kubernetes Eviction API.

```powershell
@'
{"apiVersion":"policy/v1","kind":"Eviction","metadata":{"name":"POD_NAME","namespace":"scaling-lab"}}
'@ | kubectl create --raw "/api/v1/namespaces/scaling-lab/pods/POD_NAME/eviction" -f -
```

The API returned:

```text
Status: Success
Code: 201
```

The eviction was accepted because one healthy replica could remain available.

The Deployment controller created a replacement pod to maintain the desired replica count.

Verification:

```powershell
kubectl get pods -n scaling-lab -l app=cpu-load -o wide
```

Both replicas were Running and Ready after replacement.

## 6. PDB Configuration – Test 2

The PDB was updated to require both replicas to remain available.

```yaml
apiVersion: policy/v1
kind: PodDisruptionBudget
metadata:
  name: cpu-load-pdb
  namespace: scaling-lab
spec:
  minAvailable: 2
  selector:
    matchLabels:
      app: cpu-load
```

The updated configuration was applied using:

```powershell
kubectl apply -f pdb.yaml
```

Verification:

```powershell
kubectl get pdb cpu-load-pdb -n scaling-lab
```

Observed result:

| Metric | Value |
|---|---:|
| Healthy replicas | 2 |
| Minimum available | 2 |
| Allowed disruptions | 0 |

### Eviction Test 2 – Blocked eviction

A voluntary eviction was attempted while both replicas were required to remain available.

The Kubernetes API returned:

```text
Error from server (TooManyRequests):
Cannot evict pod as it would violate the pod's disruption budget.
```

This confirmed that Kubernetes rejected the eviction because it would violate the configured minimum availability requirement.

## 7. Test Results

| Test | PDB configuration | Expected behaviour | Actual result |
|---|---|---|---|
| Test 1 | minAvailable: 1 | Allow one eviction | Passed |
| Test 2 | minAvailable: 2 | Block eviction | Passed |
| Replacement validation | Deployment replicas: 2 | Restore desired replicas | Passed |

## 8. Important Technical Learnings

### What does PDB protect?

A Pod Disruption Budget limits voluntary disruptions through the Kubernetes Eviction API.

Examples include:

- Node maintenance.
- Node draining.
- Kubernetes node upgrades.
- Other eviction operations using the Eviction API.

### What does PDB not protect against?

PDB does not guarantee availability during involuntary disruptions such as:

- Node crashes.
- Hardware failures.
- Unexpected pod failures.
- Direct deletion of pods that bypasses the Eviction API.

### PDB versus Deployment

PDB and Deployment have different responsibilities:

- PDB controls how many healthy pods may be voluntarily disrupted.
- Deployment maintains the desired number of replicas and creates replacement pods.

PDB does not independently create additional replicas.

### Important commands

| Purpose | Command |
|---|---|
| List all PDBs | `kubectl get pdb -A` |
| Inspect a PDB | `kubectl describe pdb cpu-load-pdb -n scaling-lab` |
| List test pods | `kubectl get pods -n scaling-lab -l app=cpu-load` |
| Check Deployment | `kubectl get deployment cpu-load -n scaling-lab` |
| Inspect events | `kubectl get events -n scaling-lab --sort-by=.lastTimestamp` |

## 9. Cleanup

The test Deployment was scaled down to zero:

```powershell
kubectl scale deployment cpu-load -n scaling-lab --replicas=0
```

Verification showed:

```text
cpu-load   0/0   0   0
```

The temporary PDB was deleted:

```powershell
kubectl delete pdb cpu-load-pdb -n scaling-lab
```

The deletion was successful.

Existing cluster-level PDBs were preserved.

## 10. Final Validation Status

| Activity | Status |
|---|---|
| Inspect existing PDBs | Completed |
| Create test PDB | Completed |
| Configure minAvailable: 1 | Completed |
| Validate successful eviction | Completed |
| Validate replacement pod | Completed |
| Configure minAvailable: 2 | Completed |
| Validate blocked eviction | Completed |
| Clean up test resources | Completed |

## 11. Next Steps

Continue AKS availability engineering with:

1. Node Affinity.
2. Pod Affinity and Anti-Affinity.
3. Taints and Tolerations.
4. Topology Spread Constraints.
5. Monitoring and alerting using Prometheus and Grafana.

---

**Project:** Portfolio AKS Project  
**Milestone:** Pod Disruption Budget Validation  
**Platform:** Microsoft Azure AKS  
**Status:** Completed and validated