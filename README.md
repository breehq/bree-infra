# bree-infra

How a company installs [Bree](https://github.com/breehq/bree) and keeps it
running: what a release is made of, the package that installs it on
Kubernetes, the one-node appliance, and, later, modules that build the
platform on a cloud. See [ADR 0029](https://github.com/breehq/bree/blob/main/docs/decisions/0029-installs.md).

Bree installs on Kubernetes (1.37 or later), and on nothing else: Agent
Substrate, which runs Bree's sandboxes, is built on it. What differs between
installs is the platform around the cluster: Postgres, object storage, a
registry, a key service, workload identity and a way in from the internet.
Each has an in-cluster default for the appliance and a managed service on a
cloud.

## What's here

- `release.yaml`: the versions a release runs. A tag on this repo is a release.
- `charts/bree/`: Bree's package, a Helm chart. It installs the core, the
  gateways, the builder and the sandboxes' worker pool on a cluster that runs
  Agent Substrate, and takes its database, registry, keys and URLs from the
  platform.
- `appliance/`: the whole install on one machine: k3s in Docker, Agent
  Substrate, CloudNativePG, a registry, and the chart.
- `aws/` and `gcp/`: the platform on EKS and on GKE, as OpenTofu modules, with a
  script that installs Substrate and the chart on it. Both are works in progress.

## The appliance

It needs Docker, kubectl, git, jq, curl, openssl and
[yq](https://github.com/mikefarah/yq); it fetches k3d, Helm, Substrate's
installer (`ate-setup`) and `kubectl-ate` itself, at the versions
`release.yaml` pins, and checks them against their checksums.

```bash
appliance/appliance up      # create the cluster and install everything
appliance/appliance status  # what's running
appliance/appliance down    # delete it and its data
```

Bree is then at `http://localhost:8480` (`BREE_APPLIANCE_PORT` changes it).
[docs/setup.md](docs/setup.md) takes it from there to a working Bree: public
URLs, the GitHub App, your organization and its repositories.

It's disposable: `down` and `up` rebuild it from nothing. By default it builds
Bree's images from the checkouts beside this one (`BREE_SOURCE`, the home repo
this repo is cloned into); `BREE_IMAGES=release` installs the published images
`release.yaml` pins instead.

The appliance isn't highly available: one machine holds everything, and the
install's keys sit on its disk. It's for evaluations and small teams.

## License

[Apache License 2.0](LICENSE). See [NOTICE](NOTICE).
