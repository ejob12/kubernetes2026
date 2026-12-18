locals {
  name = "lt-workstation-${var.student_name}"
}

# ── Ubuntu 24.04 LTS (Noble) from Canonical ──────────────────────────────────
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

# ── Network: one VPC and one public subnet just for this lab workstation ─────
resource "aws_vpc" "lab" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags                 = { Name = "${local.name}-vpc" }
}

resource "aws_internet_gateway" "lab" {
  vpc_id = aws_vpc.lab.id
  tags   = { Name = "${local.name}-igw" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.lab.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 1)
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags                    = { Name = "${local.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.lab.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.lab.id
  }

  tags = { Name = "${local.name}-public" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ── Firewall ─────────────────────────────────────────────────────────────────
resource "aws_security_group" "workstation" {
  name        = "${local.name}-sg"
  description = "LionTech cloud workstation for Lessons 1-3"
  vpc_id      = aws_vpc.lab.id
  tags        = { Name = "${local.name}-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.workstation.id
  cidr_ipv4         = var.allowed_cidr
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  description       = "SSH from your IP"
}

resource "aws_vpc_security_group_ingress_rule" "app_8080" {
  security_group_id = aws_security_group.workstation.id
  cidr_ipv4         = var.allowed_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
  description       = "Port 8080 from your IP (apps/UI/testing)"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.workstation.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Outbound internet (packages, Docker images, GitHub, AWS APIs)"
}

# ── SSH key: generated locally by Terraform, uploaded to AWS ─────────────────
resource "tls_private_key" "ssh" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "lab" {
  key_name   = "${local.name}-key"
  public_key = tls_private_key.ssh.public_key_openssh
}

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.ssh.private_key_openssh
  filename        = "${path.module}/../ansible/${local.name}.pem"
  file_permission = "0600"
}

# ── Cloud workstation EC2 instance ───────────────────────────────────────────
resource "aws_instance" "workstation" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.workstation.id]
  key_name               = aws_key_pair.lab.key_name

  root_block_device {
    volume_size = var.disk_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  metadata_options {
    http_tokens = "required"
  }

  tags = { Name = local.name, Role = "workstation" }
}

# ── Static Ansible inventory, written automatically ──────────────────────────
resource "local_file" "inventory" {
  filename        = "${path.module}/../ansible/inventory.ini"
  file_permission = "0644"
  content = templatefile("${path.module}/inventory.tftpl", {
    workstation = {
      name      = "workstation"
      public_ip = aws_instance.workstation.public_ip
    }
    key_file = abspath(local_sensitive_file.private_key.filename)
  })
}
