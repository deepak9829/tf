# Three-Tier AWS Network Infrastructure

Terraform code to provision a production-ready 3-tier network infrastructure on AWS, including VPC, subnets, routing, NAT gateways, security groups, and NACLs.

---

## Architecture Overview

```
                          Internet
                             │
                      Internet Gateway
                             │
                ┌────────────▼────────────┐
                │    Public Subnets /26   │  ← Web Tier (EC2)
                │   AZ-a | AZ-b | AZ-c   │
                └────────────┬────────────┘
                             │ NAT Gateway
                ┌────────────▼────────────┐
                │   Private Subnets /24   │  ← App Tier (EC2)
                │   AZ-a | AZ-b | AZ-c   │
                └────────────┬────────────┘
                             │
                ┌────────────▼────────────┐
                │   Private Subnets /24   │  ← DB Tier (RDS PostgreSQL)
                │   AZ-a | AZ-b | AZ-c   │
                └─────────────────────────┘
```

---

## Network Design

| Tier | Type | CIDR | AZs | Purpose |
|---|---|---|---|---|
| Web | Public | `10.0.0.0/26`, `10.0.1.0/26`, `10.0.2.0/26` | a, b, c | Frontend EC2 |
| App | Private | `10.0.10.0/24`, `10.0.11.0/24`, `10.0.12.0/24` | a, b, c | Backend EC2 |
| DB | Private | `10.0.20.0/24`, `10.0.21.0/24`, `10.0.22.0/24` | a, b, c | RDS PostgreSQL |

---

## Traffic Rules

```
Internet  → Port 80/443  → Web SG   ✅
Web       → Port 8000    → App SG   ✅
App       → Port 5432    → RDS SG   ✅
Internet  → App / RDS              ❌  Blocked
RDS       → Internet               ❌  No route
```

---

## Project Structure

```
.
├── .github/
│   └── workflows/
│       └── terraform.yml    # CI/CD pipeline (validate → plan → apply)
└── terraform/
    ├── main.tf              # Provider, backend (partial), module calls
    ├── variables.tf         # All input variables
    ├── outputs.tf           # Key resource IDs exposed as outputs
    ├── .checkov.yaml        # Checkov skip-check rules for non-prod
    ├── backends/            # Per-environment S3 backend config (committed)
    │   ├── dev.hcl
    │   ├── staging.hcl
    │   └── prod.hcl
    ├── environments/        # Per-environment tfvars (NOT committed — stored in S3)
    │   ├── dev.tfvars
    │   ├── staging.tfvars
    │   └── prod.tfvars
    └── modules/
        ├── vpc/             # VPC + Internet Gateway
        ├── subnets/         # All subnets + RDS subnet group
        ├── routing/         # Route tables, NAT Gateways, EIPs
        ├── security/        # Security Groups + NACLs
        ├── alb/             # Application Load Balancers
        ├── ec2_asg/         # Launch Template + Auto Scaling Group
        ├── rds/             # RDS PostgreSQL instance
        └── iam/             # EC2 instance roles and profiles
```

---

## CI/CD — GitHub Actions

The pipeline in [.github/workflows/terraform.yml](.github/workflows/terraform.yml) runs three jobs on every push and pull request.

```
PR opened / push to branch
        │
        ▼
   resolve          ← maps branch → environment + backend file
        │
        ▼
   plan             ← fmt · validate · plan · checkov · PR comment
        │
        ▼ (push to protected branch only)
   apply            ← gated by GitHub Environment approval (staging/prod)
```

### Branching strategy

| Branch | Environment | Apply triggered? |
|--------|-------------|-----------------|
| `feature/*` → PR into `develop` | `dev` | No — plan + comment only |
| `develop` | `dev` | Yes — automatic |
| `staging` | `staging` | Yes — with Environment approval |
| `main` | `prod` | Yes — with Environment approval |

---

### One-time AWS setup

#### 1. Register the GitHub Actions OIDC provider

Run once per AWS account. No static credentials are ever stored in GitHub.

```bash
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list \
    6938fd4d98bab03faadb97b34396831e3780aea1 \
    1c58a3a8518e8759bf075b76b750d4f2df264fcd

# Verify
aws iam list-open-id-connect-providers --query 'OpenIDConnectProviderList[*].Arn'
```

