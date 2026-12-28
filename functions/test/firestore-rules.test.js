// Run with `npm run test:rules`, which starts the Firestore emulator.
const { readFileSync } = require("node:fs");
const { join } = require("node:path");
const { after, before, beforeEach, test } = require("node:test");
const {
  assertFails, assertSucceeds, initializeTestEnvironment,
} = require("@firebase/rules-unit-testing");
const {
  collection, deleteDoc, doc, getDoc, getDocs, increment, runTransaction, serverTimestamp,
  setDoc, updateDoc, writeBatch, arrayUnion, arrayRemove,
} = require("firebase/firestore");

let env;
const db = (uid) =>
  (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();

const user = (uid, extra = {}) => ({
  uid, username: uid, photoUrl: null, bio: "", following: [], followers: [],
  favoriteTags: [], savedVideos: [], likedVideos: [], blockedUsers: [], role: "user", ...extra,
});
const restaurant = (id, extra = {}) => ({
  id, name: id, cuisine: "Cafe", bio: "", imageUrl: "", address: "Manama", latitude: 0,
  longitude: 0, priceRange: "$", tags: [], orderLink: "", referralLinks: {}, followersCount: 0,
  totalOrderClicks: 0, ratingSum: 0, ratingCount: 0, isVerified: false, reviewNote: "", ...extra,
});
const post = (id, userId, extra = {}) => ({
  id, mediaType: "video", videoUrl: "", imageUrls: [], thumbnailUrl: "", restaurantId: "",
  restaurantName: "Somewhere", dishName: "Dish", userId, username: userId, likes: 0, comments: 0,
  shares: 0, saves: 0, orderClicks: 0, views: 0, watchSeconds: 0, tags: [],
  createdAt: "2026-01-01T00:00:00.000Z", price: 1, offerText: "", offerEndsAt: null, ...extra,
});

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "akalt-rules-test",
    firestore: { rules: readFileSync(join(__dirname, "../../firestore.rules"), "utf8") },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const admin = context.firestore();
    await setDoc(doc(admin, "users/ali"), user("ali"));
    await setDoc(doc(admin, "users/sara"), user("sara"));
    await setDoc(doc(admin, "users/boss"), user("boss", { isAdmin: true }));
    await setDoc(doc(admin, "users/cafe"), user("cafe", { role: "business" }));
    await setDoc(doc(admin, "users/cafe/private/account"), { email: "x", fcmTokens: [] });
    await setDoc(doc(admin, "users/newplace"), user("newplace", { role: "business" }));
    await setDoc(doc(admin, "restaurants/cafe"), restaurant("cafe", { isVerified: true }));
    await setDoc(doc(admin, "restaurants/newplace"), restaurant("newplace"));
    await setDoc(doc(admin, "videos/p1"), post("p1", "cafe", { restaurantId: "cafe" }));
  });
});

test("nobody can make themselves an admin", async () => {
  await assertFails(updateDoc(doc(db("ali"), "users/ali"), { isAdmin: true }));
  await assertFails(setDoc(doc(db("eve"), "users/eve"), user("eve", { isAdmin: true })));
  await assertSucceeds(setDoc(doc(db("eve"), "users/eve"), user("eve")));
});

test("people edit their own profile only", async () => {
  await assertSucceeds(updateDoc(doc(db("ali"), "users/ali"), { username: "ali2", bio: "hi" }));
  await assertSucceeds(updateDoc(doc(db("ali"), "users/ali"), { role: "business" }));
  await assertFails(updateDoc(doc(db("ali"), "users/ali"), { username: "" }));
  await assertFails(updateDoc(doc(db("ali"), "users/sara"), { username: "hacked" }));
  await assertFails(deleteDoc(doc(db("ali"), "users/sara")));
});

test("email and push tokens are private", async () => {
  await assertSucceeds(getDoc(doc(db("cafe"), "users/cafe/private/account")));
  await assertFails(getDoc(doc(db("ali"), "users/cafe/private/account")));
  await assertFails(updateDoc(doc(db("ali"), "users/cafe/private/account"), { fcmTokens: ["x"] }));
  await assertFails(getDoc(doc(db(), "users/ali")));
});

