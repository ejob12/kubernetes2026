# Cloud Workstation for Lessons 1-3

This folder provisions an Ubuntu cloud workstation so you can run the full workflow from the cloud instead of your local Ubuntu machine.

The workstation is created with Terraform and configured with Ansible. It includes the tools needed for:

- **Lesson 1:** kubeadm cluster on AWS (Terraform, Ansible, AWS CLI, kubectl)
- **Lesson 2:** build/push LTHMS images to ECR and deploy with kubectl (Docker, Buildx, AWS CLI, kubectl)
- **Lesson 3:** Jenkins CI/CD lab artifacts and tools (Terraform, Ansible, AWS CLI, kubectl, curl, git)

Terraform outputs the SSH login command for the new server.

---

## 1. What this folder creates

### AWS resources
- 1 Ubuntu 24.04 LTS EC2 instance
- Instance type: **`m7i-flex.large`**
- Region: **`eu-north-1`** by default
- VPC + public subnet
- Internet gateway + route table
- Security group:
  - inbound **SSH 22** from your public IP
  - inbound **8080/TCP** from your public IP (as requested, for apps/UI/testing)
  - outbound all traffic (package installs, GitHub, AWS APIs, Docker registries)
- Terraform-generated SSH key pair
- Local `.pem` file saved in `ansible/`
- Ansible inventory file generated automatically

### Tools installed by Ansible
- Terraform
- Ansible
- AWS CLI v2
- kubectl
- Docker Engine
- Docker Buildx plugin
- Docker Compose plugin
- Trivy
- Git, curl, wget, jq, unzip, Python, SSH tools

---

## 2. Important concepts (beginner-friendly)

### Why use a cloud workstation?
Instead of running Terraform/Ansible/kubectl/Docker from your laptop/local Ubuntu server, you run them from an EC2 instance in AWS. This is closer to a real DevOps environment, where engineers often use a jump box, bastion host, or CI runner to manage infrastructure.

### Why port 8080 is open
You requested port **8080** in the security group. This can be useful for testing an app or Jenkins UI from your browser. It is restricted to your public IP only.

### IP access note (very important)
Lesson 1 and Lesson 3 scripts detect the public IP of the machine where you run them.

If you run `startup.sh` from the cloud workstation:
- the kubeadm/Jenkins security groups will allow the **cloud workstation's public IP**
- SSH/kubectl access from the workstation will work
- browser access from your laptop may not work unless your laptop IP is also allowed

This is normal and is a good lesson in cloud networking.

---

## 3. Step-by-step setup

### Step A - Run this from your local machine

You need Terraform, Ansible, AWS CLI, and curl installed locally.

```bash
cd ~/kubernetes2026/terraform-lesson-03-server
./startup.sh -n <yourname>
```

Example:

```bash
./startup.sh -n ejobcloudengineer
```

### What `startup.sh` does
1. Detects your public IP
2. Writes `terraform/terraform.tfvars`
3. Runs `terraform init` and `terraform apply`
4. Runs Ansible to install all tools
5. Prints the public IP and SSH command

### Expected result
You should see:

```text
Cloud workstation is ready

  Public IP:  ...
  SSH:        ssh -i ... ubuntu@...
```

Copy the SSH command.

---

## 4. Terraform SSH output

You can also get the SSH command directly from Terraform:

```bash
cd ~/kubernetes2026/terraform-lesson-03-server/terraform
terraform output -raw ssh_command
```

Expected output:

```text
ssh -i /home/hp/kubernetes2026/terraform-lesson-03-server/ansible/<name>.pem ubuntu@<public-ip>
```

Use that command to log into the workstation:

```bash
ssh -i /home/hp/kubernetes2026/terraform-lesson-03-server/ansible/<name>.pem ubuntu@<public-ip>
```

---

## 5. First login to the cloud workstation

After SSH login:

```bash
whoami
hostname
terraform version
ansible-playbook --version
aws --version
kubectl version --client
docker --version
docker buildx version
docker compose version
trivy --version
git --version
```

All commands should work.

If `docker buildx version` fails, confirm the plugin is installed:

```bash
dpkg -l | grep docker-buildx-plugin
docker buildx version
```

---

## 6. Configure AWS credentials on the workstation

The workstation needs AWS credentials to run Lesson 1, Lesson 2, and Lesson 3.

### Option A - AWS CLI configure (simple lab option)

```bash
aws configure
```

You will be asked for:
- AWS Access Key ID
- AWS Secret Access Key
- Default region name: enter `eu-north-1`
- Default output format: enter `json`

Verify:

```bash
aws sts get-caller-identity
aws configure get region
```

Expected:
- `get-caller-identity` returns your IAM identity/account
- region returns `eu-north-1`

### Option B - IAM role (better production practice)

For a professional setup, attach an IAM role to the workstation EC2 instance instead of static access keys. This lab uses `aws configure` for simplicity. In real environments, use IAM roles or SSO.

Never paste AWS secrets into Git, shell history logs shared publicly, or chat.

---

## 7. Clone the repository on the workstation

```bash
cd ~
git clone https://github.com/ejob12/kubernetes2026.git
cd kubernetes2026
git status
```

