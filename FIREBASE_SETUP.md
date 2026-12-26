# Firebase setup

The project is `akalt-27d06`. The app needs the steps below before it works
against the live project.

## 1. Deploy the rules and indexes

```bash
firebase deploy --only firestore,storage
```

Do this together with releasing the app. The rules match this version's data
layout, so older builds can't post, comment or follow once they are live.

## 2. Turn on sign-in methods

In the console, under **Authentication > Sign-in method**, enable
**Email/Password** and **Google**.

Google sign-in on Android also needs your key's SHA-1 and SHA-256. Get them
with `cd android && ./gradlew signingReport`, add them under **Project
settings > Your apps**, and download the new `google-services.json` into
`android/app/`.

## 3. Make yourself an admin

Sign up in the app. In the console, open **Firestore > users > (your user id)**
and add a boolean field `isAdmin` set to `true`. **Settings > Moderation** then
appears in the app. Admins can only be added this way.

## 4. Deploy the functions

```bash
npm --prefix functions install
firebase deploy --only functions
```

Functions need the Blaze (pay as you go) plan. Without them the app works, but
there are no push notifications, and deleting a post or account leaves some
files and comments behind.

## 5. Sign the Android release

Create a keystore, then `android/key.properties`. Git ignores both.

```properties
storeFile=akalt-release.jks
storePassword=...
keyAlias=akalt
keyPassword=...
```

`storeFile` is relative to the `android` folder. Then run
`flutter build appbundle`.

## Data from the first version

- Restaurants created before this version have no approval, so they are hidden
  until an admin approves them. The sample ones (`r1`, `r2`, `r3`) should be
  deleted.
- Old profiles hold an email and push token that other users could read. Each
  account is cleaned up the next time its owner logs in. To clear them all at
  once, delete the `email` and `fcmToken` fields in the console.
