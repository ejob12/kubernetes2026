output "jenkins_public_ip" {
  description = "Public IP of the Jenkins server."
  value       = aws_instance.jenkins.public_ip
}

output "jenkins_url" {
  description = "Jenkins web UI URL."
  value       = "http://${aws_instance.jenkins.public_ip}:8080"
}

output "ssh_jenkins" {
  description = "SSH command for the Jenkins server."
  value       = "ssh -i ${abspath(local_sensitive_file.private_key.filename)} ubuntu@${aws_instance.jenkins.public_ip}"
}

output "inventory_file" {
  description = "Path to the generated Ansible inventory."
  value       = abspath(local_file.inventory.filename)
}

output "next_step" {
  description = "What to do after Terraform."
  value       = "cd ../ansible && ansible-playbook site.yml"
}
