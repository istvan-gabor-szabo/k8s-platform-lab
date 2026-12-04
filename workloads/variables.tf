variable "buckets" {
  description = "Buckets to create on the lab S3 store."
  type        = set(string)
  default     = ["slo-probe", "artifacts", "backups"]
}

variable "probe_bucket" {
  description = "Bucket the s3-slo-probe writes to. Must be in var.buckets and match the scoped user in the platform stack."
  type        = string
  default     = "slo-probe"
}

variable "probe_deploy_mode" {
  description = "\"argocd\" deploys the probe as an Argo CD Application from Git (GitOps). \"helm\" installs a local chart directly, for chart development."
  type        = string
  default     = "argocd"

  validation {
    condition     = contains(["argocd", "helm"], var.probe_deploy_mode)
    error_message = "probe_deploy_mode must be \"argocd\" or \"helm\"."
  }
}

variable "probe_git" {
  description = "Git source for the probe chart when probe_deploy_mode is argocd."
  type = object({
    repo_url = string
    revision = string
    path     = string
  })
  default = {
    repo_url = "https://github.com/istvan-gabor-szabo/s3-slo-probe.git"
    revision = "main"
    path     = "deploy/helm/s3-slo-probe"
  }
}

variable "probe_chart_path" {
  description = "Local chart path when probe_deploy_mode is helm."
  type        = string
  default     = "../../s3-slo-probe/deploy/helm/s3-slo-probe"
}

variable "probe_image" {
  description = "Probe image. Override with a locally built image loaded into kind for development."
  type = object({
    repository = string
    tag        = string
  })
  default = {
    repository = "ghcr.io/istvan-gabor-szabo/s3-slo-probe"
    tag        = "v0.1.0"
  }
}
