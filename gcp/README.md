# Bree on Google Cloud

The Google Cloud side of an install (ADR 0029), laid out like [`aws/`](../aws/README.md):
what Bree and Agent Substrate need from Google Cloud, in OpenTofu (or Terraform).
It's a reference, not the only way.

> **Work in progress.** This layout ran on a new GKE cluster on 2026-12-14: `tofu
> apply` and `install` from nothing, `install` again, `check-metadata`, and a
> teardown of a half-made install. Not yet run on it: an environment build, a
> task that suspends and wakes, and the teardown of a full install. An earlier
> layout did the first two on 2026-12-11, with Bree v0.1.1.
>
> **It needs a builder with `--registry-auth=gar`, which v0.2.0 doesn't have:**
> Helm would wait 20 minutes for that one and fail. Until a release does, name a
> builder in `BREE_IMAGES_FILE`.

## Modules

- `modules/bree`: Bree's own Google Cloud resources, for any GKE cluster.
  - A Cloud Storage bucket for actor snapshots, or a bucket you already have.
  - An Artifact Registry repository for environment images.
  - Postgres on Cloud SQL, on a private address. The core and Substrate log in
    through the Cloud SQL Auth Proxy with IAM, so neither has a password.
  - An identity for each workload that calls Google Cloud, through Workload
    Identity Federation. No pod holds a key.
  - A service account for build executors' registry logins. The builder issues
    each executor a one-hour token of it, and renews it while the executor is in
    use. Google can't limit such a token to one organization's images, as the
    ECR login is: it can read and replace every environment image in this
    repository, and reaches nothing else in the project.
  - A global address for the load balancer.
- `modules/cluster`: a VPC and a GKE Standard cluster shaped for Bree. Leave it
  out if you have a cluster. Autopilot refuses what Substrate's workers need.
  - Kubernetes 1.37 with Dataplane V2, which enforces NetworkPolicy; private
    nodes behind Cloud NAT; the control plane reached only through its DNS endpoint.
  - Two node pools. `system` runs Bree's services and Substrate's control plane.
    `sandbox` runs sandbox workers and build executors, and its nodes carry the
    taint `ate.dev/sandboxClass=gvisor:NoSchedule`.
  - Automatic node upgrades are held back, because draining a node loses the
    awake agents on it. Plan them.

## Before you start

- **A project of its own.** Workload Identity treats the same namespace and service
  account name in every cluster of a project as one identity, and the database
  logins' roles cover every Cloud SQL instance in it.
- **Quotas.** The evaluation sizing needs 12 vCPUs and 100 GB of SSD and balanced
  disk, 50 GB more for each build executor's cache, and 40 GB more for each node
  being replaced. A new free-trial project had 12 vCPUs and 250 GB: room for two
  caches, with one node pool changed at a time. The defaults need 40 vCPUs.
  Replacing the one system node took an hour, with builds and agents down: the
  drain moved their services off with nowhere to go, and the other services'
  disruption budgets held it open until GKE forced it.
- **Cost.** About $0.85 an hour for the evaluation sizing and $2.35 for the
  defaults, from us-central1 list prices on 2026-12-11, before traffic.
- **Tools.** `gcloud`, signed in both ways (`gcloud auth login` and
  `gcloud auth application-default login`), its `gke-gcloud-auth-plugin`,
  OpenTofu, kubectl, git, jq, curl, openssl and yq.

## Examples

- `examples/new-cluster`: both modules, from an empty project.
  `evaluation.tfvars.example` sizes it for an evaluation: one zone, small nodes
  replaced without adding one first (a trial's quota has no room), and a database
  and snapshots that are deleted with the install.
- `examples/existing-cluster`: `modules/bree` alone, for a cluster you run. Turn
  on the APIs `new-cluster` lists first.

## Installing

From a project with billing:

```
cd gcp/examples/new-cluster
cp evaluation.tfvars.example evaluation.tfvars   # your project_id and region
tofu init && tofu apply -var-file=evaluation.tfvars
../../install .
```

`install` reads the configuration's `bree` output and installs. It's safe to
re-run, with the same `BREE_` variables each time. That restarts Substrate's egress
gateway, which every sandbox's traffic goes through, so do it while no agent works:

1. **Database roles**, in a one-shot `psql` Job. Creating roles needs a password
   login once, so it gives Cloud SQL's `postgres` user a random one, then replaces
   it with another that nothing keeps.
2. **Substrate**, from its own installer in its GKE shape, at the version
   `release.yaml` pins. Then `substrate/configure` keeps atelet on the sandbox nodes.
3. **Bree's chart**, with `platform/values.yaml`.

Without a public URL, reach it with the port-forward `install` prints. For a
public one, point your names at the address in `tofu output bree`, then:

```
BREE_PUBLIC_URL=https://bree.example.com \
BREE_WEBHOOK_URL=https://hooks.bree.example.com ../../install .
```

Google issues the certificate once the names resolve. [docs/setup.md](../docs/setup.md)
continues from step 2, with the setup code from:

```
kubectl --kubeconfig ../../../.cache/kubeconfig-bree -n bree-system \
  exec deploy/bree-core -c core -- /app/bin/bree eval \
  'Application.ensure_all_started(:tzdata); Bree.Release.setup_code()'
```

On Bree v0.2.0 `Bree.Release.setup_code` alone fails with `time_zone_not_found`.

**Back up the Secret `bree-system/bree-install-key`.** It wraps every organization's
data keys, and losing it loses their secrets.

## The metadata server

A pod gets its Google identity from `169.254.169.254`, so agents and build steps
must not reach it. NetworkPolicies deny link-local addresses to sandbox workers
and executors (the chart's `denyLinkLocal`) and to Substrate's egress gateway, and
no identity is granted to any of them.
`check-metadata` proves it for workers and executors on a live install, with a
control pod that must succeed:

```
../../check-metadata .
```

Keep kube-dns. Cloud DNS for GKE answers pods on a link-local address, which the
policies block.

## Deleting an install

`examples/new-cluster/teardown` deletes the example's install with the same
arguments you gave `tofu apply`. It removes what Kubernetes made first (the load
balancer, its certificate, PVC disks), runs `tofu destroy`, and runs `leftovers`.
It stops before deleting anything while the cluster, the database or the snapshots
are protected, as they are by default and aren't in the evaluation sizing.

`leftovers NAME PROJECT REGION` lists what it finds of an install: the cluster and
its disks, the network and load balancer, certificates no load balancer uses, the
database, buckets, the registry and service accounts.

## Into a cluster you already run

- **Kubernetes 1.37 or later,** Standard, with Workload Identity, Dataplane V2
  and its DNS endpoint.
- **Nodes for sandboxes, kept for them:** labeled `bree.dev/pool=sandbox` and
  tainted as above.
- **A private services connection** on its VPC, for Cloud SQL.
