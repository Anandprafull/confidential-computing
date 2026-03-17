#!/bin/bash
set -euo pipefail

echo "=== Claim node1 for tenant 'acme' ==="
CLAIM=$(curl -s -X POST http://localhost:8000/tenant/acme/claim/node1)
echo "$CLAIM" | jq .

echo "=== Handover node1 to policy 'beta' ==="
HANDOVER_PROOF=$(curl -s -X POST http://localhost:8000/handover/node1/beta | jq -r .proof)
echo "Handover proof: $HANDOVER_PROOF"

echo "=== Get attestation token (mock) ==="
TOKEN=$(curl -s http://localhost:8001/attest/node1)
echo "Raw token from attestation service:"
echo "$TOKEN" | jq .

echo "=== Inject handover proof and tenant_id ==="
TOKEN_WITH_PROOF=$(echo "$TOKEN" | jq --arg proof "$HANDOVER_PROOF" --arg tenant "acme" \
    '.handover_proof = $proof | .tenant_id = $tenant')
echo "Token with proof and tenant_id:"
echo "$TOKEN_WITH_PROOF" | jq .


echo "=== Request secret ==="
SECRET=$(curl -s -X POST http://localhost:8002/secret \
    -H "Content-Type: application/json" \
    --data-raw "$TOKEN_WITH_PROOF")

echo "Secret service response (raw):"
echo "$SECRET"

# Only try to jq it if it looks like JSON
if echo "$SECRET" | grep -q "{"; then
    echo "Parsed Secret:"
    echo "$SECRET" | jq .
fi
