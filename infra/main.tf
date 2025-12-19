############################################################
# main.tf - Terraform template for Wiz GCP exercise
# Author: Iacopo Cordaro
# Purpose: Deploy VPC, GKE cluster, VM with MongoDB, and GCS bucket
############################################################

# ----------------------------------------------------------
# VPC and Subnet
# ----------------------------------------------------------
resource "google_compute_network" "wiz_vpc" {
  name                    = "wiz-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "wiz_private_subnet" {
  name          = "wiz-private-subnet"
  ip_cidr_range = "10.0.0.0/16"
  region        = var.region
  network       = google_compute_network.wiz_vpc.id
}

# ----------------------------------------------------------
# GKE Autopilot Cluster (private nodes)
# ----------------------------------------------------------
resource "google_container_cluster" "wiz_gke" {
  name     = var.cluster_name
  location = var.region

  network    = google_compute_network.wiz_vpc.id
  subnetwork = google_compute_subnetwork.wiz_private_subnet.id

  enable_autopilot = true   # Autopilot mode simplifies node management

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = false
    master_ipv4_cidr_block  = "172.16.0.0/28"
  }

  ip_allocation_policy {}
}

# ----------------------------------------------------------
# VM with outdated Linux + MongoDB
# ----------------------------------------------------------
resource "google_compute_instance" "wiz_vm" {
  name         = var.vm_name
  machine_type = "e2-small"
  zone         = "${var.region}-b"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-1804-lts" # Outdated OS image
    }
  }

  network_interface {
    network    = google_compute_network.wiz_vpc.id
    subnetwork = google_compute_subnetwork.wiz_private_subnet.id
    access_config {} # Assigns public IP
  }

  metadata_startup_script = <<-EOT
    #!/bin/bash
    apt-get update
    apt-get install -y wget gnupg
    wget -qO - https://www.mongodb.org/static/pgp/server-4.2.asc | apt-key add -
    echo "deb [ arch=amd64 ] https://repo.mongodb.org/apt/ubuntu bionic/mongodb-org/4.2 multiverse" | tee /etc/apt/sources.list.d/mongodb-org-4.2.list
    apt-get update
    apt-get install -y mongodb-org=4.2.0
    systemctl enable mongod
    systemctl start mongod

    # Backup script
    cat <<EOF > /usr/local/bin/mongo_backup.sh
    #!/bin/bash
    mongodump --out /tmp/mongodump-\$(date +%F)
    gsutil cp -r /tmp/mongodump-\$(date +%F) gs://${google_storage_bucket.wiz_backups.name}/
    EOF
    chmod +x /usr/local/bin/mongo_backup.sh

    # Cron job
    echo "0 2 * * * root /usr/local/bin/mongo_backup.sh" > /etc/cron.d/mongo_backup
  EOT

  service_account {
    email  = google_service_account.wiz_vm_sa.email
    scopes = ["cloud-platform"]
  }

  tags = ["ssh-public", "mongo-private"]
}

# ----------------------------------------------------------
# Service Account with overly permissive IAM
# ----------------------------------------------------------
resource "google_service_account" "wiz_vm_sa" {
  account_id   = "wiz-vm-sa"
  display_name = "Wiz VM Service Account"
}

resource "google_project_iam_member" "vm_sa_editor" {
  project = var.project_id
  role    = "roles/editor"   # Overly permissive
  member  = "serviceAccount:${google_service_account.wiz_vm_sa.email}"
}

# ----------------------------------------------------------
# Firewall rules
# ----------------------------------------------------------
resource "google_compute_firewall" "ssh_public" {
  name    = "allow-ssh-public"
  network = google_compute_network.wiz_vpc.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["ssh-public"]
}

resource "google_compute_firewall" "mongo_private" {
  name    = "allow-mongo-private"
  network = google_compute_network.wiz_vpc.name

  allow {
    protocol = "tcp"
    ports    = ["27017"]
  }

  source_ranges = ["10.0.0.0/16"] # Only allow from GKE subnet
  target_tags   = ["mongo-private"]
}

# ----------------------------------------------------------
# GCS Bucket for backups (public readable)
# ----------------------------------------------------------
resource "google_storage_bucket" "wiz_backups" {
  name          = "${var.project_id}-wiz-mongo-backups"
  location      = var.region
  force_destroy = true
  uniform_bucket_level_access = true
}

resource "google_storage_bucket_iam_member" "public_read" {
  bucket = google_storage_bucket.wiz_backups.name
  role   = "roles/storage.objectViewer"
  member = "allUsers"
}

# ----------------------------------------------------------
# Outputs
# ----------------------------------------------------------
output "vm_ip" {
  value = google_compute_instance.wiz_vm.network_interface[0].access_config[0].nat_ip
}

output "bucket_name" {
  value = google_storage_bucket.wiz_backups.name
}

output "cluster_name" {
  value = google_container_cluster.wiz_gke.name
}