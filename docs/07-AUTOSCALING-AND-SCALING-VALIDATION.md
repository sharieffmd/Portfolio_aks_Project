# 07 – AKS Autoscaling and Scaling Validation

## 1. Objective

The objective of this milestone was to understand and validate Kubernetes workload scaling and AKS infrastructure scaling.

The implementation focused on:

- AKS Cluster Autoscaler configuration.
- Kubernetes CPU and memory resource requests and limits.
- Scheduling behaviour under resource pressure.
- Cluster Autoscaler scale-out detection.
- Troubleshooting Pending pods.
- Azure regional vCPU quota limitations.

## 2. Environment

| Component | Configuration |
|---|---|
| Cloud | Microsoft Azure |
| Kubernetes service | Azure Kubernetes Service (AKS) |
| AKS cluster | `aks-portfolio-dev` |
| Resource group | `rg-portfolio-aks-dev` |
| Region | Central India |
| Node pool | `system` |
| VM size | `Standard_D2_v5` |
| Kubernetes version | `1.37.2` |
| Initial node count | 2 |
| Maximum node count | 4 |
| Autoscaling | Enabled |

Each `Standard_D2_v5` node provides 2 vCPUs.

## 3. Cluster Autoscaler Configuration

Cluster Autoscaler was enabled on the AKS system node pool.

Initial configuration:

- Minimum nodes: 2
- Maximum nodes: 4
- Current nodes: 2

Command used:

```powershell
az aks nodepool update --resource-group rg-portfolio-aks-dev --cluster-name aks-portfolio-dev --name system --update-cluster-autoscaler --min-count 2 --max-count 4
```

The configuration was verified using:

```powershell
az aks nodepool show --resource-group rg-portfolio-aks-dev --cluster-name aks-portfolio-dev --name system --query "{count:count,minCount:minCount,maxCount:maxCount,enableAutoScaling:enableAutoScaling}" -o table
```

Later, the minimum node count was changed from 2 to 1 to prepare for a controlled scale-down and scale-up experiment.

Final observed configuration:

| Setting | Value |
|---|---:|
| Current nodes | 2 |
| Minimum nodes | 1 |
| Maximum nodes | 4 |
| Autoscaling | Enabled |

The node pool remained at two nodes. Scaling down to one node was not performed because the existing workloads could not safely fit on a single node based on their CPU requests.

## 4. Node Resource Capacity

The node pool uses two `Standard_D2_v5` nodes.

| Resource | Per node | Total |
|---|---:|---:|
| CPU capacity | 2 cores | 4 cores |
| Allocatable CPU | 1900m | 3800m |
| Memory | Approximately 7.75 GiB | Approximately 15.5 GiB |

Useful commands:

```powershell
kubectl get nodes -o wide
```

```powershell
kubectl top nodes
```

```powershell
kubectl describe nodes
```

### CPU usage versus CPU requests

An important observation during testing was that actual CPU consumption and CPU requests are different metrics.

- `kubectl top nodes` displays actual CPU and memory consumption.
- `kubectl describe nodes` displays capacity, allocatable resources and allocated requests.

Kubernetes scheduling is based on available allocatable resources and pod requests, not simply the current CPU consumption displayed by `kubectl top`.

## 5. CPU Scheduling Pressure Experiment

A test Deployment was created in the `scaling-lab` namespace.

```powershell
kubectl create namespace scaling-lab
```

```powershell
kubectl create deployment cpu-load --image=nginx:1.27 --namespace=scaling-lab --replicas=8
```

CPU and memory requests and limits were configured:

```powershell
kubectl set resources deployment cpu-load -n scaling-lab --requests=cpu=400m,memory=128Mi --limits=cpu=500m,memory=256Mi
```

This increased the scheduling requirements and caused some new replicas to remain Pending.

The CPU request was subsequently reduced to 100m:

```powershell
kubectl set resources deployment cpu-load -n scaling-lab --requests=cpu=100m,memory=128Mi --limits=cpu=500m,memory=256Mi
```

However, the rollout did not complete because the nodes still lacked sufficient unrequested CPU capacity.

## 6. Troubleshooting Pending Pods

The following command was used to inspect pod status and node placement:

```powershell
kubectl get pods -n scaling-lab -o wide
```

A Pending pod was inspected using:

```powershell
kubectl describe pod cpu-load-67bc4f6d45-6g8dv -n scaling-lab
```

The scheduler reported:

```text
FailedScheduling:
0/2 nodes are available:
2 Insufficient cpu.
preemption: 0/2 nodes are available:
2 No preemption victims found for incoming pod.
```

The Cluster Autoscaler also reported:

```text
NotTriggerScaleUp:
pod didn't trigger scale-up:
1 in backoff after failed scale-up
```

### Root cause

The Kubernetes scheduler identified insufficient CPU capacity on both nodes.

