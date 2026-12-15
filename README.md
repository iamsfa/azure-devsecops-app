# Azure DevSecOps Containerized Application

[![DevSecOps CI Pipeline](https://github.com/iamsfa/azure-devsecops-app/actions/workflows/ci.yml/badge.svg)](https://github.com/iamsfa/azure-devsecops-app/actions/workflows/ci.yml)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Multi--Stage-2496ED?logo=docker&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-AzureRM%20v5-7B42BC?logo=terraform&logoColor=white)
![Trivy](https://img.shields.io/badge/Security-Trivy%20DevSecOps-1904DA?logo=aquasecurity&logoColor=white)
![Microsoft Azure](https://img.shields.io/badge/Cloud-Microsoft%20Azure-0078D4?logo=microsoftazure&logoColor=white)

End-to-end **DevSecOps CI/CD** pipeline and **Terraform Infrastructure as Code (IaC)** project that builds, tests, security-scans, and deploys a containerized Python Flask microservice to **Microsoft Azure Container Apps**.

---

## Architecture

```mermaid
flowchart LR
    Dev[Developer Push / PR] --> GH[GitHub Repository]
    GH --> CI[GitHub Actions: Shift-Left CI]
    subgraph CI_Checks[Automated CI & Security Gates]
        TF[Terraform fmt, validate & Trivy IaC Scan]
        Build[Multi-Stage Docker Build + Smoke Test]
        Trivy[Trivy Image Vulnerability Scan]
        TF --> Gate
        Build --> Trivy --> Gate{Security Gate}
    end
    CI --> CI_Checks
    Gate -->|Main Branch Pass| GHCR[(GitHub Container Registry)]
    GH -->|Manual Approval Trigger| CD[GitHub Actions: Azure Production CD]
    CD --> TFApply[Terraform Provisioning]
    CD --> ACR[(Azure Container Registry)]
    ACR -->|Managed Identity: AcrPull| ACA[Azure Container Apps]
    ACA --> LAW[Log Analytics Workspace]
```

---

## Key Security & DevOps Engineering Highlights

* **Multi-Stage Hardened Container:** Uses `python:3.12-slim` with an isolated `/opt/venv` builder stage, pinned dependencies (`Flask`, `gunicorn`), and runs as a dedicated non-root user (`appuser`).
* **Shift-Left DevSecOps (`ci.yml`):** Every pull request and push to `main` validates Terraform formatting and syntax, scans IaC and Docker images with **Trivy**, executes a live container `/health` smoke test, verifies non-root execution, and publishes verified images to **GHCR**.
* **Passwordless Azure Registry Access:** `admin_enabled = false` disables ACR admin keys; the Container App pulls private images via a **User-Assigned Managed Identity** granted least-privilege `AcrPull` RBAC scope.
* **Clean IaC vs. CD Separation:** Terraform bootstraps Azure infrastructure using `lifecycle { ignore_changes = [template[0].container[0].image] }` so automated container rollouts never cause state drift.
* **Controlled Production Rollouts (`cd-azure.yml`):** Production deployments to Azure Container Apps run via manual `workflow_dispatch` approval with environment selection, optional Terraform provisioning, pre-push Trivy scanning, and post-deploy `/health` verification.
* **Cost-Aware & Resilient Runtime:** HTTPS-only external ingress (`allow_insecure_connections = false`), HTTP liveness and readiness probes on `/health`, Log Analytics telemetry, and scale-to-zero (`min_replicas = 0`, `max_replicas = 3`).

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Application** | Python 3.12, Flask, Gunicorn |
| **Containerization** | Docker (Multi-stage build, non-root user, `.dockerignore`) |
| **Infrastructure as Code** | Terraform (`hashicorp/azurerm` v5.x) |
| **Cloud Platform** | Microsoft Azure (Container Apps, ACR, Managed Identity, Log Analytics) |
| **CI/CD Automation** | GitHub Actions (`ci.yml` & `cd-azure.yml`) |
| **Security Scanning** | Aqua Trivy (Container OS/Library CVE + Terraform IaC misconfiguration) |
| **Container Registries** | GitHub Container Registry (GHCR) & Azure Container Registry (ACR) |

---

## Repository Structure

```text
azure-devsecops-app/
├── .github/
│   └── workflows/
│       ├── ci.yml             # Automated CI: Terraform checks, Docker build, smoke test, Trivy scan, GHCR push
│       └── cd-azure.yml       # Gated CD: Terraform apply, Trivy gate, ACR push, Azure Container Apps rollout
├── terraform/
│   ├── providers.tf           # Terraform & AzureRM v5 provider definitions
│   ├── variables.tf           # Parameterized inputs with ACR SKU validation
│   ├── main.tf                # RG, ACR, User-Assigned Identity, AcrPull RBAC, Log Analytics, Container App
│   └── outputs.tf             # Resource names, ACR login server, and public HTTPS endpoint
├── app.py                     # Flask microservice with / and /health endpoints
├── requirements.txt           # Pinned Python dependencies
├── Dockerfile                 # Multi-stage hardened container definition
├── .dockerignore              # Excludes Git and local artifacts from build context
├── .gitignore                 # Python and Terraform ignore rules
└── README.md
```

---

## Run Locally with Docker

```bash
# Build the multi-stage image
docker build -t azure-devsecops-app:local .

# Start the container on port 8000
docker run -d -p 8000:8000 --name devsecops-local azure-devsecops-app:local

# Verify health and non-root execution
curl http://localhost:8000/
curl http://localhost:8000/health
docker exec devsecops-local whoami   # Expected output: appuser

# Clean up
docker rm -f devsecops-local
```

---

## CI/CD Workflows

### 1. Shift-Left CI (`ci.yml`)
Triggered automatically on pushes and pull requests to `main` (ignoring documentation-only `.md` edits):
1. **Terraform CI:** Runs `terraform fmt -check`, `terraform init -backend=false`, `terraform validate`, and Trivy IaC misconfiguration scanning.
2. **Docker CI & Smoke Test:** Builds the image with GitHub Actions layer caching (`type=gha`), launches the container, tests `/health` and `/`, confirms `appuser` execution, and runs Trivy container vulnerability scanning.
3. **Publish to GHCR:** On `main`, publishes the verified image to `ghcr.io/iamsfa/azure-devsecops-app` tagged with both `sha-<commit>` and `latest`.

### 2. Azure Production CD (`cd-azure.yml`)
Triggered manually via **Actions -> Azure Production CD Pipeline -> Run workflow**:

| GitHub Setting | Type | Description |
| :--- | :--- | :--- |
| `AZURE_CREDENTIALS` | Secret | Service Principal JSON (`az ad sp create-for-rbac --json-auth`) |
| `AZURE_RESOURCE_GROUP` | Variable | Target Azure Resource Group (optional if `deploy_infrastructure` is enabled) |
| `AZURE_ACR_NAME` | Variable | Target Azure Container Registry name (optional if `deploy_infrastructure` is enabled) |
| `AZURE_CONTAINER_APP_NAME` | Variable | Target Azure Container App name (optional if `deploy_infrastructure` is enabled) |

---

## Provisioning Azure Infrastructure Manually with Terraform

```bash
cd terraform
terraform init
terraform plan -var="environment=prod"
terraform apply -var="environment=prod"
```

Key outputs returned after `terraform apply`:
* `resource_group_name` — Provisioned Azure Resource Group
* `acr_login_server` — Private ACR endpoint
* `container_app_url` — Live HTTPS URL for the deployed Container App
* `managed_identity_principal_id` — Principal ID assigned the `AcrPull` role
