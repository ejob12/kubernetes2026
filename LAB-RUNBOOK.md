# Kubernetes Lab Runbook (Lesson 1 + Lesson 2)

This runbook documents the hands-on workflow completed in this repository so you can repeat the exercise again from start to finish.

**Repository:** `kubernetes2026` (LionTech Academy Kubernetes lab)  
**Working directory:** `/home/hp/kubernetes2026`  
**Lessons covered:**  
- Lesson 1: Build a kubeadm Kubernetes cluster on AWS (Terraform + Ansible)
- Lesson 2: Build/push LTHMS images to Amazon ECR and deploy/expose the frontend on Kubernetes

> Important: This lab creates real AWS resources (EC2, VPC, security group, key pair, etc.). Always run the destroy step at the end to stop AWS charges.

---

## 1. Lab settings used in this run

These are the values/configuration choices used during this practice run:

- **AWS region:** `eu-north-1`
- **Control plane instance type:** `m7i-flex.large`
- **Worker node instance type:** `t3.small`
- **Worker count:** `2`
- **Key pair:** Terraform-generated key pair (saved locally by Terraform/Ansible)
- **Image registry used for Lesson 2:** Amazon ECR (private registry), not Docker Hub
- **ECR image tag:** `1.0.0`
- **Kubernetes namespace for app:** `lthms`
- **Frontend NodePort:** `30080`

Files updated for this setup (already in this repo):
- `lesson-01-kubeadm-cluster/terraform/variables.tf`
- `lesson-01-kubeadm-cluster/terraform/terraform.tfvars.example`
- `lesson-01-kubeadm-cluster/startup.sh`
- `lesson-01-kubeadm-cluster/README.md`
- `PREREQUISITES.md`
- `lthms/build-push.sh`
- `lthms/cleanup-registries.sh`

---

## 2. What you build (architecture summary)

### Lesson 1 (Infrastructure + Kubernetes cluster)
`startup.sh` automates:
1. Terraform creates AWS infrastructure (VPC, subnet, security group, EC2 instances, SSH key, etc.)
2. Terraform generates Ansible inventory
3. Ansible installs containerd/kubeadm/kubelet/kubectl and bootstraps Kubernetes
4. Calico is installed for pod networking
5. A kubeconfig file is saved locally for `kubectl`

### Lesson 2 (Application packaging and deployment)
1. Build LTHMS container images with Docker Buildx
2. Push images to Amazon ECR
3. Generate Kubernetes manifests with your ECR image URLs
4. Create ECR pull secret in Kubernetes (for private image pulls)
5. Deploy Kubernetes YAML manifests (namespace, pods, services)
6. Expose frontend via NodePort and access it from browser

---

## 3. Prerequisites (before starting)

You need:
- Linux/WSL2 terminal (this run was on WSL2 Ubuntu)
- Git
- Terraform
- Ansible
- AWS CLI v2
- kubectl
- curl
- Docker Engine/Desktop + Docker Buildx
- AWS credentials configured for the target AWS account
- Permissions for EC2/VPC (Lesson 1) and ECR (Lesson 2)

> Do not share or commit secrets (AWS secret keys, tokens, private keys).

---

## 4. Step 1 - Preflight: check local tools

Run these commands to confirm required tools are installed:

```bash
cd ~/kubernetes2026
terraform version
ansible-playbook --version
aws --version
kubectl version --client
curl --version | head -n 1
```

### What to expect
- Terraform installed (>= 1.6 recommended by project)
- Ansible installed
- AWS CLI v2 installed
- kubectl installed
- curl installed

If any command fails with `command not found`, install/fix that tool before continuing.

---

## 5. Step 2 - Preflight: confirm AWS CLI identity and region

These commands confirm which AWS account/profile/region your terminal is using.