#### 2. Create the IAM role `terraform-cicd-github`

```bash
# Write the trust policy
cat > /tmp/trust-terraform-cicd.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": {
      "Federated": "arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com"
    },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": {
        "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
      },
      "StringLike": {
        "token.actions.githubusercontent.com:sub": [
          "repo:caylent/*",
          "repo:deepaksaini-caylent/tf:*"
        ]
      }
    }
  }]
}
EOF

# Create the role
aws iam create-role \
  --role-name terraform-cicd-github \
  --assume-role-policy-document file:///tmp/trust-terraform-cicd.json \
  --description "GitHub Actions OIDC role for Terraform CI/CD" \
  --tags Key=caylent:owner,Value=deepak.saini@caylent.com

# Attach permissions
aws iam attach-role-policy \
  --role-name terraform-cicd-github \
  --policy-arn arn:aws:iam::aws:policy/PowerUserAccess

# Optional: also attach IAMFullAccess if Terraform manages IAM resources
aws iam attach-role-policy \
  --role-name terraform-cicd-github \
  --policy-arn arn:aws:iam::aws:policy/IAMFullAccess

# Tag the OIDC provider
aws iam tag-open-id-connect-provider \
  --open-id-connect-provider-arn \
    arn:aws:iam::<ACCOUNT_ID>:oidc-provider/token.actions.githubusercontent.com \
  --tags Key=caylent:owner,Value=deepak.saini@caylent.com
```

#### 3. Upload tfvars to S3

`environments/*.tfvars` are **not committed to git**. Upload them once to the state bucket so the workflow can pull them at runtime.

```bash
BUCKET="aws-tf-state-bucket-caylent-internal-demo"

aws s3 cp terraform/environments/dev.tfvars     s3://${BUCKET}/tfvars/dev.tfvars
aws s3 cp terraform/environments/staging.tfvars s3://${BUCKET}/tfvars/staging.tfvars
aws s3 cp terraform/environments/prod.tfvars    s3://${BUCKET}/tfvars/prod.tfvars

# Verify
aws s3 ls s3://${BUCKET}/tfvars/
```

> Re-upload whenever a tfvar value changes. The workflow always pulls the latest copy before every plan/apply.

---

### GitHub repository secrets

Navigate to **Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret name | Value |
|-------------|-------|
| `AWS_ROLE_ARN` | `arn:aws:iam::<ACCOUNT_ID>:role/terraform-cicd-github` |

No AWS access keys are needed — the workflow authenticates exclusively via OIDC.

---

### GitHub Environments (approval gate)

Navigate to **Settings → Environments** and create three environments:

| Environment name | Protection rule |
|-----------------|----------------|
| `dev` | None — auto-apply on push to `develop` |
| `staging` | Recommended: add required reviewers |
| `prod` | **Required reviewers** — blocks apply until approved |

---