test("followers can only add or remove themselves", async () => {
  const sara = "users/sara";
  await assertSucceeds(updateDoc(doc(db("ali"), sara), { followers: arrayUnion("ali") }));
  await assertFails(updateDoc(doc(db("ali"), sara), { followers: arrayUnion("boss") }));
  await assertFails(updateDoc(doc(db("cafe"), sara), { followers: [] }));
  await assertSucceeds(updateDoc(doc(db("ali"), sara), { followers: arrayRemove("ali") }));
});

test("owners can't verify themselves or change their counters", async () => {
  const mine = doc(db("newplace"), "restaurants/newplace");
  await assertFails(updateDoc(mine, { isVerified: true }));
  await assertFails(updateDoc(mine, { followersCount: 999 }));
  await assertFails(updateDoc(mine, { ratingSum: 5, ratingCount: 1 }));
  await assertSucceeds(updateDoc(mine, { bio: "New bio", reviewNote: "" }));
  await assertSucceeds(updateDoc(doc(db("boss"), "restaurants/newplace"), { isVerified: true }));
});

test("a new page starts unverified and empty", async () => {
  const ref = doc(db("ali"), "restaurants/ali");
  await assertFails(setDoc(ref, restaurant("ali", { isVerified: true })));
  await assertFails(setDoc(ref, restaurant("ali", { followersCount: 50 })));
  await assertFails(setDoc(doc(db("ali"), "restaurants/other"), restaurant("other")));
  await assertSucceeds(setDoc(ref, restaurant("ali")));
});

test("following a restaurant moves its count by one, once", async () => {
  const follow = (uid, change) => {
    const store = db(uid);
    const batch = writeBatch(store);
    batch.update(doc(store, `users/${uid}`), {
      following: change > 0 ? arrayUnion("cafe") : arrayRemove("cafe"),
    });
    batch.update(doc(store, "restaurants/cafe"), { followersCount: increment(change) });
    return batch.commit();
  };
  await assertFails(updateDoc(doc(db("ali"), "restaurants/cafe"), { followersCount: increment(1) }));
  await assertSucceeds(follow("ali", 1));
  await assertFails(follow("ali", 1));
  await assertSucceeds(follow("ali", -1));
});

test("posting rules", async () => {
  const create = (uid, data) => setDoc(doc(db(uid), "videos/new"), data);
  await assertFails(create("ali", post("new", "sara")));
  await assertFails(create("ali", post("new", "ali", { likes: 1000 })));
  await assertFails(create("ali", post("new", "ali", { offerText: "Free!" })));
  await assertFails(create("ali", post("new", "ali", { price: -1 })));
  await assertFails(create("newplace", post("new", "newplace", { restaurantId: "newplace" })));
  await assertSucceeds(create("ali", post("new", "ali", { restaurantId: "cafe" })));
  await assertSucceeds(
    setDoc(doc(db("cafe"), "videos/offer"),
      post("offer", "cafe", { restaurantId: "cafe", offerText: "2 for 1" })));
});

test("authors edit their caption, not their numbers", async () => {
  await assertSucceeds(updateDoc(doc(db("cafe"), "videos/p1"), { dishName: "Karak", price: 0.5 }));
  await assertFails(updateDoc(doc(db("cafe"), "videos/p1"), { likes: 500 }));
  await assertFails(updateDoc(doc(db("ali"), "videos/p1"), { dishName: "Hacked" }));
  await assertFails(deleteDoc(doc(db("ali"), "videos/p1")));
  await assertSucceeds(deleteDoc(doc(db("boss"), "videos/p1")));
});

test("a like needs a like document, and counts once", async () => {
  const like = (uid, on) => {
    const store = db(uid);
    const batch = writeBatch(store);
    const ref = doc(store, `videos/p1/likes/${uid}`);
    on ? batch.set(ref, { createdAt: serverTimestamp() }) : batch.delete(ref);
    batch.update(doc(store, "videos/p1"), { likes: increment(on ? 1 : -1) });
    return batch.commit();
  };
  await assertFails(updateDoc(doc(db("ali"), "videos/p1"), { likes: increment(1) }));
  await assertFails(setDoc(doc(db("ali"), "videos/p1/likes/ali"), {}));
  await assertSucceeds(like("ali", true));
  await assertFails(like("ali", true));
  await assertSucceeds(like("ali", false));
});

