terraform {
  required_version = ">= 1.9"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.0"
    }
  }
}

variable "namespace" {
  type    = string
  default = "argocd"
}

variable "chart_version" {
  type    = string
  default = "10.20.4"
}

variable "server_node_port" {
  type = number
}

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = var.namespace
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  timeout          = 600
  wait             = true

  values = [yamlencode({
    configs = {
      params = {
        # TLS ends at the kind port mapping on localhost; the lab has no ingress.
        "server.insecure" = true
      }
    }
    server = {
      service = { type = "NodePort", nodePortHttp = var.server_node_port }
    }
    dex           = { enabled = false }
    notifications = { enabled = false }
  })]
}

output "namespace" {
  value = helm_release.argocd.namespace
}
