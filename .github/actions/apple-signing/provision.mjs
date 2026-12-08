import { createPrivateKey, createPublicKey, sign, X509Certificate, randomBytes } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const apiOrigin = 'https://api.appstoreconnect.apple.com';
const certificateType = 'DISTRIBUTION';
const profileType = 'IOS_APP_STORE';

class AppleApiError extends Error {
  constructor(method, path, response, body) {
    const detail = body?.errors?.map(({ code, title }) => [code, title].join(' ')).join(', ');
    super(`Apple ${method} ${path.split('?')[0]} returned HTTP ${response.status}${detail ? ` (${detail})` : ''}`);
    this.status = response.status;
  }
}

export function appleClient({ keyId, issuerId, privateKey, send = fetch }) {
  const key = createPrivateKey(privateKey);
  const encode = (value) => Buffer.from(JSON.stringify(value)).toString('base64url');
  return async (method, path, data) => {
    const url = new URL(path, apiOrigin);
    if (url.origin !== apiOrigin) throw new Error('Unexpected App Store Connect pagination origin.');
    const now = Math.floor(Date.now() / 1000);
    const unsigned = [
      encode({ alg: 'ES256', kid: keyId, typ: 'JWT' }),
      encode({ iss: issuerId, iat: now, exp: now + 300, aud: 'appstoreconnect-v1' }),
    ].join('.');
    const signature = sign('sha256', Buffer.from(unsigned), { key, dsaEncoding: 'ieee-p1363' });
    const response = await send(url, {
      method,
      redirect: 'error',
      headers: {
        Authorization: `Bearer ${unsigned}.${signature.toString('base64url')}`,
        'Content-Type': 'application/json',
      },
      body: data === undefined ? undefined : JSON.stringify({ data }),
      signal: AbortSignal.timeout(30_000),
    });
    const body = await response.json();
    if (!response.ok) throw new AppleApiError(method, url.pathname, response, body);
    return body;
  };
}

async function all(request, path) {
  const records = [];
  while (path) {
    const page = await request('GET', path);
    records.push(...page.data);
    path = page.links?.next;
  }
  return records;
}

function validAfterNow(date, now) {
  return Date.parse(date) > now;
}

function matchingCertificate(certificates, publicKey, now) {
  return certificates
    .filter(({ attributes: { certificateType: type, expirationDate, certificateContent } }) =>
      type === certificateType &&
      validAfterNow(expirationDate, now) &&
      certificateContent &&
      new X509Certificate(Buffer.from(certificateContent, 'base64')).publicKey
        .export({ type: 'spki', format: 'der' }).equals(publicKey))
    .sort((a, b) => Date.parse(b.attributes.expirationDate) - Date.parse(a.attributes.expirationDate))[0];
}

async function findProfile(request, bundle, certificate, now) {
  const profiles = await all(request, `/v1/bundleIds/${bundle.id}/profiles?limit=200`);
  for (const profile of profiles) {
    const { profileType: type, profileState, expirationDate, profileContent } = profile.attributes;
    if (type !== profileType || profileState !== 'ACTIVE' ||
        !validAfterNow(expirationDate, now)) continue;
    const certificates = await all(request, `/v1/profiles/${profile.id}/certificates?limit=200`);
    if (certificates.some(({ id }) => id === certificate.id)) {
      const complete = profileContent ? profile : (await request('GET', `/v1/profiles/${profile.id}`)).data;
      if (complete.attributes.profileContent) return complete;
    }
  }
  return undefined;
}

