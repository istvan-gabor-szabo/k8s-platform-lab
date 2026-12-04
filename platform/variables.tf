variable "cluster_name" {
  description = "Name of the kind cluster."
  type        = string
  default     = "platform-lab"
}

variable "kubernetes_version" {
  description = "kindest/node image tag."
  type        = string
  default     = "v1.33.1"
}

variable "workers" {
  description = "Number of worker nodes."
  type        = number
  default     = 1

  validation {
    condition     = var.workers >= 0 && var.workers <= 5
    error_message = "workers must be between 0 and 5."
  }
}

variable "registry_mirror" {
  description = "Optional Docker Hub mirror for the kind nodes, for networks that block docker.io (for example https://mirror.example.com)."
  type        = string
  default     = ""
}

variable "host_ports" {
  description = "Ports on 127.0.0.1 that reach the lab services."
  type = object({
    s3      = number
    grafana = number
    argocd  = number
  })
  default = {
    s3      = 8333
    grafana = 3000
    argocd  = 8080
  }
}

variable "s3_scoped_users" {
  description = "S3 users limited to a single bucket: user name => bucket."
  type        = map(string)
  default = {
    "s3-slo-probe" = "slo-probe"
  }
}
