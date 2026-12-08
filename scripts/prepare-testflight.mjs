import { createClient } from './sync-app-store-metadata.mjs';

const appId = '6842956132';
const bundleId = 'com.a7345678.blockbattle';
const groupName = '冰格内测';
const keyId = process.env.APP_STORE_CONNECT_KEY_ID;
const key = process.env.APP_STORE_CONNECT_PRIVATE_KEY?.replace(/\\n/g, '\n');
if (!keyId || !key) throw new Error('App Store Connect API credentials are missing.');
const request = createClient(keyId, key);

const app = await request('GET', `/v1/apps/${appId}`);
if (app.attributes.bundleId !== bundleId) throw new Error('Unexpected TestFlight app.');
const buildQuery = new URLSearchParams({ 'filter[app]': appId, sort: '-uploadedDate', limit: '10' });
const [builds, groups] = await Promise.all([
  request('GET', `/v1/builds?${buildQuery}`),
  request('GET', `/v1/apps/${appId}/betaGroups?limit=200`),
]);
const recentBuilds = builds.map(({ attributes: { version, processingState } }) => ({ version, processingState }));
console.log('Latest App Store Connect builds:', JSON.stringify(recentBuilds));
const existing = groups.find(({ attributes }) => attributes.name === groupName);
if (existing && !existing.attributes.isInternalGroup) throw new Error('An external group already uses the selected name.');
const group = existing ?? await request('POST', '/v1/betaGroups', {
  type: 'betaGroups',
  attributes: { name: groupName, isInternalGroup: true, hasAccessToAllBuilds: false },
  relationships: { app: { data: { type: 'apps', id: appId } } },
});
if (!group.attributes.isInternalGroup || group.attributes.name !== groupName) {
  throw new Error('Apple did not confirm the internal TestFlight group.');
}
console.log(`Verified internal TestFlight group: ${group.attributes.name} (${group.id})`);
