/**
 * Fills the local emulators with demo data. All names are made up.
 * Run `npm run seed` while `firebase emulators:start` is running.
 * It refuses to touch the live project.
 */
process.env.FIRESTORE_EMULATOR_HOST ??= "127.0.0.1:8080";
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= "127.0.0.1:9099";
for (const name of ["FIRESTORE_EMULATOR_HOST", "FIREBASE_AUTH_EMULATOR_HOST"]) {
  if (!/^(127\.0\.0\.1|localhost):\d+$/.test(process.env[name])) {
    throw new Error(`${name} must point at a local emulator`);
  }
}

const admin = require("firebase-admin");
admin.initializeApp({ projectId: "akalt-27d06" });
const db = admin.firestore();

const PASSWORD = "password";
const HOUR = 60 * 60 * 1000;
// Generic stock photos: free food photo services come and go.
const photo = (seed) => `https://picsum.photos/seed/akalt-${seed}/720/1080`;
const VIDEOS = "https://flutter.github.io/assets-for-api-docs/assets/videos";

const restaurants = [
  {
    id: "demo-karak", name: "Karak Corner", cuisine: "Cafe", address: "Block 338, Adliya",
    latitude: 26.2154, longitude: 50.5936, priceRange: "$", tags: ["karak", "breakfast"],
    bio: "Karak, chapati and long nights.", imageUrl: photo(11),
    referralLinks: { whatsapp: "3300 0001", instagram: "@karakcorner.demo" },
  },
  {
    id: "demo-grill", name: "Pearl Diver Grill", cuisine: "Bahraini", address: "Corniche, Muharraq",
    latitude: 26.2540, longitude: 50.6190, priceRange: "$$", tags: ["machboos", "seafood"],
    bio: "Family machboos recipes since 1987.", imageUrl: photo(12),
    referralLinks: { whatsapp: "3300 0002", talabat: "talabat.com/bahrain" },
  },
  {
    id: "demo-smash", name: "Seef Smash", cuisine: "Burgers", address: "Seef District",
    latitude: 26.2385, longitude: 50.5410, priceRange: "$$", tags: ["burger", "latenight"],
    bio: "Two patties. Crispy edges.", imageUrl: photo(13),
    referralLinks: { whatsapp: "3300 0003" }, orderLink: "https://example.com/order",
  },
  {
    id: "demo-pending", name: "Riffa Rolls", cuisine: "Shawarma", address: "Riffa",
    latitude: 26.1300, longitude: 50.5550, priceRange: "$", tags: ["shawarma"],
    bio: "Waiting for approval.", imageUrl: photo(14),
    referralLinks: { whatsapp: "3300 0004" }, isVerified: false,
  },
];

const people = [
  { id: "demo-user", username: "noor.eats", role: "user", bio: "Always hungry in Manama." },
  { id: "demo-admin", username: "akalt.team", role: "user", isAdmin: true },
];

const posts = [
  { by: "demo-grill", dish: "Chicken machboos with extra daqoos", price: 3.2, tags: ["machboos", "rice"], video: "bee.mp4", image: photo(21), age: 3, likes: 214, saves: 61, orders: 34, views: 2900, offer: "Free laban with every machboos" },
  { by: "demo-smash", dish: "Double smash, burnt onions", price: 2.8, tags: ["burger", "latenight"], images: [photo(22), photo(23), photo(24)], age: 9, likes: 480, saves: 120, orders: 77, views: 6100 },
  { by: "demo-karak", dish: "Karak and cheese chapati, the 6 AM classic", price: 0.7, tags: ["karak", "breakfast"], video: "butterfly.mp4", image: photo(25), age: 20, likes: 96, saves: 18, orders: 12, views: 1200 },
  { by: "demo-user", at: "demo-grill", dish: "Worth the drive to Muharraq", price: 0, tags: ["machboos"], images: [photo(26)], age: 30, likes: 41, saves: 9, orders: 5, views: 700 },
  { by: "demo-user", place: "A tiny samboosa stall in Isa Town", dish: "Cheese samboosa straight from the oil", price: 0.3, tags: ["samboosa", "snack"], images: [photo(27)], age: 50, likes: 73, saves: 22, orders: 0, views: 900 },
];

