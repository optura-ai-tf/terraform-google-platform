# Plans the LiteLLM gateway's code execution identity
# (litellm_code_execution_enabled) against mocked providers: absent by default,
# its own service account with object access only under litellm-gateway/,
# the optional expiry rule, and rejected without Vertex AI or the general bucket.
# Run: terraform test

mock_provider "google" {
  mock_data "google_client_config" {
    defaults = { access_token = "token" }
  }
}
mock_provider "google-beta" {}
mock_provider "helm" {}
mock_provider "kubernetes" {}
mock_provider "kubectl" {}
mock_provider "random" {}
mock_provider "http" {}
mock_provider "time" {}

variables {
  gcp_project_id = "example-project"
  region         = "us-central1"
  environment    = "dev"
  project_name   = "test"

  # Not under test; a mocked Cloud SQL instance makes a root output sensitive.
  database_enabled = false
}

run "off_by_default" {
  command = plan

  variables {
    vertex_ai_enabled = true
  }

  assert {
    condition     = length(google_service_account.litellm) == 0 && length(google_storage_bucket_iam_member.litellm_object_admin) == 0
    error_message = "nothing for LiteLLM may be created when litellm_code_execution_enabled is false"
  }

  assert {
    condition     = output.litellm_code_execution_gcs_bucket_name == null && output.litellm_code_execution_service_account_email == null
    error_message = "the outputs must be null when litellm_code_execution_enabled is false"
  }

  assert {
    condition     = length([for r in google_storage_bucket.storage[0].lifecycle_rule : r if try(length(one(r.condition).matches_prefix), 0) > 0]) == 0
    error_message = "no prefix expiry rule may exist without litellm_code_execution_expiration_days"
  }
}

run "creates_gateway_identity" {
  command = plan

  variables {
    vertex_ai_enabled              = true
    litellm_code_execution_enabled = true
  }

  assert {
    condition     = google_service_account.litellm[0].account_id == "test-dev-litellm"
    error_message = "the gateway must get its own service account, not the shared Vertex AI one"
  }

  assert {
    condition     = google_project_iam_member.litellm_aiplatform_user[0].role == "roles/aiplatform.user"
    error_message = "the gateway service account must get roles/aiplatform.user on the project"
  }

  assert {
    condition     = google_service_account_iam_member.litellm_workload_identity[0].member == "serviceAccount:example-project.svc.id.goog[core/litellm]"
    error_message = "Workload Identity must bind the gateway's ServiceAccount, core/litellm"
  }

  assert {
    condition     = google_storage_bucket_iam_member.litellm_object_admin[0].role == "roles/storage.objectAdmin"
    error_message = "the gateway needs object read, create and delete on the general bucket"
  }

  assert {
    condition     = google_storage_bucket_iam_member.litellm_object_admin[0].condition[0].expression == "resource.name.startsWith(\"projects/_/buckets/test-dev-storage/objects/litellm-gateway/\")"
    error_message = "object access must be limited to litellm-gateway/ in the general bucket"
  }

  assert {
    condition     = output.litellm_code_execution_gcs_bucket_name == "test-dev-storage/litellm-gateway"
    error_message = "GCS_BUCKET_NAME must be <bucket>/litellm-gateway, the prefix the IAM condition allows"
  }
}

run "custom_service_account_and_expiry" {
  command = plan

  variables {
    vertex_ai_enabled                      = true
    litellm_code_execution_enabled         = true
    litellm_code_execution_namespace       = "ai"
    litellm_code_execution_service_account = "gateway"
    litellm_code_execution_expiration_days = 7
  }

  assert {
    condition     = google_service_account_iam_member.litellm_workload_identity[0].member == "serviceAccount:example-project.svc.id.goog[ai/gateway]"
    error_message = "Workload Identity must use the namespace and service account variables"
  }

  assert {
    condition     = [for r in google_storage_bucket.storage[0].lifecycle_rule : one(r.condition).age if try(length(one(r.condition).matches_prefix), 0) > 0] == [7]
    error_message = "litellm_code_execution_expiration_days must add one Delete rule on litellm-gateway/"
  }

  assert {
    condition     = one(one([for r in google_storage_bucket.storage[0].lifecycle_rule : one(r.condition).matches_prefix if try(length(one(r.condition).matches_prefix), 0) > 0])) == "litellm-gateway/"
    error_message = "the expiry rule must match only litellm-gateway/"
  }
}

run "requires_vertex_ai" {
  command = plan

  variables {
    litellm_code_execution_enabled = true
  }

  expect_failures = [var.litellm_code_execution_enabled]
}

run "requires_general_storage" {
  command = plan

  variables {
    vertex_ai_enabled              = true
    storage_general_enabled        = false
    litellm_code_execution_enabled = true
  }

  expect_failures = [var.litellm_code_execution_enabled]
}
