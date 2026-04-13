# platform-fleet

This repository is owned by Platform/SRE and defines:
- Fleet-level placement + progressive rollout policies using KubeFleet.
- FluxCD installation via pinned manifests (consistent versions across clusters).
- Baseline cluster configuration and onboarding primitives.

Key idea:
- Flux runs and reconciles **inside** each member cluster.
- KubeFleet orchestrates update of Flux and its configuration **across** clusters: placement, staging, approvals.

## Quickstart (Hub cluster)

Create `gotk-components.yaml` based on the version of Flux you want to run by installing the Flux CLI and then using this command:

```bash
flux install \
  --export \
  --components=source-controller,kustomize-controller,helm-controller,notification-controller \
  > gotk-components.yaml
```

Label member cluster(s) to contain appropriate environment labels: `staging`, `canary`, `production`.

Note: if you don't label any clusters, none will be selected to receive Flux resources and you won't be able to use staged rollout to publish Flux changes progressively.

1. Apply Flux base (pins Flux controllers and creates the flux-system):

```bash
# First pass: installs Flux controllers and registers CRDs
kubectl apply -f ./addons/flux/base/gotk-components.yaml

# Second pass: applies GitRepository + Kustomization (requires CRDs from above)
kubectl apply -k ./addons/flux/base
```

2. Apply KubeFleet placement + staged rollout manifests:

```bash
kubectl apply -f ./kubefleet/placements/flux/crp-flux-system.yaml
kubectl apply -f ./kubefleet/placements/flux/staged-strategy-flux.yaml
kubectl apply -f ./kubefleet/placements/flux/staged-run-flux
```

3. Observe rollout:

```bash
kubectl get crp flux-system -o yaml
kubectl get clusterstagedupdateruns
```

## Repo Conventions

- Everything under addons/flux/base is treated as an atomic "distribution unit".
- Per-environment differences are applied via KubeFleet ResourceOverride and/or overlays.

---

# 2) Docs files

## `docs/architecture-flux-fleet.md`

```markdown
# Architecture: KubeFleet + Flux (pinned manifests)

## Responsibilities
- Flux: per-cluster reconciliation from Git (GitRepository/Kustomization/HelmRelease, etc.).
- KubeFleet: multi-cluster placement, environment staging, approvals, safe rollouts.

## Why `flux-system` as the distribution unit?
KubeFleet ClusterResourcePlacement can select a Namespace. Selecting a Namespace propagates
the namespace and all namespaced objects within it to member clusters, which lets us treat
`flux-system` as a package.

## Rollout Mechanics

We set CRP `strategy.type: External` so updates do not immediately roll out. A
ClusterStagedUpdateRun triggers progressive staging/approval. This follows the core
KubeFleet tutorial pattern for staged promotions. 【4-3f9cdd】【1-f92fa7】