```bash
echo "AWS_PROFILE=${AWS_PROFILE:-(not set)}"
echo "AWS_DEFAULT_PROFILE=${AWS_DEFAULT_PROFILE:-(not set)}"
echo "AWS_REGION=${AWS_REGION:-(not set)}"
echo "AWS_DEFAULT_REGION=${AWS_DEFAULT_REGION:-(not set)}"
aws configure list
aws sts get-caller-identity
```

### What to look for
- `aws configure list` shows a region (this run used `eu-north-1`)
- `aws sts get-caller-identity` returns your AWS account/identity (confirms credentials work)

**Note:** `get-caller-identity` is read-only but returns account-identifying info (Account/ARN). Avoid posting it publicly.

---

## 6. Step 3 - Preflight: confirm EC2 instance types are available in `eu-north-1`

This prevents Terraform failures due to unsupported instance types in the region.

```bash
aws ec2 describe-instance-type-offerings \
  --location-type region \
  --filters Name=location,Values=eu-north-1 Name=instance-type,Values=m7i-flex.large,t3.small \
  --region eu-north-1 \
  --output table
```

### What to expect
Both instance types should appear:
- `m7i-flex.large`
- `t3.small`

---

## 7. Step 4 - Understand Lesson 1 automation before running it

Script: `lesson-01-kubeadm-cluster/startup.sh`

### What `startup.sh` does
1. Reads options (`-n` name, `-r` region, `-w` worker count)
2. Checks required tools (`terraform`, `ansible-playbook`, `aws`, `kubectl`, `curl`)
3. Verifies AWS credentials (`aws sts get-caller-identity`)
4. Detects your public IP (`curl https://checkip.amazonaws.com`) and uses it as `allowed_cidr` (`/32`)
5. Writes `terraform/terraform.tfvars` (region, student name, allowed CIDR, worker count)
6. Runs Terraform (`init` + `apply -auto-approve`) to create AWS infrastructure
7. Runs Ansible (`ansible-playbook site.yml`) to configure Kubernetes
8. Prints cluster access info and reminds you to destroy resources

### Important notes
- This creates **real AWS resources** and starts billing.
- Terraform apply runs with `-auto-approve` in the script (no confirmation prompt).
- If your public IP changes later, SSH/API/NodePort access may break until firewall is updated.

---

## 8. Step 5 - Run Lesson 1 (create the cluster)

Choose a short lowercase name (letters/numbers/hyphens), then run:

```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./startup.sh -n <yourname>
```

Example:

```bash
./startup.sh -n lionel
```

### Expected result
- Terraform creates EC2/VPC/security group/key pair etc.
- Ansible configures the cluster
- Final output shows nodes ready and a message like `Your cluster is ready`

---

## 9. Step 6 - Verify the Kubernetes cluster

After startup completes, verify from your laptop:

```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
export KUBECONFIG=$PWD/kubeconfig
kubectl config current-context
kubectl get nodes -o wide
```

### Expected result
- Context: `liontech-lesson1`
- 3 nodes in `Ready` state:
  - `control-plane`
  - `worker-1`
  - `worker-2`

Optional checks:

```bash
kubectl get pods -A
kubectl get namespaces
```

---

## 10. Step 7 - (Optional) quick scheduling test (Lesson 1 practice)

Create a test deployment:

```bash
kubectl create deployment hello --image=nginx --replicas=3
kubectl get pods -o wide
```

Cleanup test deployment:

```bash
kubectl delete deployment hello
kubectl get pods
```

---

## 11. Lesson 2 Preflight - check Docker and Buildx

Lesson 2 builds container images and pushes them to a registry. Docker and Buildx must work.

```bash
docker --version
docker buildx version
docker info --format 'ServerVersion={{.ServerVersion}}  OSType={{.OSType}}  Arch={{.Architecture}}'
```

### Issue encountered in this run (and fix)
`docker buildx version` failed with `unknown command: docker buildx` even though Buildx packages/files existed.

A working fix was to move the old user plugin out of the way:

