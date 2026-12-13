# Bree on AWS

The AWS side of an install (ADR 0029): what Bree and Agent Substrate need
from AWS, in OpenTofu (or Terraform). It's a reference, not the only way.
Take the modules you need, or read them as a list of what to provide with your
own tooling.

## Modules

- `modules/bree`: Bree's own AWS resources, for any EKS cluster.
  - An S3 bucket for actor snapshots, or a bucket you already have.
  - ECR for environment images: repositories are created on first push under
    `<name>/environments/`.
  - Postgres on RDS (TLS only, its admin password in Secrets Manager), or your own.
  - An IAM role for each workload that calls AWS (`ate-api-server`,
    `atelet`, `bree-builder`), attached through EKS Pod Identity. No pod holds
    a static key.
  - A role for build executors' registry logins. The builder assumes it for one
    organization at a time, with a session policy limited to that
    organization's repositories, so an executor holds a login for its own
    repositories and no others. Set the chart's `registry.auth: ecr` and
    `registry.scopedRole` to the `executor_role` output.
- `modules/cluster`: a VPC and an EKS cluster shaped for Bree. Leave it out if
  you have a cluster.
  - Kubernetes 1.37 with NetworkPolicy enforcement turned on in the VPC CNI.
    Substrate's isolation depends on its network policies.
  - The Pod Identity Agent and the EBS CSI driver.
  - Two node groups. `system` runs Bree's services and Substrate's control
    plane. `sandbox` runs sandbox workers, and its nodes carry the taint
    `ate.dev/sandboxClass=gvisor:NoSchedule` so nothing else lands on them.

## Before you start

- **EC2 quotas.** A new AWS account may allow no instances at all: node groups
  then sit in CREATING while their launches fail. Check *Running On-Demand
  Standard instances* and *All Standard Spot Instance Requests* in Service
  Quotas, in vCPUs; the evaluation sizing needs 4 on-demand and up to 8 Spot.

## Examples

- `examples/new-cluster`: both modules, from an empty account.
  `evaluation.tfvars.example` sizes it for an evaluation: one NAT gateway, Spot
  sandbox nodes, and a small database that's deleted with the install.
- `examples/existing-cluster`: `modules/bree` alone, for a cluster you run.

## Deleting an install

`examples/new-cluster/teardown` deletes the example's install with the same
arguments you gave `tofu apply`. It removes what Kubernetes made in AWS first
(load balancers, PVC volumes) while the cluster can still delete them, then
runs `tofu destroy`, deletes the ECR repositories created on push, and runs
`leftovers`.

`leftovers NAME REGION` lists anything of an install still in AWS. Every
resource the example creates is tagged `bree.dev/install=NAME`, and so are
volumes the EBS CSI driver makes and repositories ECR creates on push.

## Into a cluster you already run

Bree shares a cluster with other workloads if the cluster meets these:

- **Kubernetes 1.37 or later,** for pod certificates and cluster trust bundles.
- **The pod certificate projection must survive admission.** A mutating
  webhook built on Kubernetes API types older than v0.34 drops it from pods
  silently. The AWS Load Balancer Controller before v3.2.0 does this.
- **NetworkPolicy is enforced.** On the VPC CNI, that's `enableNetworkPolicy`.
- **Nodes for sandboxes, kept for them.** Sandbox workers and build executors
  run privileged, so give them their own nodes, tainted as above. Then:
  - Set the chart's `sandboxes.nodeSelector` and `sandboxes.tolerations`. They
    place the workers and the builder's executors.
  - Run `substrate/configure --node-selector` after Substrate's install, so
    atelet runs only on those nodes.