test("counters move one step at a time", async () => {
  const ref = doc(db("ali"), "videos/p1");
  for (const field of ["views", "shares", "orderClicks", "saves"]) {
    await assertSucceeds(updateDoc(ref, { [field]: increment(1) }));
    await assertFails(updateDoc(ref, { [field]: increment(50) }));
  }
  await assertSucceeds(updateDoc(ref, { watchSeconds: increment(30) }));
  await assertFails(updateDoc(ref, { watchSeconds: increment(5000) }));
  await assertFails(updateDoc(doc(db(), "videos/p1"), { views: increment(1) }));
});

test("comments", async () => {
  const add = (uid, id, data) => {
    const store = db(uid);
    const batch = writeBatch(store);
    batch.set(doc(store, `videos/p1/comments/${id}`), data);
    batch.update(doc(store, "videos/p1"), { comments: increment(1) });
    return batch.commit();
  };
  const remove = (uid, id) => {
    const store = db(uid);
    const batch = writeBatch(store);
    batch.delete(doc(store, `videos/p1/comments/${id}`));
    batch.update(doc(store, "videos/p1"), { comments: increment(-1) });
    return batch.commit();
  };
  await assertFails(add("ali", "c1", { userId: "sara", text: "fake" }));
  await assertFails(add("ali", "c1", { userId: "ali", text: "" }));
  await assertSucceeds(add("ali", "c1", { userId: "ali", text: "Nice" }));
  await assertSucceeds(add("ali", "c2", { userId: "ali", text: "Again" }));
  await assertFails(remove("sara", "c1"));
  await assertSucceeds(remove("ali", "c1"));
  await assertSucceeds(remove("cafe", "c2")); // The post's author.
});

test("ratings have to match the reviews", async () => {
  const review = (uid, rating, sum, count) => {
    const store = db(uid);
    return runTransaction(store, async (transaction) => {
      transaction.set(doc(store, `restaurants/cafe/reviews/${uid}`), {
        userId: uid, username: uid, rating, text: "", createdAt: "2026-01-01",
      });
      transaction.update(doc(store, "restaurants/cafe"), {
        ratingSum: increment(sum), ratingCount: increment(count),
      });
    });
  };
  await assertFails(updateDoc(doc(db("ali"), "restaurants/cafe"), {
    ratingSum: increment(5), ratingCount: increment(1),
  }));
  await assertFails(review("ali", 5, 500, 1));
  await assertFails(review("ali", 9, 9, 1));
  await assertFails(review("cafe", 5, 5, 1)); // Reviewing yourself.
  await assertSucceeds(review("ali", 5, 5, 1));
  await assertSucceeds(review("ali", 2, -3, 0));
  await assertFails(review("ali", 2, 2, 1));
});

test("statistics accept single events and are private to the owner", async () => {
  const hour = String((new Date().getUTCHours() + 3) % 24);
  const path = "restaurants/cafe/stats/2026-12-26";
  const record = (uid, fields) => setDoc(doc(db(uid), path), fields, { merge: true });
  const event = (field) => ({ [field]: increment(1), hours: { [hour]: increment(1) } });

  await assertSucceeds(record("ali", event("views")));
  await assertSucceeds(record("ali", event("views")));
  await assertSucceeds(record("sara", event("orderClicks")));
  await assertFails(record("ali", { ...event("views"), views: increment(100) }));
  await assertFails(record("ali", { views: increment(1) }));
  await assertFails(record("cafe", event("views"))); // Inflating your own numbers.

  await assertSucceeds(getDoc(doc(db("cafe"), path)));
  await assertSucceeds(getDocs(collection(db("cafe"), "restaurants/cafe/stats")));
  await assertFails(getDoc(doc(db("ali"), path)));
});

test("menus belong to their restaurant", async () => {
  const item = { name: "Karak", price: 0.3 };
  await assertSucceeds(setDoc(doc(db("cafe"), "restaurants/cafe/menu/m1"), item));
  await assertFails(setDoc(doc(db("ali"), "restaurants/cafe/menu/m2"), item));
  await assertSucceeds(getDoc(doc(db(), "restaurants/cafe/menu/m1")));
});

test("only admins see reports", async () => {
  const report = { videoId: "p1", reporterId: "ali", reason: "Spam" };
  await assertSucceeds(setDoc(doc(db("ali"), "reports/p1_ali"), report));
  await assertFails(setDoc(doc(db("sara"), "reports/p1_ali"), report));
  await assertFails(getDocs(collection(db("ali"), "reports")));
  await assertSucceeds(getDocs(collection(db("boss"), "reports")));
  await assertSucceeds(deleteDoc(doc(db("boss"), "reports/p1_ali")));
});