```bash
mv ~/.docker/cli-plugins/docker-buildx ~/.docker/cli-plugins/docker-buildx.bak
docker buildx version
```

If the file was already moved, `mv` may report `No such file or directory`; that is harmless if `docker buildx version` works afterward.

---

## 12. Lesson 2 Step 2 - Build and push images to Amazon ECR (ECR only)

This project’s script can push to Docker Hub, ECR, or both. In this run we used **ECR only**.

From the `lthms` directory:

```bash
cd ~/kubernetes2026/lthms
./build-push.sh --no-dockerhub
```

### What this command does
- Verifies Docker/Buildx and AWS credentials
- Detects AWS account/region (uses your AWS CLI region; this run used `eu-north-1`)
- Creates ECR repositories if needed
- Logs Docker into ECR
- Builds 6 images (`frontend` + 5 services) for `linux/amd64`
- Pushes images to ECR
- Generates Lesson 2 manifests in `lesson-02-pods-services/manifests` pointing to ECR

### Expected result
A success message listing pushed images like:

`<account-id>.dkr.ecr.eu-north-1.amazonaws.com/lthms-frontend:1.0.0` (and 5 service images)

The script also prints a reminder to run `./ecr-pull-secret.sh` (required for private ECR pulls).

---

## 13. Lesson 2 Step 3 - Allow the cluster to pull from private ECR

Because ECR is private, the cluster needs image pull credentials.

```bash
cd ~/kubernetes2026/lthms
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
./ecr-pull-secret.sh
```

### What this script does
- Reads `.registry.env` (created by build-push)
- Creates namespace `lthms` if needed
- Creates/updates Kubernetes secret `ecr-pull` (docker-registry secret)
- Patches `default` ServiceAccount in `lthms` to use `imagePullSecrets`
- Prints confirmation

### Important note
ECR login tokens expire after about **12 hours**. If image pulls fail later, rerun:

```bash
cd ~/kubernetes2026/lthms
./ecr-pull-secret.sh
```

---

## 14. Lesson 2 Step 4 - Deploy the frontend Pod and expose it via NodePort

### 14.1 Set context and namespace
```bash
cd ~/kubernetes2026/lesson-02-pods-services
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
kubectl config current-context
kubectl apply -f manifests/00-namespace.yaml
kubectl config set-context --current --namespace=lthms
kubectl get namespaces
```

### 14.2 Deploy the frontend Pod
```bash
kubectl apply -f manifests/10-frontend-pod.yaml
kubectl get pods -o wide -w
```

Wait until `frontend` is `Running` (`1/1`), then press `Ctrl+C` to stop watching.

### 14.3 Expose the app via NodePort (using Lesson 2 manifests)
```bash
kubectl apply -f manifests/20-services.yaml
kubectl get svc frontend -o wide
kubectl get svc
```

### What this creates
- `frontend` Service of type `NodePort`
- NodePort `30080` -> Service port `80` -> container port `8080`
- ClusterIP services for backend microservices (used when backend Pods are deployed)

---

## 15. Access the app from the internet (browser)

Get a worker node public IP (from Terraform outputs):

```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster/terraform
terraform output worker_public_ips
```

Then open in your browser:

```text
http://<WORKER_PUBLIC_IP>:30080
```

### Notes
- Use `http` (not `https`)
- The port is `30080`
- The Lesson 1 security group allows NodePort access only from your public IP (`/32`) detected during startup
- If your IP changed, rerun `./startup.sh` in Lesson 1 (or update security rules appropriately)

In this run, the frontend was exposed and accessible via NodePort.

---

## 16. (Optional but recommended) Deploy the rest of Lesson 2 app components

To make the full app work (not just the frontend page), deploy backend Pods:

```bash
cd ~/kubernetes2026/lesson-02-pods-services
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
kubectl apply -f manifests/11-backend-pods.yaml
kubectl get pods -o wide
kubectl get svc
kubectl get endpointslices
```

Then refresh the browser and test the app pages.

