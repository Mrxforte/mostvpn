import hashlib
import hmac
import os
import secrets
from datetime import datetime, timedelta, timezone

import jwt
from cryptography.fernet import Fernet
from fastapi import HTTPException


def hash_password(password: str) -> str:
    salt = os.urandom(16)
    derived = hashlib.scrypt(password.encode(), salt=salt, n=2**14, r=8, p=1)
    return f'scrypt$16384${salt.hex()}${derived.hex()}'


def verify_password(password: str, stored: str) -> bool:
    try:
        _, cost, salt, digest = stored.split('$')
        derived = hashlib.scrypt(password.encode(), salt=bytes.fromhex(salt), n=int(cost), r=8, p=1)
        return hmac.compare_digest(derived, bytes.fromhex(digest))
    except (ValueError, TypeError):
        return False


def issue_jwt(user_id: int, secret: str) -> str:
    now = datetime.now(timezone.utc)
    return jwt.encode({'sub': str(user_id), 'iat': now, 'exp': now + timedelta(minutes=30)}, secret, algorithm='HS256')


def parse_jwt(token: str, secret: str) -> int:
    try:
        payload = jwt.decode(token, secret, algorithms=['HS256'], options={'require': ['sub', 'exp', 'iat']})
        return int(payload['sub'])
    except (jwt.PyJWTError, ValueError, KeyError):
        raise HTTPException(status_code=401, detail='Invalid or expired token')


def digest_token(raw: str) -> str:
    return hashlib.sha256(raw.encode()).hexdigest()


def new_subscription_token() -> str:
    return secrets.token_urlsafe(48)


def encrypt_uri(uri: str, key: str) -> str:
    return Fernet(key.encode()).encrypt(uri.encode()).decode()


def decrypt_uri(encrypted: str, key: str) -> str:
    return Fernet(key.encode()).decrypt(encrypted.encode()).decode()
