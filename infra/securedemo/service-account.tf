# Dynamically generate a Google Cloud Service Account for GitHub Actions

resource "google_service_account" "github_actions" {
  account_id   = "github-actions"
  display_name = "GitHub Actions Service Account"
  project      = var.project_id
}

resource "google_project_iam_member" "github_actions_editor" {
  project = var.project_id
  role    = "roles/editor"
  member  = "serviceAccount:${google_service_account.github_actions.email}"
}

resource "google_service_account_key" "github_actions_key" {
  service_account_id = google_service_account.github_actions.name
}

# Write the JSON key to a file so provider can use it
resource "local_file" "sa_key_file" {
  content  = google_service_account_key.github_actions_key.private_key
  filename = "${path.module}/key.json"
}