#!/usr/bin/env bash
set -euo pipefail

HUB_CONTEXT="${HUB_CONTEXT:-hub}"

echo "Applying Flux CRDs to hub..."
kubectl apply -f ./addons/flux/base/gotk-components.yaml

echo "Applying Flux base to hub (staging manifests on hub)..."
kubectl --context "$HUB_CONTEXT" apply -k ./addons/flux/base

echo "Applying KubeFleet placement and staged strategy..."
kubectl --context "$HUB_CONTEXT" apply -f ./kubefleet/placements/flux/crp-flux-system.yaml
kubectl --context "$HUB_CONTEXT" apply -f ./kubefleet/placements/flux/staged-strategy-flux.yaml

echo "Triggering staged rollout..."
kubectl --context "$HUB_CONTEXT" apply -f ./kubefleet/placements/flux/staged-run-flux.yaml

echo "Observe status:"
kubectl --context "$HUB_CONTEXT" get crp flux-system
kubectl --context "$HUB_CONTEXT" get clusterstagedupdateruns