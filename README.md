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

### Stage Flux resources 

First, install Flux controllers and registers CRDs

```bash
kubectl apply -f ./addons/flux/base/gotk-components.yaml
```

Next, apply GitRepository + Kustomization (requires CRDs from above)

```bash
kubectl apply -k ./addons/flux/base
```

### Apply KubeFleet placement + staged rollout manifests:

Start by deploying the rollout strategy to be used by the two placements.

```bash
kubectl apply -f ./kubefleet/placements/flux/00-flux-rollout-staged-strategy.yaml
```

Stage the cluster-level resources (ClusterRole, ClusterRoleBindings and CustomResourceDefinitions) required to support use of Flux

```bash
kubectl apply -f ./kubefleet/placements/flux/01-crp-flux-system-cluster-components.yaml
```

Stage the `flux-system` Namespace and all its contents.

```bash
kubectl apply -f ./kubefleet/placements/flux/02-crp-flux-system-ns-components.yaml
```

Submit a staged rollout (update run) for both. These are both set to `Initialized` so the rollout doesn't start immediately.

```bash
kubectl apply -f ./kubefleet/placements/flux/03-flux-rollout-cluster-components.yaml
kubectl apply -f ./kubefleet/placements/flux/04-flux-rollout-ns-components.yaml
```

At this stage you can either patch the update run via kubectl, or use the [KubeFleet Headlamp plugin](https://github.com/kubefleet-dev/kubefleet-headlamp-plugin) to do the same.

Deploy the cluster-level resources first

```bash
kubectl patch clusterstagedupdaterrun flux-rollout-cluster-components --type merge -p '{"spec":{"state":"Run"}}'
```

Observe the rollout via kubectl or via Headlamp.

```bash
kubectl get clusterstagedupdaterun flux-rollout-cluster-components -o yaml
```

Once the rollout has completed, start the `flux-system` rollout.

```bash
kubectl patch clusterstagedupdaterrun flux-rollout-ns-components --type merge -p '{"spec":{"state":"Run"}}'
```

Observe the rollout via kubectl or via Headlamp.


```bash
kubectl get clusterstagedupdaterun flux-rollout-ns-components -o yaml
```

At completion, every selected cluster will have Flux configured and ready to receive application workloads from app teams.
 
## Repo Conventions

- Everything under addons/flux/base is treated as an atomic "distribution unit".
- Per-environment differences are applied via KubeFleet ResourceOverride and/or overlays.

---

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
KubeFleet tutorial pattern for staged promotions.