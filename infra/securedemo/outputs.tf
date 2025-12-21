############################################################
# outputs.tf - Secure outputs for Wiz GCP exercise
############################################################

output "vm_internal_ip" {
  description = "Internal IP of the MongoDB VM"
  value       = google_compute_instance.wiz_vm.network_interface[0].network_ip
}

output "bucket_name" {
  description = "Name of the private GCS bucket"
  value       = google_storage_bucket.wiz_backups.name
}

output "cluster_name" {
  description = "Name of the private GKE cluster"
  value       = google_container_cluster.wiz_gke.name
}