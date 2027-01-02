# AKS Monitoring with Prometheus and Grafana

## 1. Overview

Implemented centralized monitoring for the Azure Kubernetes Service (AKS) cluster using Prometheus and Grafana.

**Objectives:**
- Monitor AKS worker-node CPU and memory utilization.
- Monitor Kubernetes pod health across namespaces.
- Monitor Kubernetes node readiness.
- Visualize infrastructure metrics through Grafana dashboards.
- Establish a foundation for production monitoring and troubleshooting.

## 2. Monitoring Architecture

```text
                  Azure AKS Cluster
                         |
          +--------------+--------------+
          |                             |
      Worker Node 1                 Worker Node 2
          |                             |
     Node Exporter                Node Exporter
          |                             |
          +--------------+--------------+
                         |
                    Prometheus
                         |
             +-----------+-----------+
             |                       |
        Node Metrics           Kubernetes Metrics
             |                       |
             |                 Kube State Metrics
             |                       |
             +-----------+-----------+
                         |
                    Grafana
                         |
               AKS Monitoring Dashboard
                         |
          +--------------+--------------+
          |              |              |
         CPU          Memory        Pod Health
                         |
                   Node Readiness
```

### Component responsibilities

| Component | Responsibility |
|---|---|
| Prometheus | Collects and stores time-series metrics |
| Node Exporter | Exposes Linux worker-node metrics |
| Kube State Metrics | Exposes Kubernetes object-state metrics |
| Grafana | Queries Prometheus and visualizes metrics |
| AKS | Hosts the monitoring workloads |

## 3. Prometheus Installation

### Add Helm repository

```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

Verify:

```powershell
helm repo list
```

### Install Prometheus

```powershell
helm upgrade --install prometheus prometheus-community/prometheus --namespace monitoring --create-namespace -f kubernetes/monitoring/prometheus-values.yaml --wait --timeout 5m
```

### Verify installation

```powershell
helm list -n monitoring
kubectl get pods -n monitoring -o wide
kubectl get svc -n monitoring
kubectl get pvc -n monitoring
```

**Installation result:**

- Helm release: `prometheus`
- Namespace: `monitoring`
- Chart version: `prometheus-31.3.4`
- Application version: `v3.17.0`
- Prometheus server: Running
- Node Exporter: Running on both worker nodes
- Kube State Metrics: Running

Prometheus internal service:

```text
prometheus-server.monitoring.svc.cluster.local
```

Service port: `80/TCP`

## 4. Grafana Installation

### Add Grafana Helm repository

```powershell
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update
```

### Install Grafana

```powershell
helm upgrade --install grafana grafana/grafana --namespace monitoring --wait --timeout 5m
```

### Configure persistent storage

Configuration file:

`kubernetes/monitoring/grafana-values.yaml`

```yaml
persistence:
  enabled: true
  type: pvc
  storageClassName: managed-csi
  accessModes:
    - ReadWriteOnce
  size: 5Gi
