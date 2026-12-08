import { createPrivateKey, sign } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const api = 'https://api.appstoreconnect.apple.com';
const metadata = JSON.parse(
  readFileSync(new URL('../docs/app-store-metadata.json', import.meta.url), 'utf8'),
);

function encode(value) {
  return Buffer.from(JSON.stringify(value)).toString('base64url');
}

export function createClient(keyId, privateKey, send = fetch, issuer) {
  const key = createPrivateKey(privateKey);
  const now = Math.floor(Date.now() / 1000);
  const header = encode({ alg: 'ES256', kid: keyId, typ: 'JWT' });
  const claims = encode({ ...(issuer ? { iss: issuer } : { sub: 'user' }), iat: now, exp: now + 300, aud: 'appstoreconnect-v1' });
  const unsignedToken = `${header}.${claims}`;
  const signature = sign('sha256', Buffer.from(unsignedToken), {
    key,
    dsaEncoding: 'ieee-p1363',
  }).toString('base64url');

  return async (method, path, data, { optional = false } = {}) => {
    const response = await send(`${api}${path}`, {
      method,
      redirect: 'error',
      headers: {
        Authorization: `Bearer ${unsignedToken}.${signature}`,
        'Content-Type': 'application/json',
      },
      body: data === undefined ? undefined : JSON.stringify({ data }),
      signal: AbortSignal.timeout(20_000),
    });
    if (response.status === 404 && optional) return null;
    const body = await response.json();
    if (!response.ok) {
      const apiErrors = body.errors ?? [];
      const errors = apiErrors.map(({ code, title, source }) => (
        `${code} ${source?.pointer ?? ''}: ${title}`
      ));
      throw Object.assign(
        new Error(`${method} ${path} returned ${response.status}. ${errors.join(', ')}`),
        { apiErrors },
      );
    }
    return body.data;
  };
}

function exactlyOne(records, label) {
  if (records.length !== 1) {
    throw new Error(`Expected one ${label}. Apple returned ${records.length}.`);
  }
  return records[0];
}

async function saveFields(request, type, current, attributes, relationships, locale) {
  let saved = current;
  if (current) {
    const changed = Object.fromEntries(
      Object.entries(attributes).filter(([field, value]) => current.attributes[field] !== value),
    );
    if (Object.keys(changed).length > 0) {
      const { id } = current;
      saved = await request('PATCH', `/v1/${type}/${id}`, { id, type, attributes: changed });
    }
  } else {
    if (locale) attributes = { ...attributes, locale };
    saved = await request('POST', `/v1/${type}`, { type, attributes, relationships });
  }

  const unmatched = Object.keys(attributes).filter((field) => saved.attributes[field] !== attributes[field]);
  if (unmatched.length > 0) {
    throw new Error(`Apple did not confirm ${type} fields ${unmatched.join(', ')}.`);
  }
  console.log(`Verified ${type} in App Store Connect.`);
}

