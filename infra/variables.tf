# GCP project ID (you’ll pass this in at runtime)
variable "project_id" {
  description = "The GCP project ID to deploy resources into"
  type        = string
}

# Region for all resources
variable "region" {
  description = "The GCP region to deploy resources"
  type        = string
  default     = "europe-west1"
}

# GKE cluster name
variable "cluster_name" {
  description = "Name of the GKE cluster"
  type        = string
  default     = "wiz-gke"
}

# VM name
variable "vm_name" {
  description = "Name of the MongoDB VM"
  type        = string
  default     = "wiz-mongo-vm"
}
