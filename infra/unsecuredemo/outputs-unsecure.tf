############################################################
# outputs-unsecure.tf - Useful outputs for Wiz GCP exercise
############################################################

output "vm_ip" {
  description = "Public IP of the MongoDB VM"
  value       = google_compute_instance.wiz_vm.network_interface[0].access_config[0].nat_ip
}

output "bucket_name" {
  description = "Name of the GCS bucket storing MongoDB backups"
  value       = google_storage_bucket.wiz_backups.name
}

output "cluster_name" {
  description = "Name of the GKE cluster"
  value       = google_container_cluster.wiz_gke.name
}