# Resume / LinkedIn Profile Notes (Kubernetes Hands-On Lab)

Use these as **honest, skills-based** bullets. Adjust wording to match your role (student, junior DevOps engineer, cloud engineer, etc.).

## Resume bullet points (project / hands-on experience)

- Built a 3-node Kubernetes cluster on AWS (1 control plane, 2 worker nodes) using **Terraform** for infrastructure provisioning and **Ansible** for cluster configuration (kubeadm, containerd, kubelet, Calico).
- Configured and validated cluster access using **kubectl** (kubeconfig context, node health checks, namespace and pod inspection).
- Containerized and prepared application images with **Docker Buildx**, then pushed images to **Amazon ECR** using AWS CLI authentication.
- Deployed Kubernetes resources from YAML manifests (**Namespace, Pods, Services**) and exposed an application externally using a **NodePort** service.
- Implemented private registry access in Kubernetes by creating an **ECR image pull secret** and attaching it to a namespace ServiceAccount.
- Troubleshot deployment/setup issues including Docker Buildx plugin configuration and ECR image pull authentication errors.
- Practiced cost-aware cloud operations by destroying lab infrastructure after validation using Terraform-driven cleanup scripts.

## Short LinkedIn "About" / profile summary lines

- Hands-on practice with Kubernetes on AWS, including cluster provisioning (Terraform + Ansible), container image delivery (Docker + ECR), and application deployment using kubectl and YAML manifests.
- Building practical DevOps skills through end-to-end labs: infrastructure setup, Kubernetes operations, troubleshooting, and resource cleanup.

## Skills section keywords (only include what you can explain)

- Kubernetes (kubeadm, Pods, Services, Namespaces, kubectl)
- AWS (EC2, VPC, ECR, IAM/AWS CLI)
- Terraform
- Ansible
- Docker / Docker Buildx
- Linux (Ubuntu/WSL2)
- YAML
- Troubleshooting
- Git/GitHub

## Interview talking points (be ready to explain)

- Difference between a **Pod** and a **Deployment**
- What a **Service** does, and why NodePort was used in the lab
- Why a private registry (ECR) needs an image pull secret
- What Terraform did vs what Ansible did in the workflow
- How you verified the cluster was healthy (`kubectl get nodes`, pods, namespaces)
- How you controlled AWS cost (destroying resources after the lab)
