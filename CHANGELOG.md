# Changelog

All notable changes to the GCP GKE platform module are documented here. This
module is versioned independently of the rest of the repository; tags are of the
form `gcp/platform/vX.Y.Z`.

## Unreleased

## 0.10.0 — 2026-12-11

### Added

- **`litellm_code_execution_service_accounts`** (default `null`) names
  service accounts this module creates that get
  `litellm_code_execution_enabled`'s grants instead of a separate gateway
  service account, such as `["vertex_ai"]` for a gateway that runs as a
  Kubernetes service account in `vertex_ai_workload_identities`, like Intent's.
  A named account gets the `litellm-gateway/` object access, `vertex_ai` also
  gets `roles/aiplatform.user` among its `vertex_ai_roles` bindings, and
  `litellm_code_execution_service_account_email` returns the first one's email.
  A plan fails if a name is unknown or repeated, the list is empty, or
  `litellm_code_execution_enabled` is off. `vertex_ai` needs
  `vertex_ai_enabled` and a non-empty `vertex_ai_workload_identities`.
  - The gateway's bucket grant moves from `[0]` to `["litellm"]` through a
    `moved` block; existing callers see no change.

### Changed

- **`litellm_code_execution_enabled` also creates the code execution
  instance**, so a gateway setup needs one flag. `vertex_code_execution_enabled`
  still creates it on its own. A root that sets both sees no change.
  - A root with only `litellm_code_execution_enabled` gets a new instance on
    its next apply, in `vertex_code_execution_region` (default `region`). Set
    that to a region where Agent Platform Code Execution is available before
    upgrading, or the apply fails.

## 0.9.0 — 2026-12-08

### Added

- **`vertex_code_execution_enabled`** creates an empty Agent Platform (Agent
  Engine) instance, `<project_name>-<environment>-code-execution`, that holds
  the platform's code execution sandboxes. Off by default. It requires
  `vertex_ai_enabled`: the existing Vertex AI service account and its
  `roles/aiplatform.user` cover the sandbox calls. Set the new
  `vertex_code_execution_engine` output as the platform's
  `VERTEX_CODE_EXECUTION_ENGINE`. `vertex_code_execution_region` picks the
  instance's region (defaults to `region`); sandboxes run there, so pick a
  region where Agent Platform Code Execution is available. Destroying or
  replacing the instance also deletes any sandboxes still under it.
- **`litellm_code_execution_enabled`** lets a LiteLLM gateway run native code
  execution on Vertex AI. Off by default. It requires `vertex_ai_enabled` and
  `storage_general_enabled`. It creates a service account for the gateway only,
  with `roles/aiplatform.user` on the project, `roles/storage.objectAdmin` on
  the general bucket limited to objects under `litellm-gateway/`, and Workload
  Identity for the gateway's Kubernetes service account
  (`litellm_code_execution_namespace`, default `core`;
  `litellm_code_execution_service_account`, default `litellm`). The
  `vertex_ai` service account does not change.
- **`litellm_code_execution_expiration_days`** deletes objects under
  `litellm-gateway/` that many days after they are written. Default `null`
  adds no rule.
- **Outputs `litellm_code_execution_service_account_email`** (the
  `iam.gke.io/gcp-service-account` annotation) **and
  `litellm_code_execution_gcs_bucket_name`** (the gateway's `GCS_BUCKET_NAME`,
  `<bucket>/litellm-gateway`).

### Changed

- **The `google` provider must be `>= 7.25`** (was `>= 6.0`), the first release
  with `deletion_policy` on `google_vertex_ai_reasoning_engine`. A root whose
  lock file holds an older `google` provider fails `init` until you run
  `terraform init -upgrade`.
- **`cluster_ca_certificate` output** reads the CA with `one(...)`, so a plan
  against mocked providers in `terraform test` gets null, not an index error.
  Real plans and applies are unchanged.

## 0.8.1 — 2026-11-13

### Added

- **`max_pods_per_node`** sets the maximum pods per node on every node pool.
  Defaults to `110`, the GKE Standard default, so existing pools plan no
  change. Set it before the first apply: changing it later destroys every
  node pool, system included, before creating the new ones, so the cluster
  has no nodes and all workloads are down until they are ready. Ignored on
  Autopilot.

### Changed

- **The Teleport agent runs the Enterprise image** (`teleport-ent-distroless`),
  since Optura's Teleport Cloud cluster is Enterprise. The chart's `enterprise`
  flag is set, and `teleport_agent_image` now sets the chart's `enterpriseImage`.
  If you mirror the agent image, mirror `teleport-ent-distroless` and point
  `teleport_agent_image` at it.
- **`teleport_version` defaults to `18.11.7`** (was `18.5.1`), matching the
  Teleport Cloud control plane. Agents must never be newer than it. Picks up
  the Kubernetes Access RBAC bypass fix from 18.10.7. The agent pod restarts
  on apply, so Teleport access to the cluster drops for about a minute.

## 0.8.0 — 2026-10-30

### Changed

- **Default `kubernetes_version` is now `1.35`** (was `1.34`). It sets the
  cluster's `min_master_version`, so a cluster that relies on the default
  upgrades in place on its next apply. Pin `kubernetes_version = "1.34"` to
  stay.
