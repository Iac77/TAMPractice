############################################################
# provider-unsecure.tf - GCP provider configuration
############################################################

terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = "~> 5.0"
    }
  }
  required_version = ">= 1.0.0"
}

provider "google" {
  project     = var.project_id
  region      = var.region
  credentials = file("${path.module}/key.json")
}

provider "google-beta" {
  project     = var.project_id
  region      = var.region
  credentials = file("${path.module}/key.json")
}