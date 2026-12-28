/**
 * Fills the local emulators with demo data. All names are made up.
 * Run `npm run demo:clips` once for the food videos, then `npm run seed` while
 * `firebase emulators:start` is running. It refuses to touch the live project.
 *
 * Media links use 10.0.2.2, which is this computer as seen from the Android
 * emulator. Set MEDIA_HOST to use another device.
 */
const fs = require("node:fs");
const path = require("node:path");

process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= "127.0.0.1:9199";
for (const name of [
  "FIRESTORE_EMULATOR_HOST", "FIREBASE_AUTH_EMULATOR_HOST", "FIREBASE_STORAGE_EMULATOR_HOST",
]) {
  if (!/^(127\.0\.0\.1|localhost):\d+$/.test(process.env[name])) {
    throw new Error(`${name} must point at a local emulator`);
  }
}

const admin = require("firebase-admin");
const BUCKET = "akalt-27d06.firebasestorage.app";
admin.initializeApp({ projectId: "akalt-27d06", storageBucket: BUCKET });
const db = admin.firestore();

const PASSWORD = "password";
const HOUR = 60 * 60 * 1000;
const MEDIA_HOST = process.env.MEDIA_HOST ?? "10.0.2.2";
const MEDIA_DIR = path.join(__dirname, "..", "demo-media");

// `clip` is a video from demo-clips.json; `photos` are the covers of clips.
const restaurants = [
  {
    id: "demo-karak", name: "Karak Corner", cuisine: "Cafe", address: "Block 338, Adliya",
    latitude: 26.2154, longitude: 50.5936, priceRange: "$", tags: ["karak", "coffee", "breakfast"],
    bio: "Karak, chapati and long nights.", cover: "latte", followersCount: 842,
    referralLinks: { whatsapp: "3300 0001", instagram: "@karakcorner.demo" },
    menu: [["Arabic coffee", 0.6, "Drinks", "arabic-coffee"], ["Flat white", 1.4, "Drinks", "latte"],
      ["Cappuccino", 1.3, "Drinks", "cappuccino"]],
  },
  {
    id: "demo-grill", name: "Pearl Diver Grill", cuisine: "Bahraini", address: "Corniche, Muharraq",
    latitude: 26.2540, longitude: 50.6190, priceRange: "$$", tags: ["grill", "tikka"],
    bio: "Charcoal, bread and family recipes since 1987.", cover: "skewers", followersCount: 2310,
    referralLinks: { whatsapp: "3300 0002", talabat: "talabat.com/bahrain" },
    menu: [["Charcoal skewers", 2.2, "Grill", "skewers"], ["Fresh tandoor bread", 0.3, "Bread", "lavash"]],
  },
  {
    id: "demo-smash", name: "Seef Smash", cuisine: "Burgers", address: "Seef District",
    latitude: 26.2385, longitude: 50.5410, priceRange: "$$", tags: ["burger", "latenight"],
    bio: "Hot plates. Crispy edges.", cover: "egg-burger", followersCount: 1675,
    referralLinks: { whatsapp: "3300 0003" }, orderLink: "https://example.com/order",
    menu: [["Egg burger", 1.6, "Burgers", "egg-burger"]],
  },
  {
    id: "demo-wok", name: "Juffair Wok House", cuisine: "Asian", address: "Juffair",
    latitude: 26.2170, longitude: 50.6040, priceRange: "$$", tags: ["friedrice", "wok"],
    bio: "High heat, short menu.", cover: "wok", followersCount: 968,
    referralLinks: { whatsapp: "3300 0005", talabat: "talabat.com/bahrain" },
    menu: [["Wok of the day", 2.6, "Mains", "wok"], ["Thai omelette", 1.5, "Mains", "omelette"], ["Eel fried rice", 3.4, "Mains", "eel-rice"]],
  },
  {
    id: "demo-forno", name: "Forno Nakhla", cuisine: "Italian", address: "Saar",
    latitude: 26.1960, longitude: 50.4830, priceRange: "$$", tags: ["pizza", "cheese"],
    bio: "Slow dough, very hot oven.", cover: "pizza-bubbling", followersCount: 1204,
    referralLinks: { whatsapp: "3300 0006", instagram: "@fornonakhla.demo" },
    menu: [["House pizza", 2.9, "Pizza", "pizza-bubbling"], ["Pizza by the slice", 0.9, "Pizza", "pizza-cut"]],
  },
  {
    id: "demo-sweets", name: "Sitra Sugar Lab", cuisine: "Dessert", address: "Sitra",
    latitude: 26.1550, longitude: 50.6200, priceRange: "$", tags: ["dessert", "sweet"],
    bio: "Save room.", cover: "creme-brulee", followersCount: 3120,
    referralLinks: { whatsapp: "3300 0007" }, orderLink: "https://example.com/sweets",
    menu: [["Crème brûlée", 1.7, "Dessert", "creme-brulee"], ["Churros", 1.2, "Dessert", "churros"]],
  },
  {
    id: "demo-falafel", name: "Falafel Fanoos", cuisine: "Arabic", address: "Bab Al Bahrain, Manama",
    latitude: 26.2330, longitude: 50.5740, priceRange: "$", tags: ["falafel", "streetfood"],
    bio: "Green inside, loud outside.", cover: "falafel", followersCount: 455,
    referralLinks: { whatsapp: "3300 0008" },
    menu: [["Falafel sandwich", 0.5, "Sandwiches", "falafel"]],
  },
  {
    id: "demo-juice", name: "Budaiya Press", cuisine: "Healthy", address: "Budaiya Road",
    latitude: 26.2150, longitude: 50.4560, priceRange: "$", tags: ["juice", "fresh"],
    bio: "Squeezed when you order.", cover: "orange-juice", followersCount: 610,
    referralLinks: { whatsapp: "3300 0009" },
    menu: [["Orange juice", 0.9, "Juice", "orange-juice"], ["Sugarcane juice", 0.8, "Juice", "sugarcane"]],
  },
  {
    id: "demo-pending", name: "Riffa Rolls", cuisine: "Shawarma", address: "Riffa",
    latitude: 26.1300, longitude: 50.5550, priceRange: "$", tags: ["shawarma"],
    bio: "Waiting for approval.", cover: "skewers", followersCount: 0, menu: [],
    referralLinks: { whatsapp: "3300 0004" }, isVerified: false,
  },
];

