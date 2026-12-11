# Holds no agent: the platform creates short-lived sandboxes under it and
# deletes them when done.
locals {
  vertex_code_execution_instance = var.vertex_code_execution_enabled || var.litellm_code_execution_enabled
}

resource "google_vertex_ai_reasoning_engine" "code_execution" {
  count        = local.vertex_code_execution_instance ? 1 : 0
  project      = var.gcp_project_id
  region       = coalesce(var.vertex_code_execution_region, var.region)
  display_name = "${local.name_prefix}-code-execution"
  description  = "Code execution sandboxes for ${local.name_prefix}"

  # Lets destroy or replace go through when a crashed run leaves sandboxes behind.
  deletion_policy = "FORCE"

  depends_on = [time_sleep.vertex_ai_api_propagation]

  lifecycle {
    precondition {
      condition     = var.vertex_ai_enabled
      error_message = "The code execution instance (vertex_code_execution_enabled or litellm_code_execution_enabled) requires vertex_ai_enabled, which enables the API and grants the platform its Vertex AI role."
    }
  }
}
