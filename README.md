# Portfolio_aks_Project 🚀

### Azure DevOps | AKS | Terraform | Helm | Argo CD | GitOps

> Turning complex infrastructure into automated, reproducible systems — one pipeline at a time.

This project demonstrates an end-to-end Azure DevOps and Kubernetes implementation, covering infrastructure provisioning with Terraform, application CI/CD, containerization, and GitOps-based deployment to Azure Kubernetes Service (AKS).

The goal is to build a secure, scalable, and maintainable cloud-native deployment workflow using Azure services and modern DevOps practices.

---

## 🏗️ Project Overview

The project follows an Infrastructure as Code and GitOps approach.

- Provision Azure infrastructure using Terraform
- Deploy and manage containerized applications on AKS
- Build and publish Docker images using Azure DevOps
- Store container images in Azure Container Registry (ACR)
- Package applications using Helm
- Deploy applications using Argo CD GitOps
- Manage secrets using Azure Key Vault
- Monitor workloads using Azure Monitor and Log Analytics

## ☁️ Azure Architecture

### Infrastructure

- Azure Resource Group
- Azure Virtual Network and Subnets
- Azure Kubernetes Service (AKS)
- Azure Container Registry (ACR)
- Azure Key Vault
- Log Analytics Workspace
- Azure Monitor

### Architecture Flow

1. Developer pushes application code to GitHub.
2. Azure DevOps CI pipeline is triggered.
3. Application is built and unit tests are executed.
4. SonarQube performs code quality analysis.
5. Docker image is built and pushed to ACR.
6. Pipeline updates the image tag in the GitOps repository.
7. Argo CD detects the GitOps repository change.
8. Argo CD synchronizes the desired state to AKS.
9. Helm manages the Kubernetes application resources.
10. Azure Monitor collects logs and metrics.

## 🛠️ Technology Stack

### Cloud Platform
- Microsoft Azure
- Azure Kubernetes Service (AKS)
- Azure Container Registry (ACR)
- Azure Key Vault
- Azure Monitor
- Log Analytics

### Infrastructure as Code
- Terraform
- Terraform Modules
- Azure Blob Storage Remote State
- Infrastructure Automation

### CI/CD
- Azure DevOps Pipelines
- YAML Pipelines
- GitHub
- Docker
- SonarQube

### Containers & Kubernetes
- Docker
- Kubernetes
- AKS
- Helm
- Kubernetes Deployment
- Kubernetes Service
- Ingress

### GitOps
- Argo CD
- GitOps Repository
- Declarative Application Deployment

### Security
- Azure Managed Identity
- Azure Key Vault
- Azure RBAC
- Container Image Scanning
- Kubernetes Secrets Management

### Monitoring
- Azure Monitor
- Log Analytics
- Container Insights

## 📂 Repository Structure

```text
Portfolio_aks_Project/
├── application/
├── terraform/
│   ├── environments/
│   └── modules/
├── azure-pipelines/
├── helm/
├── gitops/
├── kubernetes/
├── docs/
└── README.md
```

## 🔄 CI/CD and GitOps Workflow

### Infrastructure Pipeline

Terraform is used to provision and manage Azure infrastructure.

The infrastructure pipeline includes:

- Terraform init
- Terraform validate
- Terraform plan
- Terraform apply

### Application CI Pipeline

The CI pipeline automates:

- Source code checkout
- Application build
- Unit testing
- SonarQube code analysis
- Docker image build
- Container image push to ACR

### GitOps Continuous Deployment

Argo CD continuously monitors the GitOps repository.

When the desired application configuration changes, Argo CD reconciles the AKS environment with the configuration stored in Git.

Helm charts define the Kubernetes application resources and deployment configuration.

## 🔐 Security and Best Practices

- Use Azure Managed Identity wherever supported.
- Store secrets in Azure Key Vault.
- Avoid committing credentials or sensitive configuration.
- Use Terraform remote state with appropriate access controls.
- Apply least-privilege Azure RBAC.
- Scan application code and container images.
- Configure Kubernetes resource requests and limits.
- Use separate configuration for development and production environments.

## 📈 Project Roadmap

- [ ] Create GitHub repository and project structure
- [ ] Develop sample application and Dockerfile
- [ ] Configure Terraform remote state
- [ ] Provision Azure networking and AKS
- [ ] Create Azure Container Registry
- [ ] Configure Azure DevOps service connections
- [ ] Implement CI pipeline
- [ ] Create Helm chart
- [ ] Install and configure Argo CD
- [ ] Implement GitOps deployment
- [ ] Integrate Azure Key Vault
- [ ] Configure monitoring and alerts
- [ ] Document architecture and deployment process

## 🎯 Project Objectives

This project aims to demonstrate practical knowledge of:

- Azure cloud infrastructure architecture
- Terraform-based infrastructure automation
- Azure DevOps CI/CD implementation
- Kubernetes application deployment
- Helm-based application packaging
- Argo CD GitOps workflows
- Cloud security and monitoring
- Production-oriented DevOps practices

## 👨‍💻 About

Cloud and DevOps professional with 12+ years of IT experience, specializing in Azure, AWS, cloud architecture, Terraform, Kubernetes, CI/CD, GitOps, and DevSecOps.

This is an ongoing hands-on portfolio project focused on Azure cloud and DevOps engineering.