export async function syncMetadata(request, { publishPrivacyUrl = true } = {}) {
  const { bundleId, platform, version, locale, alternateLocalizedName, appInfo, storeVersion, review } = metadata;
  const appFilters = new URLSearchParams({ 'filter[bundleId]': bundleId });
  const apps = await request('GET', `/v1/apps?${appFilters}`);
  const matchingApps = apps.filter(({ attributes }) => attributes.bundleId === bundleId);
  if (matchingApps.length === 0) {
    const nameFilters = new URLSearchParams({ 'filter[name]': appInfo.name });
    const namedApps = await request('GET', `/v1/apps?${nameFilters}`);
    console.log(`App record with matching name found: ${namedApps.some(({ attributes }) => attributes.name === appInfo.name)}`);
  }
  const app = exactlyOne(matchingApps, `app with Bundle ID ${bundleId}`);

  const initialVersions = [version, version.replace(/\.0$/, '')];
  const versionFilters = new URLSearchParams({
    'filter[platform]': platform,
    'filter[versionString]': initialVersions.join(','),
  });
  const versions = await request('GET', `/v1/apps/${app.id}/appStoreVersions?${versionFilters}`);
  const versionDraft = exactlyOne(versions.filter(({ attributes }) => (
    attributes.platform === platform &&
    initialVersions.includes(attributes.versionString) &&
    (attributes.appVersionState ?? attributes.appStoreState) === 'PREPARE_FOR_SUBMISSION'
  )), `editable iOS ${version} draft`);

  const appInfos = await request('GET', `/v1/apps/${app.id}/appInfos`);
  const infoDraft = exactlyOne(appInfos.filter(({ attributes }) => (
    (attributes.state ?? attributes.appStoreState) === 'PREPARE_FOR_SUBMISSION'
  )), 'editable App Information draft');

  const [infoLocales, reviewDetail] = await Promise.all([
    request('GET', `/v1/appInfos/${infoDraft.id}/appInfoLocalizations?limit=200`),
    request('GET', `/v1/appStoreVersions/${versionDraft.id}/appStoreReviewDetail`, undefined, { optional: true }),
  ]);

  const currentInfo = infoLocales.find(({ attributes }) => attributes.locale === locale);
  const primaryInfo = infoLocales.find(({ attributes }) => attributes.locale === app.attributes.primaryLocale);
  const registeredName = currentInfo?.attributes.name ?? primaryInfo?.attributes.name ?? app.attributes.name;
  const localizedInfo = { ...appInfo, name: registeredName ?? appInfo.name };
  if (!publishPrivacyUrl) delete localizedInfo.privacyPolicyUrl;
  const infoRelationship = {
    appInfo: { data: { type: 'appInfos', id: infoDraft.id } },
  };
  const versionRelationship = {
    appStoreVersion: { data: { type: 'appStoreVersions', id: versionDraft.id } },
  };
  try {
    await saveFields(request, 'appInfoLocalizations', currentInfo, localizedInfo, infoRelationship, locale);
  } catch (error) {
    const duplicateName = error.apiErrors?.some(({ code, source }) => (
      code === 'ENTITY_ERROR.ATTRIBUTE.INVALID.DUPLICATE.DIFFERENT_ACCOUNT' &&
      source?.pointer === '/data/attributes/name'
    ));
    if (currentInfo || !duplicateName || localizedInfo.name === alternateLocalizedName) throw error;

    const alternateInfo = { ...localizedInfo, name: alternateLocalizedName };
    await saveFields(request, 'appInfoLocalizations', null, alternateInfo, infoRelationship, locale);
    console.log(`Apple verified the alternate localized name ${alternateLocalizedName}.`);
  }

  // Adding an App Information language can also create its version localization.
  const versionLocales = await request('GET', `/v1/appStoreVersions/${versionDraft.id}/appStoreVersionLocalizations?limit=200`);
  const currentVersion = versionLocales.find(({ attributes }) => attributes.locale === locale);
  await saveFields(request, 'appStoreVersionLocalizations', currentVersion, storeVersion, versionRelationship, locale);
  try {
    await saveFields(request, 'appStoreReviewDetails', reviewDetail, review, versionRelationship);
  } catch (error) {
    const needsContact = error.apiErrors?.length && error.apiErrors.every(({ source }) =>
      source?.pointer?.startsWith('/data/attributes/contact'));
    if (!needsContact) throw error;
    console.log('Apple requires the App Review contact before saving the updated review notes.');
  }
  console.log(`Saved and verified draft ${versionDraft.attributes.versionString} for Apple app ${app.id}.`);
  return versionDraft.id;
}

async function hasPublishedPrivacyPolicy() {
  try {
    const response = await fetch(metadata.appInfo.privacyPolicyUrl, {
      signal: AbortSignal.timeout(8_000),
    });
    return response.ok && (await response.text()).includes(metadata.bundleId);
  } catch {
    return false;
  }
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  try {
    const secretNames = ['APP_STORE_CONNECT_KEY_ID', 'APP_STORE_CONNECT_PRIVATE_KEY'];
    const missingSecrets = secretNames.filter((name) => !process.env[name]);
    if (missingSecrets.length > 0) {
      throw new Error(`Missing GitHub Actions secrets ${missingSecrets.join(', ')}.`);
    }
    const [keyId, privateKey] = secretNames.map((name) => process.env[name]);
    const request = createClient(keyId, privateKey);
    const publishPrivacyUrl = await hasPublishedPrivacyPolicy();
    if (!publishPrivacyUrl) console.log('Kept the privacy URL because the expected page was unavailable.');
    const versionId = await syncMetadata(request, { publishPrivacyUrl });
    try {
      const build = await request('GET', `/v1/appStoreVersions/${versionId}/build`, undefined, { optional: true });
      console.log(build ? 'The version has an attached build.' : 'The version has no attached build.');
    } catch (error) {
      console.log(`Could not verify the attached build. ${error.message}`);
    }
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
