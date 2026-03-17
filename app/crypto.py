from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives import serialization
import base64, json
from datetime import datetime

private_key = ec.generate_private_key(ec.SECP256R1())

def sign_handover_proof(data: dict) -> str:
    signature = private_key.sign(json.dumps(data).encode(), ec.ECDSA(hashes.SHA256()))
    return base64.b64encode(signature).decode()
