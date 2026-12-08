import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { X509Certificate, createPrivateKey, generateKeyPairSync, verify } from 'node:crypto';
import { mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import test, { after, before } from 'node:test';

import { appleClient, prepareSigning } from './provision.mjs';

const bundleId = 'com.a7345678.blockbattle';
const now = Date.parse('2026-12-08T00:00:00Z');
const expirationDate = '2027-12-08T00:00:00Z';
let distributionCertificate;
let signingPublicKey;
let temporary;

before(() => {
  temporary = mkdtempSync(join(tmpdir(), 'apple-signing-test-'));
  const keyPath = join(temporary, 'key.pem');
  const certificatePath = join(temporary, 'cert.pem');
  execFileSync('openssl', [
    'req', '-x509', '-newkey', 'rsa:2048', '-nodes', '-days', '1',
    '-subj', '/CN=Synthetic Apple Signing Test', '-keyout', keyPath, '-out', certificatePath,
  ], { stdio: 'ignore' });
  assert.equal(createPrivateKey(readFileSync(keyPath)).asymmetricKeyType, 'rsa');
  const certificate = new X509Certificate(readFileSync(certificatePath));
  signingPublicKey = certificate.publicKey.export({ type: 'spki', format: 'der' });
  distributionCertificate = {
    id: 'cert-current',
    attributes: { certificateType: 'DISTRIBUTION', expirationDate, certificateContent: certificate.raw.toString('base64') },
  };
});

after(() => {
  rmSync(temporary, { recursive: true, force: true });
});

const bundle = { id: 'bundle-1', attributes: { identifier: bundleId } };
const profile = {
  id: 'profile-current',
  attributes: { profileType: 'IOS_APP_STORE', profileState: 'ACTIVE', expirationDate, profileContent: 'fixture' },
};

function mockApple({ certificates, profiles, profileCertificates, issueCertificate = false, bundles = [bundle] }) {
  const writes = [];
  const issuedProfile = { ...profile, id: 'profile-new' };
  async function request(method, path, data) {
    if (method === 'POST') {
      writes.push({ path, data });
      if (path === '/v1/certificates' && issueCertificate) return { data: distributionCertificate };
      if (path === '/v1/profiles') return { data: issuedProfile };
      assert.fail(`Unexpected write to ${path}`);
    }
    if (path.startsWith('/v1/bundleIds?')) return { data: bundles };
    if (path.startsWith('/v1/certificates?')) return { data: certificates };
    if (path.startsWith('/v1/bundleIds/bundle-1/profiles?')) return { data: profiles };
    if (path.startsWith('/v1/profiles/profile-current/certificates?')) return { data: profileCertificates };
    assert.fail(`Unexpected read from ${path}`);
  }
  return { request, writes, issuedProfile };
}

function prepare(request) {
  return prepareSigning(request, { bundleId, now, publicKey: signingPublicKey, createCsr: () => 'fixture CSR' });
}

test('reuse the valid team certificate and profile without making Apple writes', async () => {
  const mock = mockApple({ certificates: [distributionCertificate], profiles: [profile], profileCertificates: [distributionCertificate] });
  const result = await prepare(mock.request);
  assert.equal(result.certificate.id, distributionCertificate.id);
  assert.equal(result.profile.id, profile.id);
  assert.equal(result.reusedCertificate, true);
  assert.equal(result.reusedProfile, true);
  assert.deepEqual(mock.writes, []);
});

test('issue a certificate and profile when the stored certificate expired', async () => {
  const expired = {
    ...distributionCertificate,
    attributes: { ...distributionCertificate.attributes, expirationDate: '2026-12-07T00:00:00Z' },
  };
  const mock = mockApple({ certificates: [expired], profiles: [], issueCertificate: true });
  const result = await prepare(mock.request);
  assert.equal(result.profile.id, mock.issuedProfile.id);
  assert.equal(result.reusedCertificate, false);
  assert.deepEqual(mock.writes[0], {
    path: '/v1/certificates',
    data: { type: 'certificates', attributes: { certificateType: 'DISTRIBUTION', csrContent: 'fixture CSR' } },
  });
  assert.deepEqual(mock.writes[1].data.relationships, {
    bundleId: { data: { type: 'bundleIds', id: bundle.id } },
    certificates: { data: [{ type: 'certificates', id: distributionCertificate.id }] },
  });
});

test('an app profile linked to a different certificate is replaced without reissuing the team certificate', async () => {
  const mock = mockApple({ certificates: [distributionCertificate], profiles: [profile], profileCertificates: [{ id: 'other-cert' }] });
  const result = await prepare(mock.request);
  assert.equal(result.profile.id, mock.issuedProfile.id);
  assert.equal(result.reusedCertificate, true);
  assert.deepEqual(mock.writes.map(({ path }) => path), ['/v1/profiles']);
});

test('an unregistered Bundle ID is rejected before asking Apple to issue signing material', async () => {
  const mock = mockApple({ bundles: [] });
  await assert.rejects(prepare(mock.request), /no registered iOS Bundle ID/);
  assert.deepEqual(mock.writes, []);
});

test('provisioning authenticates with the team issuer and a valid ES256 token', async () => {
  const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'P-256' });
  const signingKey = privateKey.export({ type: 'pkcs8', format: 'pem' });
  const client = appleClient({
    keyId: 'FAKEKEY123',
    issuerId: 'test-team-issuer',
    privateKey: signingKey,
    send: async (url, { headers }) => {
      assert.equal(url.origin, 'https://api.appstoreconnect.apple.com');
      const [header, claims, signature] = headers.Authorization.slice('Bearer '.length).split('.');
      assert.equal(JSON.parse(Buffer.from(header, 'base64url')).kid, 'FAKEKEY123');
      const payload = JSON.parse(Buffer.from(claims, 'base64url'));
      assert.equal(payload.iss, 'test-team-issuer');
      assert.equal(payload.sub, undefined);
      assert.equal(verify('sha256', Buffer.from(`${header}.${claims}`), {
        key: publicKey, dsaEncoding: 'ieee-p1363',
      }, Buffer.from(signature, 'base64url')), true);
      return { ok: true, json: async () => ({ data: [] }) };
    },
  });
  await client('GET', '/v1/certificates');
  await assert.rejects(client('GET', 'https://other.invalid/v1/certificates'), /pagination origin/);
});
