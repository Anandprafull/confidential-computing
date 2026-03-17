#!/bin/bash
set -euo pipefail

NODE="node1"
TENANT="acme"
POLICY="beta"
DB_PATH="./data/registry.db"

echo "=== Step 1: Claim $NODE for tenant '$TENANT' ==="
CLAIM=$(curl -s -X POST "http://localhost:8000/tenant/$TENANT/claim/$NODE")
echo "$CLAIM" | jq .

echo "=== Step 2: Handover $NODE to policy '$POLICY' ==="
HANDOVER=$(curl -s -X POST "http://localhost:8000/handover/$NODE/$POLICY")
HANDOVER_PROOF=$(echo "$HANDOVER" | jq -r .proof)
echo "Handover output:"
echo "$HANDOVER" | jq .
echo "Handover proof: $HANDOVER_PROOF"

echo "=== Step 3: Get attestation token ==="
TOKEN=$(curl -s "http://localhost:8001/attest/$NODE")
TOKEN_WITH_PROOF=$(echo "$TOKEN" | jq -c --arg proof "$HANDOVER_PROOF" --arg tenant "$TENANT" \
    '.handover_proof = $proof | .tenant_id = $tenant')
echo "Attestation token with tenant and proof:"
echo "$TOKEN_WITH_PROOF" | jq .

echo "=== Step 4: Request secret from KBS ==="
SECRET_RESPONSE=$(curl -s -w "%{http_code}" -X POST "http://localhost:8002/secret" \
    -H "Content-Type: application/json" \
    -d "$TOKEN_WITH_PROOF")
HTTP_CODE="${SECRET_RESPONSE: -3}"          
SECRET_BODY="${SECRET_RESPONSE:0:${#SECRET_RESPONSE}-3}"  

if [[ "$HTTP_CODE" != "200" ]]; then
    echo "❌ Error: KBS returned HTTP $HTTP_CODE"
    echo "$SECRET_BODY"
else
    echo "✅ Secret returned by KBS:"
    echo "$SECRET_BODY" | jq .
fi

echo "=== Step 5: Audit log (SQLite DB) ==="
if [[ -f "$DB_PATH" ]]; then
    sqlite3 "$DB_PATH" "SELECT * FROM nodes;" | awk -F"|" '{print "Node: "$1", Tenant: "$2", State: "$3", Last Proof: "$4}'
else
    echo "❌ Database not found at $DB_PATH"
fi
