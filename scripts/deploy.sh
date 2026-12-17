#!/usr/bin/env bash
set -euo pipefail

echo "=== Deploy ==="
echo "app:             ${APP}"
echo "tenant:          ${TENANT}"
echo "env:             ${ENV}"
echo "release hash:    ${RELEASE_HASH}"
echo "jira release id: ${JIRA_RELEASE_ID:-<none>}"
echo "================"

# Stand-in for the real deploy. Replace with helm/kubectl/terraform/etc.
sleep 2
echo "Deployed ${APP} to ${TENANT}/${ENV} @ ${RELEASE_HASH}"