```

Apply configuration:

```powershell
helm upgrade grafana grafana/grafana --namespace monitoring -f kubernetes/monitoring/grafana-values.yaml --wait --timeout 5m
```

### Verify Grafana

```powershell
kubectl get pods,svc,pvc -n monitoring
```

**Verification result:**

- Grafana pod: Running
- Grafana service: ClusterIP
- Grafana PVC: Bound
- Storage class: managed-csi
- Allocated storage: 5Gi

Grafana internal service:

```text
grafana.monitoring.svc.cluster.local
```

Service port: `80/TCP`

## 5. Accessing Monitoring UIs

Both services are exposed internally through Kubernetes ClusterIP services.

For local access, use port forwarding.

### Prometheus

```powershell
kubectl port-forward svc/prometheus-server -n monitoring 9090:80
```

Access:

```text
http://localhost:9090
```

### Grafana

```powershell
kubectl port-forward svc/grafana -n monitoring 3001:80
```

Access:

```text
http://localhost:3001
```

Grafana default username:

```text
admin
```

Retrieve the generated admin password securely:

```powershell
kubectl get secret grafana -n monitoring -o jsonpath="{.data.admin-password}"
```

The returned value is Base64 encoded and must be decoded before login. Do not commit credentials to Git.

## 6. Grafana and Prometheus Integration

Configured Prometheus as the Grafana data source.

Data source:

```text
prometheus
```

Grafana uses Prometheus to execute PromQL queries and visualize collected metrics.

Verified the integration through Grafana Explore by executing the following query:

```promql
up
```

The query returned metrics from the configured Prometheus targets.

## 7. AKS Monitoring Dashboard

Created a Grafana dashboard:

**Dashboard name:** AKS Monitoring Dashboard

The dashboard contains four monitoring panels.

### Panel 1: AKS Node CPU Utilization (%)

PromQL:

```promql
100 - (avg by (instance) (rate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)
```

Purpose:
- Measures CPU utilization percentage.
- Displays separate results for each worker node.
- Helps identify CPU-intensive workloads.

### Panel 2: AKS Node Memory Utilization (%)

PromQL:

```promql
(1 - (node_memory_MemAvailable_bytes / node_memory_MemTotal_bytes)) * 100
```

Purpose:
- Measures memory utilization percentage.
- Displays memory usage for worker nodes.
- Helps identify memory pressure.

### Panel 3: Kubernetes Pod Health by Namespace

PromQL:

```promql
sum by (namespace, phase) (
  kube_pod_status_phase{phase=~"Running|Pending|Failed"}
)
```

Purpose:
- Displays pod counts by namespace.
- Separates Running, Pending and Failed pod states.
- Helps identify workload health issues.

Visualization: Bar chart.

Query type: Instant.

### Panel 4: AKS Node Readiness Status

PromQL:

```promql
kube_node_status_condition{condition="Ready",status="true"}
```

Purpose:
- Monitors Kubernetes node readiness.
- Displays individual node status.
- Helps identify node availability problems.

Visualization: Stat.

Value mappings:
- `1` = Ready
- `0` = Not Ready

Legend:

```text
{{node}}
```

## 8. Dashboard Verification Results

Successfully verified monitoring data from the AKS cluster.

| Monitoring component | Observed result |
|---|---|
| Worker nodes | 2 |
| CPU utilization | Approximately 7–9% |
| Memory utilization | Approximately 19% |
| kube-system Running pods | 20 |
| monitoring Running pods | 5 |
| argocd Running pods | 7 |
| goal-tracker Running pods | 6 |
| aks-istio-system Running pods | 2 |
| Node readiness | Both nodes Ready |

These are observed lab results, not fixed capacity or performance thresholds.

## 9. Useful Troubleshooting and Verification Commands

### Check monitoring pods

```powershell
kubectl get pods -n monitoring -o wide
```

### Check monitoring services

```powershell
kubectl get svc -n monitoring
```

### Check persistent volume claims

```powershell
kubectl get pvc -n monitoring
```

### Check Helm releases

```powershell
helm list -n monitoring
```

### Check Prometheus release values

```powershell
helm get values prometheus -n monitoring
```

### Check Grafana release values

```powershell
helm get values grafana -n monitoring
```

### Check monitoring pod logs

```powershell
kubectl logs deployment/grafana -n monitoring
```

### Check node status

```powershell
kubectl get nodes -o wide
```

### Check pods across namespaces

```powershell
kubectl get pods -A
```

## 10. Repository Configuration

Monitoring configuration is maintained as source-controlled Helm values files.

```text
Portfolio_aks_Project/
|
+-- kubernetes/
|   |
|   +-- monitoring/
|       |
|       +-- prometheus-values.yaml
|       +-- grafana-values.yaml
|
+-- docs/
    |
    +-- MONITORING_PROMETHEUS_GRAFANA.md
```

Helm-rendered manifests are generated deployment output and are not required as committed source configuration.

## 11. Monitoring Implementation Summary

Successfully implemented Prometheus and Grafana monitoring on Azure AKS.

**Completed activities:**

- Installed Prometheus using Helm.
- Installed Node Exporter.
- Installed Kube State Metrics.
- Installed Grafana using Helm.
- Configured Grafana persistent storage using Azure managed-csi.
- Integrated Grafana with Prometheus.
- Created an AKS Monitoring Dashboard.
- Verified CPU and memory utilization.
- Verified pod health across Kubernetes namespaces.
- Verified readiness of both AKS worker nodes.