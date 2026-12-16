# LinkedIn Post Draft (Kubernetes Lab)

## Option 1 (Recommended - concise and professional)

I just completed a hands-on Kubernetes lab where I built and deployed a containerized app on AWS from scratch.

What I worked on:
- Provisioned AWS infrastructure for a 3-node kubeadm Kubernetes cluster (1 control plane, 2 workers) using Terraform
- Configured the cluster with Ansible (containerd, kubeadm, kubelet, Calico networking)
- Verified cluster health with kubectl and explored core Kubernetes components
- Built container images with Docker Buildx and pushed them to Amazon ECR (private registry)
- Deployed Kubernetes manifests (Namespace, Pods, Services) and exposed the frontend app via NodePort
- Troubleshot real issues (Docker Buildx plugin issue and private ECR image pull authentication)

Tech stack: AWS (EC2, VPC, ECR), Terraform, Ansible, Kubernetes, Docker, kubectl, Linux (WSL2 Ubuntu)

I’m documenting every step so I can repeat the process and deepen my understanding of how infrastructure, containerization, and Kubernetes deployment fit together in a real DevOps workflow.

#Kubernetes #DevOps #AWS #Terraform #Ansible #Docker #ECR #CloudEngineering #LearningInPublic

---

## Option 2 (Short version)

Hands-on Kubernetes practice completed ✅

I built a 3-node kubeadm cluster on AWS using Terraform + Ansible, then deployed a containerized app on Kubernetes. I also built and pushed images to Amazon ECR, created an image pull secret for private registry access, and exposed the app through a NodePort service.

Great learning experience across infrastructure provisioning, Kubernetes operations, and troubleshooting.

#Kubernetes #AWS #DevOps #Terraform #Docker #Ansible

---

## Optional hashtags (pick 5-8)
#Kubernetes #DevOps #CloudEngineering #AWS #Terraform #Ansible #Docker #AmazonECR #Linux #LearningInPublic
