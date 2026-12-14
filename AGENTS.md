# AGENTS.md: bree-infra

How Bree is installed: the release manifest, the package, the one-node appliance and the cloud modules (ADR 0029).

## Read first

This repo is one project of Bree. The rules that apply to every Bree repo are in the home repo:

- `../AGENTS.md` when this repo is checked out inside the home repo, or [breehq/bree/AGENTS.md](https://github.com/breehq/bree/blob/main/AGENTS.md)
- [docs/architecture.md](https://github.com/breehq/bree/blob/main/docs/architecture.md) and [docs/decisions/](https://github.com/breehq/bree/tree/main/docs/decisions), ADR 0029 above all

## Scope

- **Kubernetes is the only target.** The package names what it needs from the platform (the contract in ADR 0029) and never a cloud's own service. Cloud specifics live in that cloud's module.
- **This repo builds no images.** Each component's repo publishes its own; `release.yaml` pins them.
- **Nothing about Bree's own hosted install belongs here:** no account ids, domains, state or secrets. This repo is public, and what's in it is for every company that runs Bree.

## Working here

- `appliance/appliance up|down|status|probe` builds and deletes a disposable appliance on k3d. Change the install, then `down` and `up` to prove it from nothing.
- The chart takes only what the platform contract names: Secrets the platform made, a registry's prefixes, public URLs. Platform pieces (Postgres, the registry, Substrate's install) are the appliance's, in `appliance/`, not the chart's.
- Substrate is installed with its own `ate-setup` from its source at the pinned tag, from its release images, with the core's identity allowed through its router and API: in its in-cluster shape (`--kind`) on the appliance, on EKS (`aws/install`) with its external database and S3 snapshots, the cloud's own patches in `aws/substrate/`, and on GKE (`gcp/install`) with Cloud SQL through its Auth Proxy and Cloud Storage snapshots.
- What Bree changes in a Substrate install after `ate-setup` lives in `substrate/configure`, for every install shape: change it there, not in one install's script.
- Every download is pinned in `release.yaml` and checked against a checksum.
- The tools are plain installs: Docker, kubectl, Go, git, jq, curl, openssl and yq. Nothing here assumes Nix.
- Never commit what the appliance generates: `.cache/` holds the install's keys.
