locals {
  node_ports = {
    s3      = 30333
    grafana = 30300
    argocd  = 30080
  }

  s3_admin_access_key = "lab-admin"
}

resource "random_password" "s3_admin" {
  length  = 32
  special = false
}

module "cluster" {
  source             = "../modules/kind-cluster"
  name               = var.cluster_name
  kubernetes_version = var.kubernetes_version
  workers            = var.workers
  registry_mirror    = var.registry_mirror
  port_mappings = {
    (tostring(local.node_ports.s3))      = var.host_ports.s3
    (tostring(local.node_ports.grafana)) = var.host_ports.grafana
    (tostring(local.node_ports.argocd))  = var.host_ports.argocd
  }
}

module "observability" {
  source            = "../modules/observability"
  grafana_node_port = local.node_ports.grafana
  depends_on        = [module.cluster]
}

module "gitops" {
  source           = "../modules/gitops"
  server_node_port = local.node_ports.argocd
  depends_on       = [module.cluster]
}

module "object_storage" {
  source           = "../modules/object-storage"
  node_port        = local.node_ports.s3
  admin_access_key = local.s3_admin_access_key
  admin_secret_key = random_password.s3_admin.result
  scoped_users     = var.s3_scoped_users
  depends_on       = [module.cluster]
}
