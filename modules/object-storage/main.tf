# Single-node SeaweedFS with its S3 gateway. Lab only: data lives in an
# emptyDir and is lost when the pod restarts.

terraform {
  required_version = ">= 1.9"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6"
    }
  }
}

variable "namespace" {
  type    = string
  default = "storage"
}

variable "node_port" {
  type = number
}

variable "admin_access_key" {
  type = string
}

variable "admin_secret_key" {
  type      = string
  sensitive = true
}

variable "scoped_users" {
  description = "S3 users limited to one bucket each: name => bucket."
  type        = map(string)
  default     = {}
}

resource "random_password" "scoped" {
  for_each = var.scoped_users
  length   = 32
  special  = false
}

locals {
  scoped = {
    for name, bucket in var.scoped_users : name => {
      bucket     = bucket
      access_key = "${name}-${substr(sha256(name), 0, 8)}"
      secret_key = random_password.scoped[name].result
    }
  }

  s3_config = jsonencode({
    identities = concat(
      [{
        name        = "admin"
        credentials = [{ accessKey = var.admin_access_key, secretKey = var.admin_secret_key }]
        actions     = ["Admin", "Read", "Write", "List", "Tagging"]
      }],
      [for name, u in local.scoped : {
        name        = name
        credentials = [{ accessKey = u.access_key, secretKey = u.secret_key }]
        actions     = ["Read:${u.bucket}", "Write:${u.bucket}", "List:${u.bucket}"]
      }]
    )
  })
}

resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_secret_v1" "s3_config" {
  metadata {
    name      = "seaweedfs-s3-config"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  data = {
    "s3.json" = local.s3_config
  }
}

resource "kubernetes_deployment_v1" "seaweedfs" {
  metadata {
    name      = "seaweedfs"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
    labels    = { app = "seaweedfs" }
  }

  spec {
    replicas = 1
    strategy {
      type = "Recreate"
    }
    selector {
      match_labels = { app = "seaweedfs" }
    }

    template {
      metadata {
        labels = { app = "seaweedfs" }
        annotations = {
          "checksum/s3-config" = sha256(local.s3_config)
        }
      }

      spec {
        container {
          name  = "seaweedfs"
          image = "chrislusf/seaweedfs:4.56"
          args  = ["server", "-s3", "-s3.config=/etc/seaweedfs/s3.json", "-dir=/data", "-volume.max=20"]

          port {
            name           = "s3"
            container_port = 8333
          }

          readiness_probe {
            tcp_socket {
              port = "s3"
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }

          resources {
            requests = { cpu = "100m", memory = "256Mi" }
            limits   = { memory = "1Gi" }
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/seaweedfs"
            read_only  = true
          }
          volume_mount {
            name       = "data"
            mount_path = "/data"
          }
        }

        volume {
          name = "config"
          secret {
            secret_name = kubernetes_secret_v1.s3_config.metadata[0].name
          }
        }
        volume {
          name = "data"
          empty_dir {}
        }
      }
    }
  }

  wait_for_rollout = true
}

resource "kubernetes_service_v1" "s3" {
  metadata {
    name      = "seaweedfs-s3"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  spec {
    type     = "NodePort"
    selector = { app = "seaweedfs" }
    port {
      name        = "s3"
      port        = 8333
      target_port = "s3"
      node_port   = var.node_port
    }
  }
}

output "in_cluster_endpoint" {
  value = "http://${kubernetes_service_v1.s3.metadata[0].name}.${var.namespace}.svc:8333"
}

output "scoped_credentials" {
  value     = { for name, u in local.scoped : name => { access_key = u.access_key, secret_key = u.secret_key } }
  sensitive = true
}

output "ready" {
  description = "Depend on this to wait for the S3 gateway."
  value       = kubernetes_deployment_v1.seaweedfs.id
}
