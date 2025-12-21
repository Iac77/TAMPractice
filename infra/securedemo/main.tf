############################################################
# main.tf - Secure Terraform configuration for Wiz exercise
# Author: Iacopo Cordaro
# Purpose: Secure deployment of VPC, GKE, VM, and GCS bucket
############################################################

# ----------------------------------------------------------
# VPC and Subnet (private)
# ----------------------------------------------------------
resource "google_compute_network" "wiz_vpc" {
  name                    = "wiz-vpc-secure"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "wiz_private_subnet" {
  name          = "wiz-private-subnet-secure"
  ip_cidr_range = "10.10.0.0/16"
  region        = var.region
  network       = google_compute_network.wiz_vpc.id
}

# ----------------------------------------------------------
# GKE Autopilot Cluster (private control plane + nodes)
# ----------------------------------------------------------
resource "google_container_cluster" "wiz_gke" {
  name     = var.cluster_name
  location = var.region

  enable_autopilot = true

  network    = google_compute_network.wiz_vpc.id
  subnetwork = google_compute_subnetwork.wiz_private_subnet.id

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = true
    master_ipv4_cidr_block  = "172.20.0.0/28"
  }

  ip_allocation_policy {}
}

# ----------------------------------------------------------
# Secure VM (no public IP, modern OS, least privilege SA)
# ----------------------------------------------------------
resource "google_compute_instance" "wiz_vm" {
  name         = var.vm_name
  machine_type = "e2-small"
  zone         = "${var.region}-b"

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2204-lts" # Updated OS
    }
  }

  network_interface {
    network    = google_compute_network.wiz_vpc.id
    subnetwork = google_compute_subnetwork.wiz_private_subnet.id
    # No access_config → no public IP
  }

  service_account {
    email  = google_service_account.wiz_vm_sa.email
    scopes = ["https://www.googleapis.com/auth/devstorage.read_write"]
  }

  tags = ["mongo-private"]
}

# ----------------------------------------------------------
# Least-privilege Service Account
# ----------------------------------------------------------
resource "google_service_account" "wiz_vm_sa" {
  account_id   = "wiz-vm-sa-secure"
  display_name = "Wiz VM Service Account (Secure)"
}

resource "google_project_iam_member" "vm_sa_storage" {
  project = var.project_id
  role    = "roles/storage.objectAdmin" # Only what the VM needs
  member  = "serviceAccount:${google_service_account.wiz_vm_sa.email}"
}

# ----------------------------------------------------------
# Firewall (no public SSH)
# ----------------------------------------------------------
resource "google_compute_firewall" "mongo_private" {
  name    = "allow-mongo-private-secure"
  network = google_compute_network.wiz_vpc.name

  allow {
    protocol = "tcp"
    ports    = ["27017"]
  }

  source_ranges = ["10.10.0.0/16"]
  target_tags   = ["mongo-private"]
}

# ----------------------------------------------------------
# Private GCS Bucket (no public access)
# ----------------------------------------------------------
resource "google_storage_bucket" "wiz_backups" {
  name                        = "${var.project_id}-wiz-mongo-backups-secure"
  location                    = var.region
  force_destroy               = true
  uniform_bucket_level_access = true
}