Cluster Autoscaler attempted to provision additional capacity, but Azure rejected the scale-out operation because the regional vCPU quota was exhausted.

## 7. Azure Regional vCPU Quota Issue

During scale-out, Azure returned:

```text
OperationNotAllowed

Location: centralindia
Current Limit: 4
Current Usage: 4
Additional Required: 2
Minimum New Limit Required: 6
```

Each `Standard_D2_v5` node requires 2 vCPUs.

Therefore:

| Node count | Required vCPUs |
|---|---:|
| 1 | 2 |
| 2 | 4 |
| 3 | 6 |

The existing regional quota was 4 vCPUs.

Provisioning a third node required a quota of at least 6 vCPUs.

The quota increase was not requested because the experiment was being conducted within the available Azure subscription budget.

### Troubleshooting conclusion

This was not an incorrect Cluster Autoscaler configuration.

The autoscaler detected the need for more capacity, but Azure prevented the additional VM provisioning because of the regional quota restriction.

Actual provisioning of a third node was not achieved.

## 8. Scaling Lab Cleanup

To release the CPU requests consumed by the experimental workload, the Deployment was scaled down to zero:

```powershell
kubectl scale deployment cpu-load -n scaling-lab --replicas=0
```

Verification:

```powershell
kubectl describe deployment cpu-load -n scaling-lab
```

Observed result:

```text
Replicas: 0 desired | 0 updated | 0 total | 0 available | 0 unavailable
```

The Deployment and ReplicaSets were retained for possible reuse in later HPA experiments.

### CPU allocation after cleanup

| Node | CPU requested before cleanup | CPU requested after cleanup |
|---|---:|---:|
| `aks-system-04114353-vmss00000l` | 1862m | 1862m |
| `aks-system-04114353-vmss00000m` | 1870m | 870m |

The second node released approximately 1000m of requested CPU after the test workload was removed.

The first node remained at 1862m out of 1900m allocatable CPU.

The combined CPU requests were still greater than the capacity of a single node. Therefore, scaling down to one node was not attempted.

## 9. Useful Troubleshooting Commands

| Purpose | Command |
|---|---|
| List AKS node pools | `az aks nodepool list -g rg-portfolio-aks-dev --cluster-name aks-portfolio-dev -o table` |
| Inspect autoscaler configuration | `az aks nodepool show -g rg-portfolio-aks-dev --cluster-name aks-portfolio-dev -n system` |
| List Kubernetes nodes | `kubectl get nodes -o wide` |
| Check actual node utilization | `kubectl top nodes` |
| Inspect node resource allocation | `kubectl describe nodes` |
| Check pod placement | `kubectl get pods -A -o wide` |
| Inspect Pending pod | `kubectl describe pod POD_NAME -n NAMESPACE` |
| Check cluster events | `kubectl get events -A --sort-by=.lastTimestamp` |
| Check Deployment status | `kubectl describe deployment cpu-load -n scaling-lab` |
| Check HPA resources | `kubectl get hpa -A` |

## 10. Key Learnings

1. Cluster Autoscaler adjusts the number of worker nodes based on unschedulable pods and their resource requirements.
2. HPA adjusts the number of pod replicas based on configured metrics.
3. VPA adjusts pod resource requests and limits.
4. CPU requests determine the resources considered during scheduling.
5. Actual CPU usage does not necessarily represent available schedulable CPU.
6. A Pending pod can indicate insufficient node resources.
7. Cluster Autoscaler may detect a need for more nodes but cannot overcome cloud-provider quota restrictions.
8. Azure regional vCPU quota must be considered when planning AKS node-pool capacity.
9. System workloads and application workloads must be evaluated before reducing the node count.

## 11. Final Validation Status

| Activity | Status |
|---|---|
| Cluster Autoscaler enabled | Completed |
| Minimum and maximum node configuration | Completed |
| CPU scheduling pressure test | Completed |
| Pending pod troubleshooting | Completed |
| Autoscaler scale-out detection | Verified |
| Azure quota failure investigation | Verified |
| Successful third-node provisioning | Blocked by quota |
| Successful scale-up from one to two nodes | Not demonstrated |
| HPA practical validation | Not yet performed |
| VPA practical validation | Not yet performed |

## 12. Next Steps

The next availability and scaling activities will cover:

- Pod Disruption Budgets (PDB).
- Node Affinity and Pod Affinity/Anti-Affinity.
- Taints and Tolerations.
- Topology Spread Constraints.
- Prometheus and Grafana monitoring.

These activities will build on the existing AKS cluster without unnecessarily provisioning additional Azure infrastructure.

---

**Project:** Portfolio AKS Project  
**Milestone:** Autoscaling and Scaling Validation  
**Cloud Platform:** Microsoft Azure  
**Status:** Cluster Autoscaler configuration and troubleshooting documented; successful scale-out remains subject to Azure quota availability.