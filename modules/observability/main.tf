terraform {
  required_version = ">= 1.9"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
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
  default = "monitoring"
}

variable "chart_version" {
  type    = string
  default = "94.4.2"
}

variable "grafana_node_port" {
  type = number
}

resource "random_password" "grafana_admin" {
  length  = 24
  special = false
}

resource "helm_release" "kube_prometheus_stack" {
  name             = "kube-prometheus-stack"
  namespace        = var.namespace
  create_namespace = true
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = var.chart_version
  timeout          = 900
  wait             = true

  values = [yamlencode({
    # Pick up ServiceMonitors and PrometheusRules from every namespace,
    # not only the ones labelled for this release.
    prometheus = {
      prometheusSpec = {
        serviceMonitorSelectorNilUsesHelmValues = false
        podMonitorSelectorNilUsesHelmValues     = false
        ruleSelectorNilUsesHelmValues           = false
        retention                               = "2d"
        resources                               = { requests = { cpu = "100m", memory = "512Mi" } }
      }
    }
    alertmanager = {
      alertmanagerSpec = { resources = { requests = { cpu = "10m", memory = "64Mi" } } }
    }
    grafana = {
      service = { type = "NodePort", nodePort = var.grafana_node_port }
      sidecar = {
        dashboards = { enabled = true, searchNamespace = "ALL" }
      }
    }
    # kind runs these control-plane components without metrics endpoints
    # reachable from Prometheus.
    kubeEtcd              = { enabled = false }
    kubeControllerManager = { enabled = false }
    kubeScheduler         = { enabled = false }
    kubeProxy             = { enabled = false }
  })]

  set_sensitive = [{
    name  = "grafana.adminPassword"
    value = random_password.grafana_admin.result
  }]
}

output "namespace" {
  value = helm_release.kube_prometheus_stack.namespace
}

output "grafana_admin_password" {
  value     = random_password.grafana_admin.result
  sensitive = true
}