Lesson 2 also includes extra learning manifests:
- `manifests/examples/30-toolbox-pod.yaml` (DNS/service testing from inside cluster)
- `manifests/examples/31-sidecar-pod.yaml` (multi-container pod)
- `manifests/examples/32-dev-namespace.yaml` (namespace isolation)

---

## 17. Troubleshooting notes (from this workflow)

### Docker Buildx missing
- Symptom: `docker: unknown command: docker buildx`
- Fix used: move old `~/.docker/cli-plugins/docker-buildx` aside and recheck `docker buildx version`

### `ImagePullBackOff` / `ErrImagePull` (ECR)
- Cause: cluster cannot pull private ECR image
- Fix: run `./lthms/ecr-pull-secret.sh` (and ensure AWS CLI credentials are valid)

### NodePort not reachable
- Check service: `kubectl get svc frontend -o wide`
- Use worker public IP and `http://<ip>:30080`
- Confirm your current public IP is allowed (Lesson 1 security group uses your `/32` IP)

### Pods pending / cluster issues
- Check nodes: `kubectl get nodes -o wide`
- Check system pods: `kubectl get pods -A`
- Check pod details/events: `kubectl describe pod <pod-name> -n lthms`

---

## 18. Cleanup (VERY IMPORTANT - stop AWS billing)

When finished, destroy the Lesson 1 AWS infrastructure.

### 18.1 Delete Lesson 2 Kubernetes resources (optional but clean)
```bash
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
kubectl config set-context --current --namespace=default
kubectl delete namespace lthms lthms-dev --ignore-not-found
```

### 18.2 Destroy AWS resources created by Lesson 1
```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./destroy.sh
```

- `destroy.sh` asks you to type `destroy` to confirm.
- It runs Terraform destroy and removes local kubeconfig/inventory/key files for the lesson.

### 18.3 Verify cleanup
- Terraform should finish with destroyed resources
- Check AWS EC2 console in `eu-north-1` to confirm no lesson instances remain running

### 18.4 Optional: ECR cleanup (only when you no longer need images)
If you want to delete ECR repositories/images later:

```bash
cd ~/kubernetes2026/lthms
./cleanup-registries.sh
```

This deletes the LTHMS ECR repositories (after confirmation). Only do this when you are done with lessons that reuse these images.

---

## 19. Quick command summary (minimum path)

```bash
# Preflight
cd ~/kubernetes2026
terraform version
ansible-playbook --version
aws --version
kubectl version --client
docker --version
docker buildx version

# Lesson 1
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./startup.sh -n <yourname>
export KUBECONFIG=$PWD/kubeconfig
kubectl get nodes -o wide

# Lesson 2 (ECR only)
cd ~/kubernetes2026/lthms
./build-push.sh --no-dockerhub
./ecr-pull-secret.sh

# Deploy + expose
cd ~/kubernetes2026/lesson-02-pods-services
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
kubectl apply -f manifests/00-namespace.yaml
kubectl config set-context --current --namespace=lthms
kubectl apply -f manifests/10-frontend-pod.yaml
kubectl apply -f manifests/20-services.yaml
kubectl get svc frontend -o wide

# Get public IP
cd ~/kubernetes2026/lesson-01-kubeadm-cluster/terraform
terraform output worker_public_ips

# Destroy (stop billing)
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./destroy.sh
```

---

## 20. What this lab demonstrates (learning outcomes)

By completing this workflow, you practiced:
- Reading and adapting infrastructure/project configuration safely
- Using Terraform + Ansible to provision and configure a kubeadm cluster on AWS
- Verifying AWS CLI identity/region and EC2 instance type availability
- Building and pushing container images to Amazon ECR
- Generating Kubernetes manifests and deploying Pods/Services
- Exposing an app via Kubernetes NodePort and validating access
- Troubleshooting Buildx and private image pull (ECR secret) issues
- Cleaning up cloud resources to control cost
