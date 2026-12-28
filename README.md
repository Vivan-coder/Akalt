# Akalt

Food discovery for Bahrain. Restaurants post short videos and photos of their
dishes, people scroll a full-screen feed, and one tap takes them to WhatsApp,
Talabat or the restaurant's own ordering page.

Built with Flutter, Riverpod and Firebase.

## What it does

**For people**

- For You feed ranked on the device by engagement, taste, distance and
  freshness, plus a Following feed
- Like, save, comment, share, follow, and post videos or up to five photos,
  including about places that aren't on Akalt yet
- Explore by area, cuisine or distance, on a list or a map
- Search dishes, restaurants, areas and tags
- Restaurant pages with posts, menu, reviews and directions
- Browse without an account

**For restaurants**

- A page that goes live once an admin verifies it
- Posts with optional offers that expire by themselves
- Menu manager
- Dashboard with views, page visits, order clicks, saves, busiest hours and
  best posts

**For admins**

- Approve restaurants or send them back with a note
- Review reported posts

Akalt sends people to order elsewhere. It does not take orders or payments.

## Run it locally

You need Flutter 3.35 or newer, Node 22 and Java 21. The local emulators keep
you away from the live Firebase project.

```bash
flutter pub get
npm --prefix functions install

# Once: download the demo food videos (needs ffmpeg, takes several minutes)
npm --prefix functions run demo:clips

# Terminal 1
firebase emulators:start --only auth,firestore,storage

# Terminal 2: demo restaurants, videos and statistics
npm --prefix functions run seed
flutter run --dart-define=EMULATOR_HOST=10.0.2.2
```

`10.0.2.2` is how the Android emulator reaches your computer. The seed script
prints the demo logins. Emulator data is lost when you stop the emulators, so
run the seed again after a restart. Leave out `--dart-define` to use the live
project.

The demo restaurants are made up. Their videos come from Wikimedia Commons,
cut to short portrait clips. Authors and licences are listed in
[demo-clips.json](functions/scripts/demo-clips.json); credit them if you show
the clips publicly.

Only Android is registered in Firebase so far. For iOS or web, run
`flutterfire configure` first.

## Test it

```bash
flutter analyze
flutter test
npm --prefix functions run test:rules       # security rules
npm --prefix functions run test:functions   # clean-up after deletions
```

## Put it live

See [FIREBASE_SETUP.md](FIREBASE_SETUP.md).

## Where things are

```text
lib/
├── models/      Data read from and written to Firestore
├── services/    Firebase calls, feed ranking and search
├── providers/   Riverpod state built on the services
├── screens/     One folder per area of the app
├── widgets/     Shared UI, including the feed player
└── utils/       Formatting, order links and login helpers
functions/       Push notifications and clean-up after deletions
firestore.rules  Who can read and write what
```

| Collection | Contents |
|---|---|
| `users/{uid}` | Public profile. Email and push tokens are in `private/account` |
| `videos/{id}` | Posts, both videos and photos, with `likes` and `comments` below |
| `restaurants/{ownerUid}` | Restaurant page, with `menu`, `reviews` and daily `stats` below |
| `reports/{id}` | Reported posts, visible to admins |

## License

MIT
