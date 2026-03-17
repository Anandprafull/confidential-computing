from fastapi import FastAPI, HTTPException
from .models import UnifiedAttestationToken, TenantState
from .crypto import sign_handover_proof
import sqlite3, json
from datetime import datetime
import requests

conn = sqlite3.connect("/app/data/registry.db", check_same_thread=False)
conn.execute("""CREATE TABLE IF NOT EXISTS nodes 
    (node_id TEXT PRIMARY KEY, tenant_id TEXT, state TEXT, last_proof TEXT)""")

control_app = FastAPI(title="Domain Controller")
@control_app.post("/tenant/{tenant_id}/claim/{node_id}")
def claim_node(tenant_id: str, node_id: str):
    conn.execute("INSERT OR REPLACE INTO nodes VALUES (?,?,?,?)", (node_id, tenant_id, TenantState.TENANT_A.value, ""))
    return {"status": "claimed", "node": node_id}

@control_app.post("/handover/{node_id}/{new_tenant}")
def handover(node_id: str, new_tenant: str):
    row = conn.execute("SELECT state FROM nodes WHERE node_id=?", (node_id,)).fetchone()
    if not row or row[0] != TenantState.TENANT_A.value:
        raise HTTPException(400, "Invalid state")
    proof_data = {"from": row[0], "to": "Neutral", "sanitized": True, "time": str(datetime.now())}
    proof = sign_handover_proof(proof_data)
    conn.execute("UPDATE nodes SET tenant_id=?, state=?, last_proof=? WHERE node_id=?", (new_tenant, TenantState.NEUTRAL.value, proof, node_id))
    conn.execute("UPDATE nodes SET state=? WHERE node_id=?", (TenantState.TENANT_B.value, node_id))
    return {"status": "handover complete", "proof": proof}

attest_app = FastAPI(title="Attestation Service")
@attest_app.get("/attest/{node_id}")
def get_token(node_id: str):
    row = conn.execute("SELECT tenant_id, state, last_proof FROM nodes WHERE node_id=?", (node_id,)).fetchone()
    token = UnifiedAttestationToken(tenant_id=row[0] if row else "unknown", measurements={"mock_firmware": "abc123"}, handover_proof=row[2] if row else "", timestamp=str(datetime.now()))
    return token.model_dump()

kbs_app = FastAPI(title="Mock Key Broker Service")
@kbs_app.post("/secret")
def get_secret(token: dict):
    r = requests.post("http://policy-engine:8181/v1/data/policy/allow", json={"input": token})
    if r.json().get("result", False):
        return {"secret": "super-secret-tenant-key-123"}
    raise HTTPException(403, "Attestation failed")