const dayId = (date) => date.toISOString().slice(0, 10);

async function createAccount(id, username) {
  await admin.auth().deleteUser(id).catch(() => {});
  await admin.auth().createUser({
    uid: id, email: `${id}@example.com`, password: PASSWORD, displayName: username,
  });
}

async function main() {
  const now = Date.now();

  for (const person of people) {
    const { id, ...profile } = person;
    await createAccount(id, profile.username);
    await db.doc(`users/${id}`).set({
      uid: id, photoUrl: null, bio: "", followers: [], favoriteTags: [], savedVideos: [],
      likedVideos: [], blockedUsers: [],
      following: id === "demo-user" ? ["demo-grill"] : [], ...profile,
    });
  }

  for (const restaurant of restaurants) {
    const { id } = restaurant;
    await createAccount(id, restaurant.name);
    await db.doc(`users/${id}`).set({
      uid: id, username: restaurant.name, photoUrl: null, bio: "", role: "business",
      following: [], followers: [], favoriteTags: [], savedVideos: [], likedVideos: [],
      blockedUsers: [],
    });
    const ref = db.doc(`restaurants/${id}`);
    await ref.set({
      orderLink: "", reviewNote: "", isVerified: true, ...restaurant,
      followersCount: id === "demo-grill" ? 1 : 0, totalOrderClicks: 0,
      ratingSum: 0, ratingCount: 0,
    });
    if (restaurant.isVerified === false) continue;

    for (const [index, [name, price, category]] of [
      ["House special", 3.2, "Mains"], ["Small plate", 1.4, "Starters"],
      ["Fresh lemon mint", 0.9, "Drinks"],
    ].entries()) {
      await ref.collection("menu").doc(`item-${index}`).set({
        id: `item-${index}`, name, price, category, description: "", isAvailable: index !== 1,
        imageUrl: "",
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

  await db.doc("restaurants/demo-grill/reviews/demo-user").set({
    userId: "demo-user", username: "noor.eats", userPhotoUrl: null, rating: 5,
    text: "Tastes like my grandmother made it.", createdAt: new Date(now - 48 * HOUR).toISOString(),
  });
  await db.doc("restaurants/demo-grill").update({ ratingSum: 5, ratingCount: 1 });

  for (const [index, post] of posts.entries()) {
    const id = `demo-post-${index}`;
    const author = [...people, ...restaurants].find((account) => account.id === post.by);
    const isRestaurant = restaurants.includes(author);
    const restaurant = restaurants.find((r) => r.id === (isRestaurant ? post.by : post.at));
    await db.doc(`videos/${id}`).set({
      id, mediaType: post.video ? "video" : "photo",
      videoUrl: post.video ? `${VIDEOS}/${post.video}` : "",
      imageUrls: post.images ?? [], thumbnailUrl: post.image ?? post.images[0],
      restaurantId: restaurant?.id ?? "", restaurantName: restaurant?.name ?? post.place,
      dishName: post.dish, userId: author.id, username: author.username ?? author.name,
      likes: post.likes, comments: index === 0 ? 1 : 0, shares: Math.round(post.likes / 20),
      saves: post.saves, orderClicks: post.orders, views: post.views,
      watchSeconds: post.views * 8, tags: post.tags, price: post.price,
      createdAt: new Date(now - post.age * HOUR).toISOString(),
      offerText: post.offer ?? "",
      offerEndsAt: post.offer ? new Date(now + 72 * HOUR).toISOString() : null,
    });
  }
  await db.doc("videos/demo-post-0/comments/demo-comment").set({
    id: "demo-comment", userId: "demo-user", username: "noor.eats", userPhotoUrl: null,
    text: "The daqoos is the best part", createdAt: new Date(now - HOUR).toISOString(),
  });
  await db.doc("reports/demo-post-4_demo-karak").set({
    videoId: "demo-post-4", reporterId: "demo-karak", reason: "Not about food",
    createdAt: admin.firestore.Timestamp.now(),
  });

  console.log(`Demo data ready. Every account's password is "${PASSWORD}":`);
  for (const { id } of [...people, ...restaurants]) console.log(`  ${id}@example.com`);
}

main().then(() => process.exit(0), (error) => {
  console.error(error);
  process.exit(1);
});