If using a private repo, configure GitHub credentials/token appropriately.

---

## 8. Run Lesson 1 from the cloud workstation

Lesson 1 creates the kubeadm cluster.

```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster
./startup.sh -n <yourname>
```

After it finishes:

```bash
export KUBECONFIG=$PWD/kubeconfig
kubectl config current-context
kubectl get nodes -o wide
```

Expected:
- context: `liontech-lesson1`
- 3 nodes `Ready`

Optional test:

```bash
kubectl create deployment hello --image=nginx --replicas=3
kubectl get pods -o wide
kubectl delete deployment hello
```

Important: Lesson 1 will allow SSH/API/NodePort access from the **workstation's public IP** because that is where the script runs.

---

## 9. Run Lesson 2 from the cloud workstation

Lesson 2 builds/pushes LTHMS images to ECR and deploys Kubernetes manifests.

### Step A - Docker check

```bash
docker --version
docker buildx version
docker info --format 'ServerVersion={{.ServerVersion}}  OSType={{.OSType}}  Arch={{.Architecture}}'
```

### Step B - Build and push to ECR only

```bash
cd ~/kubernetes2026/lthms
./build-push.sh --no-dockerhub
```

### Step C - Allow the cluster to pull from private ECR

```bash
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
./ecr-pull-secret.sh
```

### Step D - Deploy frontend and expose it

```bash
cd ~/kubernetes2026/lesson-02-pods-services
export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
kubectl apply -f manifests/00-namespace.yaml
kubectl config set-context --current --namespace=lthms
kubectl apply -f manifests/10-frontend-pod.yaml
kubectl apply -f manifests/20-services.yaml
kubectl get pods -o wide
kubectl get svc frontend -o wide
```

Get Node IP:

```bash
cd ~/kubernetes2026/lesson-01-kubeadm-cluster/terraform
terraform output worker_public_ips
```

Open in browser from an allowed IP:

```text
http://<worker-public-ip>:30080
```

If it does not open from your laptop, the Lesson 1 security group may only allow the workstation IP. Add your laptop IP to the security group for port 30080.

---

## 10. Run Lesson 3 (Jenkins CI/CD) from the cloud workstation

Lesson 3 creates a Jenkins server and deploys through a Jenkins pipeline.

### Step A - Create the Jenkins server

```bash
cd ~/kubernetes2026/lesson-03-jenkins-cicd
./startup.sh -n <yourname>
```

### Step B - Get Jenkins URL and SSH command

It is printed at the end, or run:

```bash
cd terraform
terraform output jenkins_url
terraform output -raw ssh_jenkins
```

### Step C - Configure Jenkins UI

1. Open Jenkins URL from a browser that is allowed by the Jenkins security group.
2. Unlock Jenkins using the initial admin password.
3. Install suggested plugins.
4. Add Jenkins credentials:
   - `aws-ecr-creds` (AWS credentials for ECR)
   - `kubeadm-kubeconfig` (secret file: `lesson-01-kubeadm-cluster/kubeconfig`)
5. Create a Pipeline job using:
   - Script path: `lesson-03-jenkins-cicd/Jenkinsfile`

### Step D - Network requirement

The Jenkins server must be allowed to reach the kubeadm API server on port 6443. Add a rule in Lesson 1's node security group:

- port 6443
- source: Jenkins public IP /32 or Jenkins security group

Without this, the pipeline build/push may work but deployment will fail.

---

## 11. Cleanup order (stop AWS billing)

Important: clean up in reverse order.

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

### Optional: delete ECR repositories

```bash
cd ~/kubernetes2026/lthms
./cleanup-registries.sh
```

### Destroy this cloud workstation

From your local machine:

```bash
cd ~/kubernetes2026/terraform-lesson-03-server
./destroy.sh
```

Verify in AWS Console (`eu-north-1`) that no lab EC2 instances remain.

---

## 12. Estimated cost

You may have multiple EC2 instances running if you do lessons together:

- Lesson 1 cluster: 3 instances (`m7i-flex.large` + 2 × `t3.small`)
- Lesson 3 Jenkins server: 1 × `m7i-flex.large`
- This cloud workstation: 1 × `m7i-flex.large`

Always destroy resources when finished.

---

## 13. Troubleshooting

### Cannot SSH into workstation
- Check your current public IP changed.
- The SG allows SSH only from the IP detected during startup.
- Update the SG rule or rerun with the correct IP.

### Docker permission denied
- Log out and back in after Ansible adds `ubuntu` to the `docker` group:
  ```bash
  exit
  # SSH again
  docker info
  ```

### AWS credentials not working
```bash
aws sts get-caller-identity
aws configure get region
```

### kubectl cannot reach cluster
- Confirm kubeconfig:
  ```bash
  export KUBECONFIG=~/kubernetes2026/lesson-01-kubeadm-cluster/kubeconfig
  kubectl get nodes
  ```
- Check security group allows port 6443 from your current machine/Jenkins server.

### Browser cannot open NodePort/Jenkins UI
- Check you are using `http`, not `https`.
- Check your laptop IP is allowed in the relevant security group.
- Check the service:
  ```bash
  kubectl get svc -A
  ```
