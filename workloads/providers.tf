data "terraform_remote_state" "platform" {
  backend = "local"
  config = {
    path = "${path.module}/../platform/terraform.tfstate"
  }
}

locals {
  cluster = data.terraform_remote_state.platform.outputs.cluster
  s3      = data.terraform_remote_state.platform.outputs.s3
}

provider "kubernetes" {
  host                   = local.cluster.endpoint
  cluster_ca_certificate = local.cluster.cluster_ca_certificate
  client_certificate     = local.cluster.client_certificate
  client_key             = local.cluster.client_key
}

provider "helm" {
  kubernetes = {
    host                   = local.cluster.endpoint
    cluster_ca_certificate = local.cluster.cluster_ca_certificate
    client_certificate     = local.cluster.client_certificate
    client_key             = local.cluster.client_key
  }
}

# The AWS provider manages buckets on the lab's S3 gateway, the same way it
# would on AWS or on a Ceph RGW.
provider "aws" {
  region                      = "us-east-1"
  access_key                  = local.s3.admin_access_key
  secret_key                  = local.s3.admin_secret_key
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  skip_requesting_account_id  = true
  s3_use_path_style           = true

  endpoints {
    s3 = local.s3.host_endpoint
  }
}
