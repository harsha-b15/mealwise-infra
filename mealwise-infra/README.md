# MealWise — AWS Infrastructure

> Region: **ap-south-1 (Mumbai)** | IaC: **Terraform >= 1.6** | Product: Indian SaaS for Paying-Guest & Hostel Meal Management

---

## Architecture Diagram

```
                        Users (India)
                              |
                        [Route 53]
                       mealwise.in / www.mealwise.in
                              |
                      [CloudFront CDN]
                    PriceClass_200 (India Edge)
                    SSL: ACM cert (us-east-1)
                       /              \
              [S3 Bucket]           [ALB]
           mealwise-frontend     (internet-facing)
           (static React SPA)    ap-south-1a/1b
                                  /        \
                        [ECS Fargate]    [ECS Fargate]
                         Frontend          Backend
                       (Nginx :80)       (Java :8080)
                       0.25vCPU/512MB    1vCPU/2GB
                       desired=2         desired=2
                                              |
                              +--------------+--------------+
                              |                             |
                     [RDS PostgreSQL 16]         [ElastiCache Redis 7]
                      db.t3.micro Multi-AZ          cache.t3.micro
                      Private Subnets               Private Subnets
                      Encrypted at rest             Encrypted in transit
                              |
                     [Secrets Manager]
                    (DB credentials, API keys)
                              |
                     [CloudWatch + SNS]
                     (Alarms, Dashboard,
                      Container Insights)
```

---

## Network Layout

| Layer     | Subnet CIDR   | AZ          | Purpose                           |
|-----------|---------------|-------------|-----------------------------------|
| Public A  | 10.0.1.0/24   | ap-south-1a | ALB, NAT Gateway                  |
| Public B  | 10.0.2.0/24   | ap-south-1b | ALB                               |
| Private A | 10.0.10.0/24  | ap-south-1a | ECS tasks, RDS primary, Redis     |
| Private B | 10.0.11.0/24  | ap-south-1b | ECS tasks, RDS standby, Redis     |

- Single NAT Gateway in Public Subnet A (cost-optimised for MVP)
- Internet Gateway for public subnets
- Private subnets route via NAT Gateway
- No public IPs on any ECS task or database

---

## Security Groups

| SG Name  | Inbound                          | Outbound | Notes                         |
|----------|----------------------------------|----------|-------------------------------|
| alb_sg   | 80, 443 from 0.0.0.0/0           | All      | Internet-facing load balancer |
| ecs_sg   | 8080 from alb_sg; 80 from alb_sg | All      | ECS task containers           |
| rds_sg   | 5432 from ecs_sg                 | All      | PostgreSQL                    |
| redis_sg | 6379 from ecs_sg                 | All      | ElastiCache Redis             |

---

## Service Descriptions

### Route 53
- Hosts `mealwise.in` hosted zone
- Apex A record -> CloudFront distribution (alias)
- `www.mealwise.in` CNAME -> CloudFront
- ACM validation CNAME records for SSL certificates

### CloudFront
- Distribution with two origins: S3 (frontend SPA) and ALB (backend API)
- Default cache behaviour: S3 origin, Managed-CachingOptimized policy, redirect HTTP->HTTPS
- Ordered cache behaviour `/api/*`: ALB origin, AllViewer headers forwarded, no caching (TTL=0)
- PriceClass_200: includes India (Mumbai, Chennai), Southeast Asia, US, Europe
- OAC (Origin Access Control) replaces deprecated OAI for S3
- Geo-restriction: none (Indian diaspora abroad also uses the app)

### S3 (Frontend Hosting)
- Bucket `mealwise-frontend-{environment}` in ap-south-1
- Versioning enabled; all public access blocked
- Served exclusively via CloudFront OAC — no direct public access
- GitHub Actions deploys via `aws s3 sync` + CloudFront invalidation

### Application Load Balancer (ALB)
- Internet-facing, placed in both public subnets
- HTTP :80 listener -> 301 redirect to HTTPS
- HTTPS :443 listener with ACM certificate
- Listener rule: `/api/*` -> backend target group (port 8080)
- Default rule -> frontend target group (port 80)

### ECS Fargate — Frontend (Nginx)
- Image: ECR `mealwise-frontend`; Nginx serving built React SPA
- 0.25 vCPU / 512 MB; desired count = 2
- Placed in private subnets; outbound via NAT
- Auto-scaling: CPU target 70%, min=1, max=4

### ECS Fargate — Backend (Java Spring Boot)
- Image: ECR `mealwise-backend`; Spring Boot on port 8080
- 1 vCPU / 2 GB; desired count = 2
- Environment variables injected via Secrets Manager `valueFrom`
- Health check: `GET /api/v1/actuator/health`
- Rolling deployment: min_healthy=50%, max_percent=200%
- Auto-scaling: CPU target 70%, min=1, max=4

