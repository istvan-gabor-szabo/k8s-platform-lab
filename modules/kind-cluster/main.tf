terraform {
  required_version = ">= 1.9"

  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = ">= 0.13"
    }
  }
}

variable "name" {
  type = string
}

variable "kubernetes_version" {
  type = string
}

variable "workers" {
  type = number
}

variable "registry_mirror" {
  type = string
}

variable "port_mappings" {
  description = "NodePort on the control-plane node to port on 127.0.0.1."
  type        = map(number)
}

locals {
  mirror_patch = <<-EOT
    [plugins."io.containerd.grpc.v1.cri".registry.mirrors."docker.io"]
      endpoint = ["${var.registry_mirror}"]
  EOT
}

resource "kind_cluster" "this" {
  name           = var.name
  node_image     = "kindest/node:${var.kubernetes_version}"
  wait_for_ready = true

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    containerd_config_patches = var.registry_mirror == "" ? [] : [local.mirror_patch]

    node {
      role = "control-plane"

      dynamic "extra_port_mappings" {
        for_each = var.port_mappings
        content {
          container_port = tonumber(extra_port_mappings.key)
          host_port      = extra_port_mappings.value
          listen_address = "127.0.0.1"
        }
      }
    }

    dynamic "node" {
      for_each = range(var.workers)
      content {
        role = "worker"
      }
    }
  }
}

output "endpoint" {
  value = kind_cluster.this.endpoint
}

output "cluster_ca_certificate" {
  value = kind_cluster.this.cluster_ca_certificate
}

output "client_certificate" {
  value = kind_cluster.this.client_certificate
}

output "client_key" {
  value     = kind_cluster.this.client_key
  sensitive = true
}

output "kubeconfig_path" {
  value = kind_cluster.this.kubeconfig_path
}
