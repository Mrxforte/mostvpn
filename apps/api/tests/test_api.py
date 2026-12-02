import base64
import tempfile
from datetime import timedelta

import pytest
from cryptography.fernet import Fernet
from fastapi.testclient import TestClient
from sqlalchemy import select

from mostvpn_api.app import Settings, create_app
from mostvpn_api.database import Membership, User, make_session, utcnow


@pytest.fixture
def setup():
    with tempfile.TemporaryDirectory() as directory:
        url = f'sqlite:///{directory}/api.db'
        settings = Settings(database_url=url, jwt_secret='a' * 48, encryption_key=Fernet.generate_key().decode())
        with TestClient(create_app(settings)) as client:
            yield client, url


def register(client, email='user@example.com'):
    response = client.post('/v1/auth/register', json={'email': email, 'password': 'correct-horse-battery-staple'})
    assert response.status_code == 201, response.text
    login = client.post('/v1/auth/login', json={'email': email, 'password': 'correct-horse-battery-staple'})
    assert login.status_code == 200
    return response.json()['id'], {'Authorization': f"Bearer {login.json()['access_token']}"}


def promote(url, user_id):
    _, sessions = make_session(url)
    with sessions() as session:
        session.get(User, user_id).is_admin = True
        session.commit()


def test_registration_auth_and_access_control(setup):
    client, url = setup
    _, user = register(client)
    assert client.post('/v1/auth/register', json={'email': 'USER@example.com', 'password': 'correct-horse-battery-staple'}).status_code == 409
    assert client.post('/v1/auth/login', json={'email': 'user@example.com', 'password': 'wrong'}).status_code == 401
    assert client.get('/v1/me', headers=user).json()['subscription_active'] is False
    assert client.get('/v1/configs', headers=user).status_code == 402
    assert client.get('/v1/configs').status_code == 401
    assert client.post('/v1/admin/nodes', headers=user, json={'name':'Finland','country':'FI','city':'Helsinki','protocol':'vless-reality','priority':1}).status_code == 403
    assert client.get('/healthz').json()['vpn_tunnel'] is False


def test_subscription_failover_and_revocation(setup):
    client, url = setup
    admin_id, admin = register(client, 'admin@example.com')
    promote(url, admin_id)
    user_id, user = register(client)
    grant = client.post(f'/v1/admin/users/{user_id}/grant', headers=admin, json={'days':30,'max_devices':1})
    assert grant.status_code == 200 and grant.json()['subscription_active']
    nodes = []
    for protocol, priority in [('vless-reality', 20), ('vless-xhttp', 10)]:
        node = client.post('/v1/admin/nodes', headers=admin, json={'name':protocol,'country':'FI','city':'Helsinki','protocol':protocol,'priority':priority})
        assert node.status_code == 201
        nodes.append(node.json()['id'])
    assert client.get('/v1/configs', headers=user).json()['profiles'] == []
    for idx, node_id in enumerate(nodes):
        uri = f'vless://123e4567-e89b-12d3-a456-42661417400{idx}@example.org:443?security=reality#test{idx}'
        result = client.post('/v1/admin/credentials', headers=admin, json={'user_id':user_id,'node_id':node_id,'uri':uri})
        assert result.status_code == 201, result.text
        assert client.patch(f'/v1/admin/nodes/{node_id}', headers=admin, json={'healthy':True,'enabled':True}).status_code == 200
    profiles = client.get('/v1/configs', headers=user).json()['profiles']
    assert [p['priority'] for p in profiles] == [10,20]
    assert all(p['uri'].startswith('vless://') for p in profiles)
    token1 = client.post('/v1/subscription/token', headers=user).json()['token']
    export = client.get(f'/v1/subscription/{token1}')
    assert export.status_code == 200 and export.headers['cache-control'] == 'no-store'
    assert len(base64.b64decode(export.content).decode().splitlines()) == 2
    token2 = client.post('/v1/subscription/token', headers=user).json()['token']
    assert token1 != token2 and client.get(f'/v1/subscription/{token1}').status_code == 404
    assert client.patch(f'/v1/admin/nodes/{nodes[1]}', headers=admin, json={'healthy':False,'enabled':True}).status_code == 200
    assert len(client.get('/v1/configs', headers=user).json()['profiles']) == 1
    _, sessions = make_session(url)
    with sessions() as session:
        session.get(Membership,user_id).expires_at = utcnow() - timedelta(minutes=1)
        session.commit()
    assert client.get('/v1/configs', headers=user).status_code == 402
    assert client.get(f'/v1/subscription/{token2}').status_code == 404


def test_device_limit_owner_and_invalid_credential(setup):
    client, url = setup
    admin_id, admin = register(client, 'admin@example.com')
    promote(url, admin_id)
    first_id, first = register(client)
    _, other = register(client, 'other@example.com')
    client.post(f'/v1/admin/users/{first_id}/grant', headers=admin, json={'days':30, 'max_devices':1})
    device = client.post('/v1/devices', headers=first, json={'fingerprint':'a1b2c3d4e5f60708','label':'My phone'})
    assert device.status_code == 201
    assert client.post('/v1/devices', headers=first, json={'fingerprint':'a1b2c3d4e5f60708','label':'New name'}).status_code == 201
    assert client.post('/v1/devices', headers=first, json={'fingerprint':'b1b2c3d4e5f60708','label':'Second'}).status_code == 409
    assert client.delete(f"/v1/devices/{device.json()['id']}", headers=other).status_code == 404
    assert client.delete(f"/v1/devices/{device.json()['id']}", headers=first).status_code == 204
    node = client.post('/v1/admin/nodes', headers=admin, json={'name':'Finland','country':'FI','city':'Helsinki','protocol':'vless-reality','priority':1}).json()['id']
    invalid = client.post('/v1/admin/credentials', headers=admin, json={'user_id':first_id,'node_id':node,'uri':'https://example.org/not-a-vpn-key'})
    assert invalid.status_code == 422
    assert 'uri' not in client.get('/v1/locations', headers=other).text


def test_admin_can_disable_access_and_public_nodes_hide_credentials(setup):
    client, url = setup
    admin_id, admin = register(client, 'admin@example.com')
    promote(url, admin_id)
    user_id, user = register(client)
    assert client.get('/v1/admin/users', headers=user).status_code == 403
    assert client.get('/v1/admin/users', headers=admin).json()[-1]['id'] == user_id
    assert client.post(f'/v1/admin/users/{user_id}/grant', headers=admin, json={'days':30,'max_devices':2}).status_code == 200
    node = client.post('/v1/admin/nodes', headers=admin, json={'name':'Germany','country':'DE','city':'Berlin','protocol':'vless-reality','priority':1}).json()['id']
    uri = 'vless://123e4567-e89b-12d3-a456-426614174000@example.org:443'
    assert client.post('/v1/admin/credentials', headers=admin, json={'user_id':user_id,'node_id':node,'uri':uri}).status_code == 201
    assert uri not in client.get('/v1/locations', headers=user).text
    assert uri not in client.get('/v1/admin/nodes', headers=admin).text
    assert client.post(f'/v1/admin/users/{user_id}/disable', headers=admin).status_code == 200
    assert client.post('/v1/subscription/token', headers=user).status_code == 402