const people = [
  { id: "demo-user", username: "noor.eats", role: "user", bio: "Always hungry in Manama.",
    following: ["demo-grill", "demo-sweets", "demo-foodie"] },
  { id: "demo-foodie", username: "bahrain.bites", role: "user", bio: "One plate a day.",
    followers: ["demo-user"] },
  { id: "demo-admin", username: "akalt.team", role: "user", isAdmin: true },
];

const posts = [
  { by: "demo-grill", clip: "skewers", dish: "Skewers off the charcoal, every ten minutes", price: 2.2, tags: ["grill", "tikka"], age: 2, likes: 1214, orders: 134, offer: "Buy 5 skewers, get 2 free",
    comments: [["demo-user", "The smoky ones at the back are the best"], ["demo-foodie", "Going tonight"]] },
  { by: "demo-sweets", clip: "creme-brulee", dish: "That crack. Crème brûlée torched to order", price: 1.7, tags: ["dessert", "sweet"], age: 4, likes: 2480, orders: 177,
    comments: [["demo-foodie", "I could watch this all day"]] },
  { by: "demo-karak", clip: "arabic-coffee", dish: "Arabic coffee, poured the proper way", price: 0.6, tags: ["coffee", "traditional"], age: 5, likes: 696, orders: 42,
    comments: [["demo-user", "With dates please"]] },
  { by: "demo-wok", clip: "wok", dish: "Vegetables, big flame, ninety seconds", price: 2.6, tags: ["wok", "healthy"], age: 7, likes: 917, orders: 88, offer: "Free drink with any main" },
  { by: "demo-forno", clip: "pizza-bubbling", dish: "Watch the cheese", price: 2.9, tags: ["pizza", "cheese"], age: 9, likes: 1822, orders: 121,
    comments: [["demo-user", "Turn the sound on"]] },
  { by: "demo-foodie", at: "demo-smash", clip: "egg-burger", dish: "Found the egg burger everyone talks about", price: 1.6, tags: ["burger", "breakfast"], age: 11, likes: 740, orders: 51 },
  { by: "demo-juice", clip: "orange-juice", dish: "Oranges in, juice out", price: 0.9, tags: ["juice", "fresh"], age: 13, likes: 388, orders: 25 },
  { by: "demo-sweets", clip: "churros", dish: "Churros going into the oil right now", price: 1.2, tags: ["churros", "dessert"], age: 16, likes: 1560, orders: 96, offer: "Second box half price" },
  { by: "demo-user", place: "A tiny samboosa stall in Isa Town", clip: "samboosa", dish: "Samboosa straight from the oil", price: 0.3, tags: ["samboosa", "snack"], age: 19, likes: 473, orders: 0,
    comments: [["demo-foodie", "Send the location!"]] },
  { by: "demo-karak", clip: "cappuccino", dish: "Cappuccino, one steady pour", price: 1.3, tags: ["coffee", "latteart"], age: 22, likes: 812, orders: 39 },
  { by: "demo-falafel", clip: "falafel", dish: "Falafel rush hour in Manama", price: 0.5, tags: ["falafel", "streetfood"], age: 25, likes: 655, orders: 73 },
  { by: "demo-grill", clip: "lavash", dish: "Bread from the tandoor, baked by hand", price: 0.3, tags: ["bread", "tandoor"], age: 33, likes: 1098, orders: 62 },
  { by: "demo-forno", clip: "pizza-cut", dish: "We cut it with scissors. Try it", price: 0.9, tags: ["pizza", "slice"], age: 38, likes: 429, orders: 31 },
  { by: "demo-juice", clip: "sugarcane", dish: "Sugarcane, pressed while you wait", price: 0.8, tags: ["juice", "streetfood"], age: 50, likes: 284, orders: 18 },
  { by: "demo-wok", clip: "omelette", dish: "Thai omelette with spring onion", price: 1.5, tags: ["egg", "thai"], age: 57, likes: 331, orders: 23 },
  { by: "demo-foodie", place: "Home kitchen", clip: "rice-stew", dish: "Rice, stew and fried plantain", price: 0, tags: ["homemade", "rice"], age: 63, likes: 598, orders: 0 },
  { by: "demo-karak", clip: "latte", dish: "Table by the plants is free", price: 1.4, tags: ["coffee", "adliya"], age: 71, likes: 247, orders: 12 },
  { by: "demo-wok", clip: "eel-rice", dish: "Eel fried rice, glazed and smoky", price: 3.4, tags: ["friedrice", "japanese"], age: 80, likes: 402, orders: 29 },
  { by: "demo-sweets", photos: ["creme-brulee", "churros"], dish: "This week's dessert table", price: 0, tags: ["dessert", "menu"], age: 90, likes: 508, orders: 33 },
];