export async function prepareSigning(request, { bundleId, publicKey, createCsr, now = Date.now() }) {
  const filter = new URLSearchParams({ 'filter[identifier]': bundleId, limit: '200' });
  const bundles = await all(request, `/v1/bundleIds?${filter}`);
  const bundle = bundles.find(({ attributes }) => attributes.identifier === bundleId);
  if (!bundle) throw new Error(`Apple Developer has no registered iOS Bundle ID ${bundleId}.`);

  async function findCertificate() {
    const certificates = await all(request, '/v1/certificates?filter%5BcertificateType%5D=DISTRIBUTION&limit=200');
    const complete = [];
    for (const certificate of certificates) {
      const { certificateType: type, expirationDate, certificateContent } = certificate.attributes;
      if (type !== certificateType || !validAfterNow(expirationDate, now)) continue;
      complete.push(certificateContent ? certificate : (await request('GET', `/v1/certificates/${certificate.id}`)).data);
    }
    return matchingCertificate(complete, publicKey, now);
  }

  let certificate = await findCertificate();
  const reusedCertificate = Boolean(certificate);
  if (!certificate) {
    try {
      const result = await request('POST', '/v1/certificates', {
        type: 'certificates',
        attributes: { certificateType, csrContent: createCsr() },
      });
      certificate = matchingCertificate([result.data], publicKey, now);
    } catch (error) {
      // A concurrent workflow may have issued the certificate while this one was waiting.
      certificate = await findCertificate();
      if (!certificate) throw error;
    }
    if (!certificate) throw new Error('Apple returned a distribution certificate for a different key.');
  }

  let profile = await findProfile(request, bundle, certificate, now);
  const reusedProfile = Boolean(profile);
  if (!profile) {
    const prefix = bundleId.replace(/[^A-Za-z0-9-]/g, '-').slice(0, 50);
    const name = `CI App Store ${prefix} ${randomBytes(5).toString('hex')}`;
    try {
      const result = await request('POST', '/v1/profiles', {
        type: 'profiles',
        attributes: { name, profileType },
        relationships: {
          bundleId: { data: { type: 'bundleIds', id: bundle.id } },
          certificates: { data: [{ type: 'certificates', id: certificate.id }] },
        },
      });
      profile = result.data;
    } catch (error) {
      profile = await findProfile(request, bundle, certificate, now);
      if (!profile) throw error;
    }
  }

  if (!profile.attributes.profileContent) throw new Error('Apple returned an empty App Store profile.');
  return { certificate, profile, reusedCertificate, reusedProfile };
}

async function main() {
  const [directory] = process.argv.slice(2);
  const {
    APPLE_BUNDLE_ID: bundleId,
    APPLE_TEAM_API_KEY_ID: keyId,
    APPLE_TEAM_API_ISSUER_ID: issuerId,
    APPLE_TEAM_API_PRIVATE_KEY: apiKey,
    APPLE_DISTRIBUTION_PRIVATE_KEY: distributionKey,
  } = process.env;
  if (!directory || !bundleId || !keyId || !issuerId || !apiKey || !distributionKey) {
    throw new Error('Provide the Bundle ID, the App Store Connect team key and issuer, and the shared distribution private key.');
  }

  const pem = (value) => `${value.replace(/\\n/g, '\n').trim()}\n`;
  const keyPath = `${directory}/distribution.key`;
  const inputKey = createPrivateKey(pem(distributionKey));
  if (inputKey.asymmetricKeyType !== 'rsa' || inputKey.asymmetricKeyDetails.modulusLength < 2048) {
    throw new Error('The shared distribution key must be RSA with at least 2048 bits.');
  }
  writeFileSync(keyPath, pem(distributionKey), { mode: 0o600 });
  const request = appleClient({ keyId, issuerId, privateKey: pem(apiKey) });
  const { certificate, profile, reusedCertificate, reusedProfile } = await prepareSigning(request, {
    bundleId,
    publicKey: createPublicKey(inputKey).export({ type: 'spki', format: 'der' }),
    createCsr: () => execFileSync('openssl', [
      'req', '-new', '-sha256', '-key', keyPath, '-subj', '/CN=CI Apple Distribution',
    ], { encoding: 'utf8' }),
  });
  writeFileSync(`${directory}/distribution.cer`, Buffer.from(certificate.attributes.certificateContent, 'base64'), { mode: 0o600 });
  writeFileSync(`${directory}/app-store.mobileprovision`, Buffer.from(profile.attributes.profileContent, 'base64'), { mode: 0o600 });
  console.log(`Apple distribution certificate ${reusedCertificate ? 'reused' : 'provisioned'}.`);
  console.log(`App Store profile for ${bundleId} ${reusedProfile ? 'reused' : 'provisioned'}.`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  await main().catch((error) => {
    console.error(error.message);
    process.exitCode = 1;
  });
}
