"""MOSTVPN control plane: accounts, subscriptions, devices and operator-provisioned endpoints.

No endpoint here starts a VPN tunnel or creates a user inside Xray/WireGuard.
"""
import base64
import os
from datetime import timedelta, timezone
from urllib.parse import urlsplit

from cryptography.fernet import Fernet
from fastapi import Depends, FastAPI, Header, HTTPException, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, ConfigDict, Field, field_validator
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from .database import Base, Credential, Device, Membership, Node, SubscriptionToken, User, make_session, utcnow
from .security import decrypt_uri, digest_token, encrypt_uri, hash_password, issue_jwt, new_subscription_token, parse_jwt, verify_password


class Register(BaseModel):
    email: str = Field(min_length=5, max_length=320)
    password: str = Field(min_length=12, max_length=128)
    @field_validator('email')
    @classmethod
    def normalize_email(cls, value: str) -> str:
        normalized = value.strip().lower()
        if '@' not in normalized or normalized.startswith('@') or normalized.endswith('@') or ' ' in normalized:
            raise ValueError('Invalid email')
        return normalized


class Login(BaseModel):
    email: str
    password: str


class DeviceIn(BaseModel):
    fingerprint: str = Field(min_length=16, max_length=128, pattern=r'^[A-Za-z0-9_.:-]+$')
    label: str = Field(min_length=1, max_length=80)


