#!/usr/bin/env bash
# LionTech Academy · Kubernetes Lesson 3 (CI/CD)
# One command: create a Jenkins EC2 server with Terraform, then install Jenkins + CI/CD tools with Ansible.
#
#   ./startup.sh                 # uses your login name as the student name
#   ./startup.sh -n jdoe         # choose the name used in AWS resource names
#   ./startup.sh -r eu-north-1   # choose the AWS region
#
# When you finish the lab, run ./destroy.sh so AWS stops charging you.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
student="$(echo "${USER:-student}" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9-' | cut -c1-20)"
region="eu-north-1"

while getopts "n:r:h" opt; do
  case "$opt" in
    n) student="$OPTARG" ;;
    r) region="$OPTARG" ;;
    h) sed -n '2,12p' "$0"; exit 0 ;;
    *) exit 1 ;;
  esac
done
[ ${#student} -ge 2 ] || student="student"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
fail() { printf '\n\033[1;31mERROR: %s\033[0m\n' "$*" >&2; exit 1; }

step "Checking your tools"
for tool in terraform ansible-playbook aws curl; do
  command -v "$tool" >/dev/null 2>&1 || fail "$tool is not installed. See README.md / PREREQUISITES.md."
done
aws sts get-caller-identity --query Account --output text >/dev/null 2>&1 \
  || fail "The AWS CLI is not signed in. Run: aws configure"

step "Finding your public IP (only this IP can reach SSH and Jenkins UI)"
my_ip="$(curl -fsS https://checkip.amazonaws.com | tr -d '[:space:]')"
[ -n "$my_ip" ] || fail "Could not detect your public IP."
echo "Your IP: $my_ip"

cd "$here/terraform"
cat > terraform.tfvars <<VARS
region       = "$region"
student_name = "$student"
allowed_cidr = "$my_ip/32"
instance_type = "m7i-flex.large"
VARS

step "Creating the Jenkins server with Terraform (about 2 minutes)"
terraform init -input=false -upgrade >/dev/null
terraform apply -input=false -auto-approve

step "Installing Jenkins and CI/CD tools with Ansible (about 5-10 minutes)"
cd "$here/ansible"
ansible-playbook site.yml

step "Jenkins server is ready"
jenkins_ip="$(cd "$here/terraform" && terraform output -raw jenkins_public_ip)"
ssh_cmd="$(cd "$here/terraform" && terraform output -raw ssh_jenkins)"
cat <<DONE

  Jenkins URL:  http://$jenkins_ip:8080
  SSH:          $ssh_cmd

  Initial admin password (run on the Jenkins server):
    sudo cat /var/lib/jenkins/secrets/initialAdminPassword

  Important:
  - The kubeadm cluster must already exist before you run the deployment pipeline.
  - Allow the Jenkins server to reach the kubeadm API server (port 6443) in the Lesson 1 security group.
  - When you finish, run: ./destroy.sh
DONE
