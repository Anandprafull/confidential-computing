from pydantic import BaseModel
from enum import Enum

class TenantState(str, Enum):
    TENANT_A = "TenantA"
    NEUTRAL = "Neutral"
    TENANT_B = "TenantB"

class UnifiedAttestationToken(BaseModel):
    tenant_id: str
    tee_type: str = "mock"
    measurements: dict
    handover_proof: str
    timestamp: str
