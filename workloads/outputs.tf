output "buckets" {
  value = sort([for b in aws_s3_bucket.this : b.bucket])
}

output "probe_namespace" {
  value = module.s3_slo_probe.namespace
}
