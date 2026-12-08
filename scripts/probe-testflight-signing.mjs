import { createClient } from './sync-app-store-metadata.mjs';

const keyId = process.env.APP_STORE_CONNECT_KEY_ID;
const key = process.env.APP_STORE_CONNECT_PRIVATE_KEY?.replace(/\\n/g, '\n');
if (!keyId || !key) throw new Error('App Store Connect key is missing.');
console.log(`Team issuer configured: ${Boolean(process.env.APP_STORE_CONNECT_ISSUER_ID)}`);
const appId = '6842956132';
const bundle = 'com.a7345678.blockbattle';

async function report(label, path, issuer) {
  const request = createClient(keyId, key, fetch, issuer);
  try {
    await request('GET', path);
    console.log(`${label}: HTTP 200`);
  } catch (error) {
    const status = error.message.match(/returned (\d{3})/)?.[1];
    if (!status) throw error;
    console.log(`${label}: HTTP ${status}`);
  }
}

const checks = [
  ['App Store Connect app', `/v1/apps/${appId}`],
  ['Distribution certificates', '/v1/certificates?limit=1'],
  ['Bundle ID provisioning', `/v1/bundleIds?filter%5Bidentifier%5D=${bundle}&limit=1`],
  ['Distribution profiles', '/v1/profiles?limit=1'],
];
for (const [label, path] of checks) await report(label, path);
if (process.env.APP_STORE_CONNECT_ISSUER_ID) {
  for (const [label, path] of checks) {
    await report(`${label} with team authentication`, path, process.env.APP_STORE_CONNECT_ISSUER_ID);
  }
}
