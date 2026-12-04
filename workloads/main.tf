resource "aws_s3_bucket" "this" {
  for_each      = var.buckets
  bucket        = each.value
  force_destroy = true
}

module "s3_slo_probe" {
  source           = "../modules/s3-slo-probe"
  deploy_mode      = var.probe_deploy_mode
  git              = var.probe_git
  chart_path       = var.probe_chart_path
  argocd_namespace = data.terraform_remote_state.platform.outputs.argocd_namespace
  image            = var.probe_image
  s3_endpoint      = local.s3.in_cluster_endpoint
  bucket           = aws_s3_bucket.this[var.probe_bucket].bucket
  access_key       = local.s3.scoped_credentials["s3-slo-probe"].access_key
  secret_key       = local.s3.scoped_credentials["s3-slo-probe"].secret_key
}

check "probe_bucket_is_managed" {
  assert {
    condition     = contains(var.buckets, var.probe_bucket)
    error_message = "probe_bucket (${var.probe_bucket}) must be listed in buckets."
  }
}