/** Uploads a clip and its cover once per owner and returns their links. */
async function uploadClip(ownerId, name) {
  const upload = async (folder, extension, contentType) => {
    const file = `${folder}/${ownerId}/demo-${name}.${extension}`;
    await admin.storage().bucket().upload(path.join(MEDIA_DIR, `${name}.${extension}`), {
      destination: file, resumable: false, metadata: { contentType },
    });
    return `http://${MEDIA_HOST}:9199/v0/b/${BUCKET}/o/${encodeURIComponent(file)}?alt=media`;
  };
  return {
    video: await upload("videos", "mp4", "video/mp4"),
    cover: await upload("thumbnails", "jpg", "image/jpeg"),
  };
}

const dayId = (date) => date.toISOString().slice(0, 10);

async function createAccount(id, username) {
  await admin.auth().deleteUser(id).catch(() => {});
  await admin.auth().createUser({
    uid: id, email: `${id}@example.com`, password: PASSWORD, displayName: username,
  });
}

async function main() {
  if (!fs.existsSync(path.join(MEDIA_DIR, "skewers.mp4"))) {
    throw new Error("Run `npm run demo:clips` first to download the food videos.");
  }
  const now = Date.now();

  for (const person of people) {
    const { id, ...profile } = person;
    await createAccount(id, profile.username);
    await db.doc(`users/${id}`).set({
      uid: id, photoUrl: null, bio: "", followers: [], favoriteTags: [], savedVideos: [],
      likedVideos: [], blockedUsers: [], following: [], ...profile,
    });
  }

  for (const { menu, cover, ...restaurant } of restaurants) {
    const { id } = restaurant;
    await createAccount(id, restaurant.name);
    await db.doc(`users/${id}`).set({
      uid: id, username: restaurant.name, photoUrl: null, bio: "", role: "business",
      following: [], followers: [], favoriteTags: [], savedVideos: [], likedVideos: [],
      blockedUsers: [],
    });
    const ref = db.doc(`restaurants/${id}`);
    await db.recursiveDelete(ref);
    await ref.set({
      orderLink: "", reviewNote: "", isVerified: true, ...restaurant,
      imageUrl: (await uploadClip(id, cover)).cover,
      totalOrderClicks: posts.filter((post) => (post.at ?? post.by) === id)
        .reduce((sum, post) => sum + post.orders, 0),
      ratingSum: 0, ratingCount: 0,
    });
    if (restaurant.isVerified === false) continue;

    for (const [index, [name, price, category, clip]] of menu.entries()) {
      await ref.collection("menu").doc(`item-${index}`).set({
        id: `item-${index}`, name, price, category, description: "", isAvailable: true,
        imageUrl: (await uploadClip(id, clip)).cover,
      });
    }
    for (let i = 0; i < 30; i++) {
      const views = 40 + ((i * 37) % 90);
      await ref.collection("stats").doc(dayId(new Date(now + 3 * HOUR - i * 24 * HOUR))).set({
        views, likes: Math.round(views / 6), saves: Math.round(views / 14),
        shares: Math.round(views / 30), orderClicks: Math.round(views / 11),
        profileVisits: Math.round(views / 5),
        hours: { 13: Math.round(views / 4), 20: views, 21: Math.round(views / 2) },
      });
    }
  }

  const reviews = [
    ["demo-grill", "demo-user", 5, "Tastes like my grandmother made it."],
    ["demo-grill", "demo-foodie", 4, "Worth the wait on a Friday."],
    ["demo-sweets", "demo-foodie", 5, "The crack on that brûlée."],
    ["demo-karak", "demo-user", 4, "Quiet in the morning, great coffee."],
    ["demo-forno", "demo-foodie", 5, "Best crust in Saar."],
  ];
  const nameOf = (id) => people.find((person) => person.id === id).username;
  for (const [restaurantId, userId, rating, text] of reviews) {
    const ref = db.doc(`restaurants/${restaurantId}`);
    await ref.collection("reviews").doc(userId).set({
      userId, username: nameOf(userId), userPhotoUrl: null, rating, text,
      createdAt: new Date(now - 48 * HOUR).toISOString(),
    });
    await ref.update({
      ratingSum: admin.firestore.FieldValue.increment(rating),
      ratingCount: admin.firestore.FieldValue.increment(1),
    });
  }

  for (const [index, post] of posts.entries()) {
    const id = `demo-post-${index}`;
    const author = [...people, ...restaurants].find((account) => account.id === post.by);
    const isRestaurant = restaurants.includes(author);
    const restaurant = restaurants.find((r) => r.id === (isRestaurant ? post.by : post.at));
    const media = [];
    for (const name of post.photos ?? [post.clip]) media.push(await uploadClip(author.id, name));
    const comments = post.comments ?? [];
    const views = post.likes * 9;
    const ref = db.doc(`videos/${id}`);
    await db.recursiveDelete(ref);
    await ref.set({
      id, mediaType: post.clip ? "video" : "photo",
      videoUrl: post.clip ? media[0].video : "",
      imageUrls: post.photos ? media.map((item) => item.cover) : [],
      thumbnailUrl: media[0].cover,
      restaurantId: restaurant?.id ?? "", restaurantName: restaurant?.name ?? post.place,
      dishName: post.dish, userId: author.id, username: author.username ?? author.name,
      likes: post.likes, comments: comments.length, shares: Math.round(post.likes / 20),
      saves: Math.round(post.likes / 5), orderClicks: post.orders, views,
      watchSeconds: views * 8, tags: post.tags, price: post.price,
      createdAt: new Date(now - post.age * HOUR).toISOString(),
      offerText: post.offer ?? "",
      offerEndsAt: post.offer ? new Date(now + 72 * HOUR).toISOString() : null,
    });
    for (const [i, [userId, text]] of comments.entries()) {
      await ref.collection("comments").doc(`demo-${i}`).set({
        id: `demo-${i}`, userId, username: nameOf(userId), userPhotoUrl: null, text,
        createdAt: new Date(now - (i + 1) * HOUR).toISOString(),
      });
    }
  }
  const reported = `demo-post-${posts.findIndex((post) => post.clip === "rice-stew")}`;
  await db.doc(`reports/${reported}_demo-user`).set({
    videoId: reported, reporterId: "demo-user", reason: "Not about food",
    createdAt: admin.firestore.Timestamp.now(),
  });

  console.log(`Demo data ready. Every account's password is "${PASSWORD}":`);
  for (const { id } of [...people, ...restaurants]) console.log(`  ${id}@example.com`);
}

main().then(() => process.exit(0), (error) => {
  console.error(error);
  process.exit(1);
});
