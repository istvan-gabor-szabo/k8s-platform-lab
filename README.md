# k8s-platform-lab

A small but complete platform on a laptop, built with Terraform: a Kubernetes cluster, GitOps, monitoring, S3 object storage with per-bucket users, and a workload with SLOs and burn-rate alerts that Argo CD deploys from Git.

![Grafana dashboard for the S3 SLO probe](docs/dashboard.png)

*The probe's dashboard during an injected outage: the S3 gateway was scaled to zero, which also wiped its buckets. `terraform plan` in `workloads/` reported the three buckets as missing, `apply` recreated them, and the probe recovered.*

## What `make up` builds

```mermaid
flowchart LR
  subgraph platform["platform stack"]
    kind["kind cluster<br/>1 control plane + workers"]
    prom["kube-prometheus-stack<br/>Prometheus, Alertmanager, Grafana"]
    argo["Argo CD"]
    s3["SeaweedFS S3 gateway<br/>admin + scoped users"]
  end
  subgraph workloads["workloads stack"]
    buckets["S3 buckets<br/>(AWS provider)"]
    app["Argo CD Application"]
  end
  git[("github.com/…/s3-slo-probe")]
  probe["s3-slo-probe<br/>ServiceMonitor, PrometheusRule, dashboard"]

  kind --> prom & argo & s3
  s3 --> buckets
  app --> argo
  git --> argo --> probe
  probe -->|PUT/HEAD/GET/LIST/DELETE| s3
  prom -->|scrape| probe
```

| Piece | How |
| --- | --- |
| Cluster | `tehcyx/kind` provider, NodePorts mapped to `127.0.0.1` |
| Monitoring | `kube-prometheus-stack` via the Helm provider. Selects ServiceMonitors and rules from every namespace |
| GitOps | Argo CD. The probe is an `Application` with automated sync, prune and self-heal |
| Object storage | SeaweedFS S3 gateway. An admin identity plus users scoped to one bucket each |
| Buckets | `aws_s3_bucket` through the AWS provider pointed at the lab gateway: the same code works against AWS or Ceph RGW |
| Workload | [s3-slo-probe](https://github.com/istvan-gabor-szabo/s3-slo-probe): synthetic S3 traffic, SLO recording rules, multi-window burn-rate alerts, Grafana dashboard |

## Two stacks, on purpose

`platform/` owns the cluster and shared services. `workloads/` owns what runs on them and reads the platform outputs with `terraform_remote_state`.

The split is not only tidy. The AWS provider in `workloads/` is configured with credentials that `platform/` generates. In one root module those values are unknown at plan time, and the provider fails before anything is created. Separate stacks also mean a broken workload change cannot touch the cluster, and each stack has a small, readable plan.

## Run it

Needs Docker, Terraform 1.9+, and about 6 GB of free memory.

```bash
make up        # about 10 minutes the first time, mostly image pulls
make status    # URLs and admin passwords
make down
```

| Service | URL |
| --- | --- |
| Grafana | http://127.0.0.1:3000, dashboard **S3 SLO probe** |
| Argo CD | http://127.0.0.1:8080 |
| S3 | http://127.0.0.1:8333 |

Ports, the number of workers, buckets and the Kubernetes version are variables. Put overrides in `platform/local.auto.tfvars` (git-ignored). On networks that block Docker Hub, set `registry_mirror`.

### Developing the probe chart

`probe_deploy_mode = "helm"` in `workloads/local.auto.tfvars` installs the chart from a local checkout instead of from Git. With `probe_image` and `kind load docker-image`, you can test an unreleased build.

## Checks you can repeat

The CI pipeline runs all of these on every push and weekly.

- `terraform fmt`, `validate` for both stacks, and `tflint` with the recommended ruleset.
- A full `make up` in a GitHub Actions runner. It waits for Argo CD to report the probe `Synced/Healthy`, then asks Prometheus for successful probe operations and checks the burn-rate alert is loaded. `make down` runs at the end.
- A second `plan` after `apply` shows no changes.
- The probe's S3 user can write to its own bucket and gets `AccessDenied` everywhere else.

## Layout

```
modules/
  kind-cluster/     kind cluster, port mappings, optional registry mirror
  observability/    kube-prometheus-stack
  gitops/           Argo CD
  object-storage/   SeaweedFS, S3 identities generated from a user => bucket map
  s3-slo-probe/     credentials Secret + Argo CD Application (or local Helm release)
platform/           root module: cluster and shared services
workloads/          root module: buckets and applications
```

## License

MIT
