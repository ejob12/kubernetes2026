# Lesson 3 · Jenkins CI/CD for the LTHMS App (kubeadm on AWS)

This lesson adds a **Jenkins CI/CD server** to the project so you can move from manual commands to an industry-style pipeline.

It is designed to work with the existing lessons in this repository:
- **Lesson 1** creates the kubeadm Kubernetes cluster on AWS (Terraform + Ansible)
- **Lesson 2** contains the LTHMS app manifests (Pods/Services) and image build scripts
- **Lesson 3** creates a Jenkins server and provides a `Jenkinsfile` pipeline to build, scan, push to ECR, and deploy to the kubeadm cluster

---

## 1. What this lesson creates

### AWS infrastructure (Terraform)
`lesson-03-jenkins-cicd/startup.sh` creates:
- 1 VPC + public subnet + internet gateway + route table
- 1 security group (SSH 22 + Jenkins UI 8080 from **your IP only**)
- 1 EC2 instance for Jenkins (`m7i-flex.large` by default, in `eu-north-1`)
- 1 Terraform-generated SSH key pair (local `.pem` saved in `ansible/`)

### Server configuration (Ansible)
Ansible installs/configures:
- Java 17 (required by Jenkins)
- Jenkins (service enabled and started)
- Docker (for building images)
- AWS CLI v2 (for ECR login/push)
- kubectl (for deploying to kubeadm cluster)
- Trivy (basic container image vulnerability scanning)
- Git, curl, jq, unzip, Python

---

## 2. Chronological workflow (recommended)

This is the order you should follow:

1. **Prepare / review configs**
   - Confirm region, instance types, and repo settings.
   - Make sure your AWS CLI is working.

2. **Create the kubeadm cluster first (Lesson 1)**
   - Jenkins needs a target cluster to deploy to.
   - Run Lesson 1 startup and confirm nodes are `Ready`.

3. **Create the Jenkins server (Lesson 3)**
   - Run this lesson's `startup.sh` to provision EC2 and install Jenkins/tools.

4. **Open Jenkins UI and do one-time setup**
   - Unlock Jenkins
   - Install suggested plugins
   - Create credentials (AWS + kubeconfig)
   - Create a Pipeline job that uses `lesson-03-jenkins-cicd/Jenkinsfile`

5. **Allow Jenkins to reach the kubeadm API server**
   - Lesson 1 allows Kubernetes API (`6443`) only from your laptop IP.
   - Add a rule so the Jenkins server can also reach the kubeadm control plane on port `6443`.

6. **Run the pipeline**
   - Build images
   - Scan images (Trivy)
   - Push images to ECR
   - Deploy manifests to kubeadm
   - Verify pods/services

7. **Clean up resources after practice**
   - Destroy Lesson 3 Jenkins server
   - Destroy Lesson 1 kubeadm cluster
   - (Optional) delete ECR repos when you no longer need them

---

## 3. Why this order matters (important)

- **Cluster before Jenkins deploy stage:** the pipeline’s deploy step uses `kubectl` against the kubeadm cluster. If the cluster does not exist, deployment fails.
- **Jenkins before pipeline execution:** the pipeline runs on the Jenkins server.
- **Security groups/network before deploy:** even if Jenkins and the cluster exist, Jenkins cannot deploy unless it can reach the Kubernetes API server (`6443`).

---

## 4. Prerequisites

### Local machine (where you run Terraform/Ansible)
- Terraform
- Ansible
- AWS CLI v2 (configured)
- curl

### AWS account
- Permissions to create EC2/VPC/SG/key pairs (for this lesson)
- Permissions to use ECR (for image push)
- Existing Lesson 1 permissions already used in this project

### Existing cluster
- Lesson 1 kubeadm cluster running and reachable
- Lesson 1 kubeconfig available (`lesson-01-kubeadm-cluster/kubeconfig`)

---

## 5. Step-by-step: create the Jenkins server

> Run these commands yourself. Review output after each step.

### Step A - Create Jenkins infrastructure + install tools

```bash
cd ~/kubernetes2026/lesson-03-jenkins-cicd
./startup.sh -n <yourname>
```

What this does:
- Creates `terraform/terraform.tfvars` with your public IP and region (`eu-north-1`)
- Runs `terraform init` and `terraform apply`
- Runs Ansible to install Jenkins and CI/CD tools

At the end, the script prints:
- Jenkins URL (`http://<jenkins-public-ip>:8080`)
- SSH command
- command to get the initial Jenkins admin password

### Step B - Get the Jenkins initial admin password

Use the SSH command printed by `startup.sh`, then run:

```bash
sudo cat /var/lib/jenkins/secrets/initialAdminPassword
```

Copy that password into the Jenkins web UI.

---

## 6. One-time Jenkins UI setup

Open the Jenkins URL in your browser:

```text
http://<JENKINS_PUBLIC_IP>:8080
```

Then:
1. Paste the initial admin password
2. Install **Suggested Plugins**
3. Create your admin user
4. Confirm the Jenkins URL

### Recommended plugins (minimum)
- Pipeline
- Git
- Credentials
- Credentials Binding
- Pipeline: Stage View (or Blue Ocean optional)

(Your Jenkins may already include many of these via suggested plugins.)

---

## 7. Jenkins credentials you must create (no secrets in Git)

Create these in Jenkins: **Manage Jenkins -> Credentials -> (Global) -> Add Credentials**

### A) AWS credentials (for ECR push)
- Kind: **Username with password**
- ID: `aws-ecr-creds`
- Username: your AWS Access Key ID
- Password: your AWS Secret Access Key

This matches the `Jenkinsfile` environment:
- `AWS_CREDENTIALS_ID = 'aws-ecr-creds'`

> Better production option: use an EC2 IAM Role attached to the Jenkins instance instead of static keys.

### B) kubeconfig file (for kubectl deploy to kubeadm)
- Kind: **Secret file**
- ID: `kubeadm-kubeconfig`
- File: upload your local `lesson-01-kubeadm-cluster/kubeconfig`

This matches the `Jenkinsfile` environment:
- `KUBECONFIG_CREDENTIALS_ID = 'kubeadm-kubeconfig'`

---

## 8. Network requirement: allow Jenkins to reach kubeadm API (port 6443)

This is a common real-world issue.

### Problem
Lesson 1 security group allows Kubernetes API (`6443`) only from **your laptop IP** (`allowed_cidr`).
Your Jenkins server has a different public IP, so the pipeline deploy stage will fail to connect to the cluster API.

### Fix (manual, quick learning path)
In AWS Console (EC2 -> Security Groups -> Lesson 1 nodes security group):
- Add inbound rule:
  - Type: Custom TCP
  - Port: `6443`
  - Source: `<JENKINS_PUBLIC_IP>/32`
  - Description: `Jenkins CI to kubeadm API`

### Better practice (recommended)
- Allow `6443` from the Jenkins security group (SG-to-SG rule) instead of public IPs.
- Use private networking/VPN/bastion patterns in production.

After you add the rule, test from Jenkins server:

```bash
# on your laptop
ssh -i lesson-03-jenkins-cicd/ansible/<your-jenkins-key>.pem ubuntu@<JENKINS_PUBLIC_IP>

# on Jenkins server (after uploading kubeconfig manually for a quick test) or via pipeline
kubectl --kubeconfig /path/to/kubeconfig get nodes
```

---

## 9. What the Jenkinsfile does

Pipeline file: `lesson-03-jenkins-cicd/Jenkinsfile`

### Pipeline stages
1. **Checkout**  
   Pulls the repo code from SCM.

2. **Set Build Metadata**  
   Sets image tag (Git short SHA by default) and computes ECR registry URL.

3. **Tool Check**  
   Verifies Docker, AWS CLI, kubectl, Trivy, Git are installed.

4. **Build Docker Images (LTHMS)**  
   Builds all 6 app images (`frontend` + 5 microservices) for `linux/amd64`.

5. **Trivy Scan (Optional)**  
   Scans built images for HIGH/CRITICAL vulnerabilities (non-blocking in this beginner pipeline).

6. **Push Images to ECR**  
   Logs in to ECR and pushes all images.

7. **Render & Deploy to kubeadm (Optional)**  
   - Renders manifests from `lesson-02-pods-services/templates` using the build tag and ECR registry
   - Ensures namespace exists
   - Recreates/updates ECR pull secret (token expires ~12 hours)
   - Applies namespace, pods, and services manifests
   - Shows pod/service status

8. **Post-Deploy Smoke Check**  
   Basic `kubectl` checks and a reminder of the NodePort URL.

### Pipeline parameters
- `AWS_REGION` (default `eu-north-1`)
- `IMAGE_TAG` (optional; defaults to Git short SHA)
- `K8S_NAMESPACE` (default `lthms`)
- `RUN_TRIVY_SCAN` (default `true`)
- `DEPLOY_TO_KUBEADM` (default `true`)

---

## 10. Create the Jenkins Pipeline job (UI)