| Tool | Minimum Version | Notes |
|---|---|---|
| [Terraform](https://developer.hashicorp.com/terraform/install) | `>= 1.10.0` | Required for S3 native state locking |
| [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) | `>= 2.x` | For authentication and verification |
| AWS Credentials | — | Configured via `aws configure` or environment variables |

---

## Remote State

State is stored in **S3 with native object locking** (Terraform >= 1.10 feature — no DynamoDB required).

| Setting | Value |
|---|---|
| Bucket | `aws-tf-state-bucket-caylent-internal-demo` |
| Region | `ap-south-1` |
| Locking | S3 native (`use_lockfile = true`) |
| Encryption | Enabled (`encrypt = true`) |
| Key (dev) | `dev/terraform.tfstate` |
| Key (staging) | `staging/terraform.tfstate` |
| Key (prod) | `prod/terraform.tfstate` |

> ⚠️ The S3 bucket must have **Object Lock enabled at creation time**. Verify with:
> ```bash
> aws s3api get-object-lock-configuration \
>   --bucket aws-tf-state-bucket-caylent-internal-demo \
>   --region ap-south-1
> ```

---

## Required Tags (Caylent Standard)

All resources are tagged via provider `default_tags`. The following tags are applied automatically to every resource.

| Tag | Required | Description |
|---|---|---|
| `caylent:owner` | ✅ Yes | Caylent owner email (e.g. `john.doe@caylent.com`) |
| `caylent:customer` | No | Customer name |
| `caylent:workload` | No | Customer workload name |
| `caylent:project` | No | Internal Caylent project name |
| `Environment` | Implied | `dev` / `staging` / `prod` |
| `ManagedBy` | Implied | `Terraform` |

---

## Input Variables

| Variable | Type | Required | Description |
|---|---|---|---|
| `aws_region` | `string` | Yes | AWS region for resources |
| `project_name` | `string` | Yes | Used for resource naming |
| `environment` | `string` | Yes | `dev`, `staging`, or `prod` |
| `vpc_cidr` | `string` | Yes | VPC CIDR block |
| `availability_zones` | `list(string)` | Yes | List of 3 AZs |
| `public_subnet_cidrs` | `list(string)` | Yes | 3 × /26 CIDRs for Web tier |
| `private_app_subnet_cidrs` | `list(string)` | Yes | 3 × /24 CIDRs for App tier |
| `private_db_subnet_cidrs` | `list(string)` | Yes | 3 × /24 CIDRs for DB tier |
| `admin_ip_cidr` | `string` | Yes | Your IP for SSH access (e.g. `x.x.x.x/32`) |
| `enable_nat_per_az` | `bool` | No | `true` = 1 NAT/AZ (HA). `false` = single NAT (dev) |
| `caylent_owner` | `string` | Yes | Caylent owner email |
| `caylent_customer` | `string` | No | Customer name |
| `caylent_workload` | `string` | No | Workload name |
| `caylent_project` | `string` | No | Caylent project name |
| `tf_state_bucket` | `string` | Yes | S3 bucket for remote state |
| `tf_state_region` | `string` | Yes | Region of the state bucket |

---

## Usage

### 1. Clone the repository

```bash
git clone <repository-url>
cd terraform/
```

### 2. Configure your variables

Edit `terraform/environments/dev.tfvars` with your values.

> ⚠️ `environments/*.tfvars` are in `.gitignore` and must **never be committed** — they contain sensitive values such as DB passwords and IP CIDRs. Store them in S3 (see [CI/CD setup](#3-upload-tfvars-to-s3) above).

### 3. Initialize with environment backend

```bash
cd terraform/

# Dev
terraform init -backend-config="backends/dev.hcl"

# Staging
terraform init -backend-config="backends/staging.hcl" -reconfigure

# Prod
terraform init -backend-config="backends/prod.hcl" -reconfigure
```

### 4. Validate and plan

```bash
terraform validate
terraform plan -var-file="environments/dev.tfvars" --out tfplan.binary
terraform show -json tfplan.binary | jq > tfplan.json
checkov -f tfplan.json --config-file .checkov.yaml
```

### 5. Apply

```bash
terraform apply -var-file="environments/dev.tfvars"
```

### 6. View outputs

```bash
terraform output
```

### 7. Destroy (when needed)

```bash
terraform destroy -var-file="terraform.tfvars"
```

---

## Outputs

| Output | Description |
|---|---|
| `vpc_id` | VPC ID |
| `public_subnet_ids` | Web tier subnet IDs |
| `private_app_subnet_ids` | App tier subnet IDs |
| `private_db_subnet_ids` | DB tier subnet IDs |
| `db_subnet_group_name` | RDS subnet group name |
| `web_sg_id` | Web Security Group ID |
| `app_sg_id` | App Security Group ID |
| `rds_sg_id` | RDS Security Group ID |
| `nat_gateway_ids` | NAT Gateway IDs |

---

## High Availability

| Feature | Dev | Prod |
|---|---|---|
| AZs | 3 | 3 |
| NAT Gateways | 1 (shared) | 3 (one per AZ) |
| Subnets per tier | 3 | 3 |

Set `enable_nat_per_az = true` in `terraform.tfvars` for production HA.

---

## Security Notes

- SSH access is restricted to `admin_ip_cidr` only — never `0.0.0.0/0`
- App and DB tiers have no public IP assignment
- DB tier has no outbound internet route
- NACLs provide a second layer of defense on top of Security Groups
- State file is encrypted at rest in S3

---

## .gitignore

Ensure the following are excluded from version control:

```gitignore
# Terraform state
*.tfstate
*.tfstate.*
.terraform/
.terraform.lock.hcl

# Sensitive var files
terraform.tfvars
*.auto.tfvars

# Crash logs
crash.log
```
