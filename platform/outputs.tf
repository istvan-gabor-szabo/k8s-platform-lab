output "kubeconfig" {
  description = "Path to the kubeconfig for the lab cluster."
  value       = module.cluster.kubeconfig_path
}

output "urls" {
  value = {
    grafana = "http://127.0.0.1:${var.host_ports.grafana}"
    argocd  = "http://127.0.0.1:${var.host_ports.argocd}"
    s3      = "http://127.0.0.1:${var.host_ports.s3}"
  }
}

output "grafana_admin_password" {
  value     = module.observability.grafana_admin_password
  sensitive = true
}

output "argocd_admin_password_command" {
  value = "kubectl --kubeconfig ${module.cluster.kubeconfig_path} -n ${module.gitops.namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}

# Read by the workloads stack through terraform_remote_state.

output "cluster" {
  value = {
    endpoint               = module.cluster.endpoint
    cluster_ca_certificate = module.cluster.cluster_ca_certificate
    client_certificate     = module.cluster.client_certificate
    client_key             = module.cluster.client_key
  }
  sensitive = true
}

output "argocd_namespace" {
  value = module.gitops.namespace
}

output "s3" {
  value = {
    host_endpoint       = "http://127.0.0.1:${var.host_ports.s3}"
    in_cluster_endpoint = module.object_storage.in_cluster_endpoint
    admin_access_key    = local.s3_admin_access_key
    admin_secret_key    = random_password.s3_admin.result
    scoped_credentials  = module.object_storage.scoped_credentials
  }
  sensitive = true
}
