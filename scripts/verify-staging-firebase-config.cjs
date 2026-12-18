const fs = require('node:fs');

function read(path) {
  return fs.readFileSync(path, 'utf8');
}

const firebase = JSON.parse(read('android/app/google-services.json'));
const appConfig = read('lib/config/app_config.dart');
const firebaseOptions = read('lib/firebase_options.dart');
const gradle = read('android/app/build.gradle');
const firebaserc = JSON.parse(read('.firebaserc'));

const failures = [];
if (firebase.project_info?.project_id !== 'vox-live-staging') {
  failures.push('google-services.json project_id must be vox-live-staging');
}
const androidClient = firebase.client?.find(
  (client) => client.client_info?.android_client_info?.package_name === 'com.voxlive.app.staging',
);
if (!androidClient) failures.push('Staging Android package is missing from google-services.json');
if (firebase.client?.length !== 1) failures.push('Expected exactly one staging Android client');
if (!appConfig.includes("firebaseProjectId = 'vox-live-staging'")) failures.push('AppConfig must target staging');
if (!appConfig.includes("androidApplicationId = 'com.voxlive.app.staging'")) failures.push('AppConfig package ID mismatch');
if (!appConfig.includes('https://613c2993-vox-live-room-api.husnain-ifra.workers.dev')) failures.push('Staging Worker Preview URL mismatch');
if (!firebaseOptions.includes("projectId: 'vox-live-staging'")) failures.push('Dart FirebaseOptions project ID mismatch');
if (!firebaseOptions.includes("appId: '1:64320567526:android:4227e5b0c3ce3fe3e2a327'")) failures.push('Dart FirebaseOptions app ID mismatch');
if (!gradle.includes('applicationId "com.voxlive.app.staging"')) failures.push('Gradle applicationId mismatch');
if (firebaserc.projects?.default !== 'vox-live-staging') failures.push('.firebaserc default must target staging');
if (appConfig.includes('vox-live-48978') || firebaseOptions.includes('vox-live-48978')) {
  failures.push('Production Firebase project ID found in staging app configuration');
}
if (failures.length) {
  console.error('Staging Firebase configuration verification failed:');
  for (const failure of failures) console.error(' - ' + failure);
  process.exit(1);
}
console.log('Staging Firebase isolation checks passed.');
console.log('Note: Google Sign-In still requires an Android OAuth client in google-services.json.');