class NodeIn(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    country: str = Field(min_length=2, max_length=2, pattern=r'^[A-Z]{2}$')
    city: str = Field(min_length=2, max_length=80)
    protocol: str = Field(pattern=r'^(vless-xhttp|vless-reality|amneziawg|vmess|trojan|shadowsocks|hysteria2|socks5|wireguard)$')
    priority: int = Field(ge=1, le=9999)


class NodeState(BaseModel):
    enabled: bool
    healthy: bool


class Grant(BaseModel):
    days: int = Field(ge=1, le=366)
    max_devices: int = Field(ge=1, le=10)


class CredentialIn(BaseModel):
    user_id: int = Field(gt=0)
    node_id: int = Field(gt=0)
    uri: str = Field(min_length=15, max_length=8192)


class Settings(BaseModel):
    database_url: str
    jwt_secret: str
    encryption_key: str
    cors_origins: list[str] = []
    model_config = ConfigDict(extra='forbid')


def from_environment() -> Settings:
    jwt_secret = os.getenv('JWT_SECRET', '')
    encryption_key = os.getenv('CONFIG_ENCRYPTION_KEY', '')
    if len(jwt_secret) < 32:
        raise RuntimeError('JWT_SECRET must contain at least 32 characters')
    try:
        Fernet(encryption_key.encode())
    except (ValueError, TypeError):
        raise RuntimeError('CONFIG_ENCRYPTION_KEY must be a valid Fernet key') from None
    return Settings(database_url=os.getenv('DATABASE_URL', 'sqlite:///./mostvpn.db'), jwt_secret=jwt_secret,
                    encryption_key=encryption_key, cors_origins=[v.strip() for v in os.getenv('CORS_ORIGINS', '').split(',') if v.strip()])


def active(membership: Membership | None) -> bool:
    if membership is None or not membership.enabled:
        return False
    expiry = membership.expires_at
    if expiry.tzinfo is None:
        expiry = expiry.replace(tzinfo=timezone.utc)
    return expiry > utcnow()


def public_user(user: User, membership: Membership | None) -> dict:
    return {'id': user.id, 'email': user.email, 'is_admin': user.is_admin,
            'subscription_active': active(membership), 'expires_at': membership.expires_at.isoformat() if membership else None,
            'max_devices': membership.max_devices if membership else 0}


def public_node(node: Node) -> dict:
    return {'id': node.id, 'name': node.name, 'country': node.country, 'city': node.city,
            'protocol': node.protocol, 'priority': node.priority, 'available': node.enabled and node.healthy,
            'health_source': 'operator', 'last_checked_at': node.last_checked_at.isoformat() if node.last_checked_at else None}


def validate_uri(uri: str, protocol: str) -> bool:
    try:
        parsed = urlsplit(uri.strip())
    except ValueError:
        return False
    allowed = {'vless-xhttp': 'vless', 'vless-reality': 'vless', 'amneziawg': 'awg',
               'vmess': 'vmess', 'trojan': 'trojan', 'shadowsocks': 'ss',
               'hysteria2': 'hysteria2', 'socks5': 'socks5', 'wireguard': 'wireguard'}
    # VMess and some clients encode the whole config as the authority; other
    # schemes require an explicit server host. The node operator tests import.
    return parsed.scheme.lower() == allowed[protocol] and len(uri) <= 8192 and '\n' not in uri and '\r' not in uri and bool(parsed.netloc)


def create_app(settings: Settings | None = None) -> FastAPI:
    settings = settings or from_environment()
    engine, sessions = make_session(settings.database_url)
    Base.metadata.create_all(engine)
    app = FastAPI(title='MOSTVPN control plane', version='0.2.0', docs_url=None, redoc_url=None)
    app.add_middleware(CORSMiddleware, allow_origins=settings.cors_origins, allow_credentials=False,
                       allow_methods=['GET', 'POST', 'DELETE', 'PATCH'], allow_headers=['Authorization', 'Content-Type'])

    def db():
        with sessions() as session:
            yield session

    def current_user(authorization: str | None = Header(default=None), session: Session = Depends(db)) -> User:
        if not authorization or not authorization.startswith('Bearer '):
            raise HTTPException(401, 'Bearer token required')
        user = session.get(User, parse_jwt(authorization[7:], settings.jwt_secret))
        if user is None:
            raise HTTPException(401, 'Account unavailable')
        return user

    def admin(user: User = Depends(current_user)) -> User:
        if not user.is_admin:
            raise HTTPException(403, 'Admin required')
        return user

    def paid(user: User = Depends(current_user), session: Session = Depends(db)) -> User:
        if not active(session.get(Membership, user.id)):
            raise HTTPException(402, 'Subscription inactive')
        return user

    def configs_for(session: Session, user_id: int) -> list[dict]:
        rows = session.execute(select(Node, Credential).join(Credential, Credential.node_id == Node.id)
            .where(Credential.user_id == user_id, Credential.enabled.is_(True), Node.enabled.is_(True), Node.healthy.is_(True))
            .order_by(Node.priority, Node.id)).all()
        return [{**public_node(node), 'uri': decrypt_uri(credential.encrypted_uri, settings.encryption_key)} for node, credential in rows]

    @app.middleware('http')
    async def no_cache(request: Request, call_next):
        response = await call_next(request)
        response.headers['Cache-Control'] = 'no-store'
        response.headers['Referrer-Policy'] = 'no-referrer'
        response.headers['X-Content-Type-Options'] = 'nosniff'
        return response

    @app.get('/healthz')
    def health():
        return {'status': 'ok', 'vpn_tunnel': False}

    @app.post('/v1/auth/register', status_code=201)
    def register(body: Register, session: Session = Depends(db)):
        user = User(email=body.email, password_hash=hash_password(body.password))
        session.add(user)
        try:
            session.commit()
        except IntegrityError:
            session.rollback()
            raise HTTPException(409, 'Email already registered')
        return public_user(user, None)

    @app.post('/v1/auth/login')
    def login(body: Login, session: Session = Depends(db)):
        user = session.scalar(select(User).where(User.email == body.email.strip().lower()))
        if not user or not verify_password(body.password, user.password_hash):
            raise HTTPException(401, 'Invalid credentials')
        return {'access_token': issue_jwt(user.id, settings.jwt_secret), 'token_type': 'bearer', 'expires_in': 1800}

    @app.get('/v1/me')
    def me(user: User = Depends(current_user), session: Session = Depends(db)):
        return public_user(user, session.get(Membership, user.id))

    @app.get('/v1/locations')
    def locations(session: Session = Depends(db), _: User = Depends(current_user)):
        return [public_node(node) for node in session.scalars(select(Node).where(Node.enabled.is_(True)).order_by(Node.priority, Node.id))]

    @app.get('/v1/configs')
    def configurations(user: User = Depends(paid), session: Session = Depends(db)):
        return {'profiles': configs_for(session, user.id), 'connected': False,
                'notice': 'Server readiness does not prove working VPN traffic; client must verify tunnel and DNS.'}

    @app.get('/v1/devices')
    def devices(user: User = Depends(current_user), session: Session = Depends(db)):
        return [{'id': d.id, 'label': d.label, 'fingerprint': d.fingerprint, 'created_at': d.created_at.isoformat()}
                for d in session.scalars(select(Device).where(Device.user_id == user.id).order_by(Device.id))]

    @app.post('/v1/devices', status_code=201)
    def add_device(body: DeviceIn, user: User = Depends(paid), session: Session = Depends(db)):
        existing = session.scalar(select(Device).where(Device.user_id == user.id, Device.fingerprint == body.fingerprint))
        if existing:
            existing.label = body.label
            session.commit()
            return {'id': existing.id, 'label': existing.label}
        limit = session.get(Membership, user.id).max_devices
        count = len(session.scalars(select(Device.id).where(Device.user_id == user.id)).all())
        if count >= limit:
            raise HTTPException(409, 'Device limit reached')
        device = Device(user_id=user.id, fingerprint=body.fingerprint, label=body.label)
        session.add(device)
        session.commit()
        return {'id': device.id, 'label': device.label}

    @app.delete('/v1/devices/{device_id}', status_code=204)
    def delete_device(device_id: int, user: User = Depends(current_user), session: Session = Depends(db)):
        device = session.get(Device, device_id)
        if not device or device.user_id != user.id:
            raise HTTPException(404, 'Device not found')
        session.delete(device)
        session.commit()
        return Response(status_code=204)

    @app.post('/v1/subscription/token', status_code=201)
    def rotate_subscription_token(user: User = Depends(paid), session: Session = Depends(db)):
        for record in session.scalars(select(SubscriptionToken).where(SubscriptionToken.user_id == user.id, SubscriptionToken.revoked.is_(False))):
            record.revoked = True
        raw = new_subscription_token()
        session.add(SubscriptionToken(user_id=user.id, token_hash=digest_token(raw)))
        session.commit()
        # Caller constructs an HTTPS URL with this secret. No secret is stored in plaintext.
        return {'token': raw, 'path': f'/v1/subscription/{raw}', 'notice': 'Treat this URL as a password; rotating revokes previous URLs.'}

    @app.get('/v1/subscription/{token}')
    def subscription(token: str, session: Session = Depends(db)):
        record = session.scalar(select(SubscriptionToken).where(SubscriptionToken.token_hash == digest_token(token), SubscriptionToken.revoked.is_(False)))
        if record is None or not active(session.get(Membership, record.user_id)):
            raise HTTPException(404, 'Subscription unavailable')
        profiles = configs_for(session, record.user_id)
        payload = '\n'.join(item['uri'] for item in profiles).encode()
        return Response(base64.b64encode(payload), media_type='text/plain; charset=utf-8', headers={'Cache-Control': 'no-store'})

    @app.get('/v1/admin/users')
    def list_users(_: User = Depends(admin), session: Session = Depends(db)):
        users = session.scalars(select(User).order_by(User.id)).all()
        return [public_user(user, session.get(Membership, user.id)) for user in users]

    @app.post('/v1/admin/users/{user_id}/disable')
    def disable_membership(user_id: int, _: User = Depends(admin), session: Session = Depends(db)):
        membership = session.get(Membership, user_id)
        if membership is None:
            raise HTTPException(404, 'Subscription not found')
        membership.enabled = False
        session.commit()
        return {'user_id': user_id, 'subscription_active': False}

    @app.post('/v1/admin/users/{user_id}/grant')
    def grant(user_id: int, body: Grant, _: User = Depends(admin), session: Session = Depends(db)):
        target = session.get(User, user_id)
        if target is None:
            raise HTTPException(404, 'User not found')
        membership = session.get(Membership, user_id)
        if membership is None:
            membership = Membership(user_id=user_id, expires_at=utcnow(), max_devices=body.max_devices)
            session.add(membership)
        expiry = membership.expires_at
        if expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        membership.expires_at = max(expiry, utcnow()) + timedelta(days=body.days)
        membership.max_devices = body.max_devices
        membership.enabled = True
        session.commit()
        return public_user(target, membership)

    @app.get('/v1/admin/nodes')
    def list_nodes(_: User = Depends(admin), session: Session = Depends(db)):
        return [public_node(node) for node in session.scalars(select(Node).order_by(Node.priority, Node.id))]

    @app.post('/v1/admin/nodes', status_code=201)
    def create_node(body: NodeIn, _: User = Depends(admin), session: Session = Depends(db)):
        node = Node(**body.model_dump())
        session.add(node)
        session.commit()
        return public_node(node)

    @app.patch('/v1/admin/nodes/{node_id}')
    def change_node(node_id: int, body: NodeState, _: User = Depends(admin), session: Session = Depends(db)):
        node = session.get(Node, node_id)
        if node is None:
            raise HTTPException(404, 'Node not found')
        node.enabled = body.enabled
        node.healthy = body.healthy
        node.last_checked_at = utcnow()
        session.commit()
        return public_node(node)

    @app.post('/v1/admin/credentials', status_code=201)
    def add_credential(body: CredentialIn, _: User = Depends(admin), session: Session = Depends(db)):
        node = session.get(Node, body.node_id)
        if node is None or session.get(User, body.user_id) is None:
            raise HTTPException(404, 'Node or user not found')
        if not validate_uri(body.uri, node.protocol):
            raise HTTPException(422, 'Invalid URI for node protocol')
        credential = session.scalar(select(Credential).where(Credential.node_id == node.id, Credential.user_id == body.user_id))
        if credential is None:
            credential = Credential(node_id=node.id, user_id=body.user_id, encrypted_uri='')
            session.add(credential)
        credential.encrypted_uri = encrypt_uri(body.uri.strip(), settings.encryption_key)
        credential.enabled = True
        session.commit()
        return {'node_id': node.id, 'user_id': body.user_id, 'stored': True}

    @app.delete('/v1/admin/credentials/{node_id}/{user_id}', status_code=204)
    def revoke_credential(node_id: int, user_id: int, _: User = Depends(admin), session: Session = Depends(db)):
        credential = session.scalar(select(Credential).where(Credential.node_id == node_id, Credential.user_id == user_id))
        if credential is None:
            raise HTTPException(404, 'Credential not found')
        session.delete(credential)
        session.commit()
        return Response(status_code=204)

    return app


