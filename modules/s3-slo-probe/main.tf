terraform {
  required_version = ">= 1.9"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 3.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = ">= 3.0"
    }
  }
}

variable "namespace" {
  type    = string
  default = "s3-slo-probe"
}

variable "deploy_mode" {
  type = string
}

variable "git" {
  type = object({
    repo_url = string
    revision = string
    path     = string
  })
}

variable "chart_path" {
  type = string
}

variable "argocd_namespace" {
  type = string
}

variable "image" {
  type = object({
    repository = string
    tag        = string
  })
}

variable "s3_endpoint" {
  type = string
}

variable "bucket" {
  type = string
}

variable "access_key" {
  type = string
}

variable "secret_key" {
  type      = string
  sensitive = true
}

resource "kubernetes_namespace_v1" "this" {
  metadata {
    name = var.namespace
  }
}

resource "kubernetes_secret_v1" "credentials" {
  metadata {
    name      = "s3-slo-probe-lab"
    namespace = kubernetes_namespace_v1.this.metadata[0].name
  }
  data = {
    AWS_ACCESS_KEY_ID     = var.access_key
    AWS_SECRET_ACCESS_KEY = var.secret_key
  }
}

locals {
  values = {
    image    = { repository = var.image.repository, tag = var.image.tag, pullPolicy = "IfNotPresent" }
    interval = "15s"
    timeout  = "5s"
    targets = [{
      name              = "lab-seaweedfs"
      endpoint          = var.s3_endpoint
      bucket            = var.bucket
      path_style        = true
      object_size_bytes = 65536
      credentialsSecret = kubernetes_secret_v1.credentials.metadata[0].name
    }]
    serviceMonitor   = { enabled = true }
    prometheusRule   = { enabled = true }
    grafanaDashboard = { enabled = true }
  }
}

resource "helm_release" "local_chart" {
  count     = var.deploy_mode == "helm" ? 1 : 0
  name      = "s3-slo-probe"
  namespace = kubernetes_namespace_v1.this.metadata[0].name
  chart     = var.chart_path
  values    = [yamlencode(local.values)]
  wait      = true
}

resource "helm_release" "argocd_application" {
  count      = var.deploy_mode == "argocd" ? 1 : 0
  name       = "s3-slo-probe-app"
  namespace  = var.argocd_namespace
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = "2.0.10"

  values = [yamlencode({
    applications = {
      s3-slo-probe = {
        namespace = var.argocd_namespace
        project   = "default"
        source = {
          repoURL        = var.git.repo_url
          targetRevision = var.git.revision
          path           = var.git.path
          helm           = { valuesObject = local.values }
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = kubernetes_namespace_v1.this.metadata[0].name
        }
        syncPolicy = {
          automated = { prune = true, selfHeal = true }
          retry     = { limit = 5, backoff = { duration = "10s", factor = 2, maxDuration = "3m" } }
        }
      }
    }
  })]
}

output "namespace" {
  value = kubernetes_namespace_v1.this.metadata[0].name
}