### RDS PostgreSQL 16
- Instance class: `db.t3.micro`, Multi-AZ in production
- Storage: 20 GB gp3, encrypted with AWS-managed key
- Automated backups: 7-day retention
- Performance Insights enabled; Enhanced Monitoring (60s interval)
- Deletion protection enabled; final snapshot on destroy
- Credentials stored in Secrets Manager (auto-rotatable)

### ElastiCache Redis 7
- `cache.t3.micro`, single node (scale to cluster mode when needed)
- Private subnet group; in-transit encryption
- Used for: session caching, meal plan cache, rate limiting

### Secrets Manager
- `mealwise/db` — PostgreSQL host, port, dbname, username, password
- ECS task execution role has `secretsmanager:GetSecretValue` permission
- Secrets referenced via `valueFrom` in task definitions (never in plaintext env vars)

### CloudWatch & SNS
- Container Insights enabled on ECS cluster
- Log groups: `/ecs/mealwise-backend` and `/ecs/mealwise-frontend` (30-day retention)
- SNS topic `mealwise-alerts` with email subscription
- Alarms: ECS CPU >80%, ECS task count =0, RDS CPU >75%, ALB 5xx >10/min, ALB P99 latency >2s
- Dashboard: ECS CPU/Memory, ALB requests/5xx, RDS CPU/storage

---

## Traffic Flow

```
1. User in India -> DNS resolves mealwise.in via Route 53
2. Route 53 returns CloudFront IP (alias record)
3. CloudFront serves cached React SPA from S3 origin (edge cache hit)
4. React app makes API calls -> /api/* path
5. CloudFront forwards /api/* to ALB (no cache, AllViewer headers)
6. ALB routes /api/* to ECS backend target group (port 8080)
7. ECS backend container handles request -> queries RDS PostgreSQL
8. Frequently accessed data (menu, availability) served from Redis
9. Response flows back: ECS -> ALB -> CloudFront -> User
```

---

## Deployment Pipeline (GitHub Actions)

**Backend:**
1. Checkout -> Configure AWS credentials via OIDC (no long-lived keys)
2. `mvn package -DskipTests` -> Build Docker image
3. Push to ECR `mealwise-backend:{git_sha}`
4. `aws ecs update-service --force-new-deployment` -> rolling update

**Frontend:**
1. Checkout -> Node 20 setup
2. `npm ci && npm run build` -> static assets in `dist/`
3. `aws s3 sync dist/ s3://mealwise-frontend-prod --delete`
4. `aws cloudfront create-invalidation --paths "/*"` -> CDN flush

---

## Scaling Model

| Metric      | Scale-Out Trigger | Min Tasks | Max Tasks |
|-------------|-------------------|-----------|-----------|
| Backend CPU | > 70% for 3 min   | 1         | 4         |
| Frontend CPU| > 70% for 3 min   | 1         | 4         |

For 100 PGs / 3,000 residents: 2 backend tasks handle ~500 concurrent users comfortably at 1 vCPU/2 GB each.

---

## Cost Estimate (Monthly, USD)

> Baseline: 100 Paying-Guest properties, ~3,000 residents, ap-south-1 (Mumbai)

| Service                          | Config                        | Est. Cost |
|----------------------------------|-------------------------------|-----------|
| ECS Fargate — Backend            | 2 tasks x 1vCPU/2GB, 24x7    | $50       |
| ECS Fargate — Frontend           | 2 tasks x 0.25vCPU/512MB     | $10       |
| RDS PostgreSQL 16                | db.t3.micro, Multi-AZ        | $30       |
| ElastiCache Redis 7              | cache.t3.micro                | $15       |
| Application Load Balancer        | ~50 LCU                       | $20       |
| CloudFront                       | India traffic, PriceClass_200 | $10       |
| S3                               | Frontend assets + storage     | $2        |
| Route 53                         | Hosted zone + queries         | $1        |
| Secrets Manager                  | 2 secrets                     | $2        |
| CloudWatch                       | Logs, metrics, dashboard      | $5        |
| Data Transfer                    | Outbound to internet          | $10       |
| **TOTAL**                        |                               | **~$155/month** |

> Scale to 500 PGs: Upgrade RDS to `db.t3.small`, Redis to `cache.t3.small`, ECS max=8 -> ~$280/month

---

## Prerequisites

```bash
# 1. Create S3 bucket for Terraform state
aws s3 mb s3://mealwise-terraform-state --region ap-south-1
aws s3api put-bucket-versioning \
  --bucket mealwise-terraform-state \
  --versioning-configuration Status=Enabled

# 2. Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name mealwise-terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region ap-south-1

# 3. Register domain mealwise.in in Route 53 (or delegate NS records)

# 4. Create GitHub OIDC provider in IAM and mealwise-github-actions role
```

## Deployment

```bash
cd terraform/
terraform init
terraform plan -var="environment=prod" -out=tfplan
terraform apply tfplan
```
