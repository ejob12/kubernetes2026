output "workstation_public_ip" {
  description = "Public IP of the cloud workstation."
  value       = aws_instance.workstation.public_ip
}

output "ssh_command" {
  description = "SSH command to log into the cloud workstation."
  value       = "ssh -i ${abspath(local_sensitive_file.private_key.filename)} ubuntu@${aws_instance.workstation.public_ip}"
}

output "instance_id" {
  description = "EC2 instance ID of the workstation."
  value       = aws_instance.workstation.id
}

output "inventory_file" {
  description = "Path to the generated Ansible inventory."
  value       = abspath(local_file.inventory.filename)
}