1. Jenkins Dashboard -> **New Item**
2. Name: `lthms-kubeadm-cicd`
3. Type: **Pipeline**
4. In job config:
   - **Pipeline definition**: `Pipeline script from SCM`
   - **SCM**: Git
   - **Repository URL**: your GitHub repo URL
   - **Branch**: `*/main` (or your branch)
   - **Script Path**: `lesson-03-jenkins-cicd/Jenkinsfile`
5. Save
6. Click **Build Now**

> If your repo is private, add GitHub credentials in Jenkins and select them in the job.

---

## 11. First run checklist (common issues)

### A) Docker permission denied
- Symptom: Jenkins pipeline fails on `docker build` with permission denied on `/var/run/docker.sock`
- Fix: ensure `jenkins` user is in `docker` group and Jenkins was restarted (Ansible does this). Re-run Ansible if needed.

### B) Cannot connect to Kubernetes API
- Symptom: `kubectl get nodes` fails in pipeline
- Fixes:
  - `kubeadm-kubeconfig` credential uploaded correctly
  - kubeadm cluster is running
  - Lesson 1 SG allows port `6443` from Jenkins server IP/SG

### C) ECR push unauthorized
- Symptom: login/push to ECR fails
- Fixes:
  - AWS credential ID matches `aws-ecr-creds`
  - IAM permissions include ECR push/pull actions
  - region is `eu-north-1`

### D) Pods `ImagePullBackOff`
- Symptom: manifests apply but pods cannot pull image
- Fixes:
  - ECR secret refreshed (pipeline does this)
  - image tag exists in ECR
  - node has internet/NAT path (Lesson 1 setup does)

---

## 12. DevOps practices included (and what to add next)

### Included now
- **Infrastructure as Code**: Terraform + Ansible
- **CI/CD pipeline as code**: Jenkinsfile in Git
- **Immutable build metadata**: Git SHA image tag
- **Container image scanning**: Trivy stage
- **Secrets management (basic)**: Jenkins credentials (not hardcoded in repo)
- **Automated deploy + smoke checks**: kubectl apply + status checks
- **Cost control**: destroy scripts for AWS resources

### Good next improvements (industry standard)
- Use **Jenkins agents** (not builds on controller)
- Use **EC2 IAM Role** / OIDC instead of static AWS keys
- Add **SonarQube** stage and quality gate
- Add **JUnit/test** stage for app services
- Use **GitOps** (Argo CD) instead of direct `kubectl apply` from Jenkins
- Use **Helm** charts / Kustomize overlays per environment
- Add **manual approval** for production
- Add **Slack/Email** notifications
- Push provenance/SBOM and sign images (supply-chain security)

---

## 13. Cleanup (stop AWS billing)

### Destroy Jenkins server (Lesson 3)
```bash
cd ~/kubernetes2026/lesson-03-jenkins-cicd
./destroy.sh
```

### Destroy kubeadm cluster (Lesson 1)
```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./destroy.sh
```

### Optional: delete ECR images/repos
```bash
cd ~/kubernetes2026/lthms
./cleanup-registries.sh
```

Always verify in AWS Console (`eu-north-1`) that EC2 instances are terminated.

---

## 14. Interview explanation (how to describe this professionally)

Use this as a short, honest way to explain your work in interviews.

### Sample answer

"In our Kubernetes lab/project, some tasks were initially done manually (running Docker, AWS CLI, kubectl, and Terraform commands step by step). I documented the process and then helped automate it using a CI/CD pipeline with Jenkins. I provisioned a Jenkins server on AWS using Terraform and Ansible, configured Jenkins credentials securely, and created a Jenkinsfile pipeline that builds Docker images, scans them with Trivy, pushes them to Amazon ECR, and deploys the application to a kubeadm Kubernetes cluster using kubectl. This reduced manual errors, made deployments repeatable, and gave the team a clearer, industry-standard workflow."

### Key points to highlight (only if you can explain them)

- **Manual to automated:** started with manual commands to understand the workflow, then automated with Jenkins.
- **Infrastructure as Code:** used Terraform/Ansible to provision and configure servers consistently.
- **CI/CD as code:** pipeline definition stored in a `Jenkinsfile` in Git.
- **Security basics:** secrets stored in Jenkins credentials (not hardcoded in Git).
- **DevOps workflow:** build -> scan -> push -> deploy -> verify.
- **Troubleshooting:** handled real issues (Buildx plugin issue, private ECR image pull authentication, network access to Kubernetes API). 

### Tip for interviews
Be specific about what *you* did and what the *lab/team setup* did. For example: "I configured..." / "I wrote..." / "I troubleshot..." is stronger than only saying "we used...".
