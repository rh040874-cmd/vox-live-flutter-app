#!/usr/bin/env node
'use strict';

const fs = require('node:fs');
const path = require('node:path');

function fail(message) {
  console.error('[Firebase Android config] ERROR: ' + message);
  process.exit(1);
}

function read(relativePath) {
  const filePath = path.resolve(process.cwd(), relativePath);
  if (!fs.existsSync(filePath)) fail('Required file is missing: ' + relativePath);
  return fs.readFileSync(filePath, 'utf8');
}

const expectedProjectId = 'vox-live-48978';
const expectedStorageBucket = 'vox-live-48978.firebasestorage.app';

const gradle = read('android/app/build.gradle');
const gradleMatch = gradle.match(/\bapplicationId\s+["']([^"']+)["']/);
if (!gradleMatch) fail('Could not determine Android applicationId from android/app/build.gradle.');
const applicationId = gradleMatch[1];

const jsonText = read('android/app/google-services.json');
let googleServices;
try {
  googleServices = JSON.parse(jsonText);
} catch (error) {
  fail('android/app/google-services.json is invalid JSON: ' + error.message);
}

const projectInfo = googleServices.project_info || {};
if (projectInfo.project_id !== expectedProjectId) {
  fail('Google Services project_id must be ' + expectedProjectId + ', found ' + String(projectInfo.project_id));
}
if (projectInfo.storage_bucket !== expectedStorageBucket) {
  fail('Google Services storage_bucket does not match the VOX LIVE Firebase project.');
}

const clients = Array.isArray(googleServices.client) ? googleServices.client : [];
const matches = clients.filter((client) =>
  client?.client_info?.android_client_info?.package_name === applicationId
);
if (matches.length !== 1) {
  const packages = clients
    .map((client) => client?.client_info?.android_client_info?.package_name || '(missing package)')
    .join(', ');
  fail('Expected exactly one Firebase Android client for ' + applicationId +
    ', found ' + matches.length + '. Configured packages: ' + packages);
}

const googleServicesAppId = matches[0]?.client_info?.mobilesdk_app_id;
const firebaseOptions = read('lib/firebase_options.dart');
const androidOptionsMatch = firebaseOptions.match(
  /static const FirebaseOptions android\s*=\s*FirebaseOptions\(([\s\S]*?)\);/
);
if (!androidOptionsMatch) {
  fail('Could not locate the Android FirebaseOptions block in lib/firebase_options.dart.');
}
const optionsAppIdMatch = androidOptionsMatch[1].match(/appId:\s*['"]([^'"]+)['"]/);
const optionsProjectMatch = androidOptionsMatch[1].match(/projectId:\s*['"]([^'"]+)['"]/);
const optionsBucketMatch = androidOptionsMatch[1].match(/storageBucket:\s*['"]([^'"]+)['"]/);

if (!googleServicesAppId || !optionsAppIdMatch || googleServicesAppId !== optionsAppIdMatch[1]) {
  fail('google-services.json mobilesdk_app_id does not match lib/firebase_options.dart Android appId.');
}
if (!optionsProjectMatch || optionsProjectMatch[1] !== expectedProjectId) {
  fail('lib/firebase_options.dart Android projectId does not match ' + expectedProjectId + '.');
}
if (!optionsBucketMatch || optionsBucketMatch[1] !== expectedStorageBucket) {
  fail('lib/firebase_options.dart Android storageBucket does not match the VOX LIVE project.');
}

console.log('[Firebase Android config] PASS');
console.log('  Project: ' + expectedProjectId);
console.log('  Package: ' + applicationId);
console.log('  Android Firebase App ID: ' + googleServicesAppId);
console.log('  Matching google-services.json client count: 1');
