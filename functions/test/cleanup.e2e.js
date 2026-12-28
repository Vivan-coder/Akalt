/**
 * Checks the clean-up functions against the emulators:
 * `npm run test:functions`. Uses a demo project, so nothing live is touched.
 */
const assert = require("node:assert/strict");
const admin = require("firebase-admin");

const projectId = process.env.GCLOUD_PROJECT ?? "";
if (!projectId.startsWith("demo-")) throw new Error("Use a demo- project");
const storageBucket = `${projectId}.appspot.com`;
admin.initializeApp({ projectId, storageBucket });
const db = admin.firestore();
const bucket = admin.storage().bucket();

const urlOf = (path) =>
  `https://host/v0/b/${storageBucket}/o/${encodeURIComponent(path)}?alt=media`;
const fileExists = async (path) => (await bucket.file(path).exists())[0];

async function waitFor(what, check) {
  const deadline = Date.now() + 15000;
  while (!(await check())) {
    if (Date.now() > deadline) throw new Error(`Timed out: ${what}`);
    await new Promise((resolve) => setTimeout(resolve, 250));
  }
  console.log(`ok - ${what}`);
}

async function main() {
  const own = "photos/ali/a.jpg";
  const other = "photos/sara/b.jpg";
  await Promise.all([own, other].map((path) => bucket.file(path).save("x")));

  // Deleting a post, with a link to someone else's file slipped in.
  const post = db.doc("videos/p1");
  await post.set({ userId: "ali", restaurantId: "", imageUrls: [urlOf(own), urlOf(other)] });
  await post.collection("likes").doc("sara").set({});
  await db.doc("reports/r1").set({ videoId: "p1" });
  await post.delete();
  await waitFor("post files deleted", async () => !(await fileExists(own)));
  await waitFor("likes deleted", async () => (await post.collection("likes").get()).empty);
  await waitFor("reports deleted", async () => !(await db.doc("reports/r1").get()).exists);
  assert.ok(await fileExists(other), "someone else's file must stay");
  console.log("ok - other people's files are safe");

  // Deleting an account.
  await admin.auth().createUser({ uid: "sara", email: "sara@example.com" });
  await db.doc("users/sara").set({ username: "sara" });
  await db.doc("users/sara/private/account").set({ email: "sara@example.com" });
  await db.doc("videos/p2").set({ userId: "ali", restaurantId: "", comments: 1 });
  await db.doc("videos/p2/comments/c1").set({ userId: "sara", username: "sara", text: "Hi" });
  await db.doc("restaurants/cafe").set({ name: "Cafe", ratingSum: 9, ratingCount: 2 });
  await db.doc("restaurants/cafe/reviews/sara").set({ userId: "sara", rating: 4 });
  await admin.auth().deleteUser("sara");
  await waitFor("private data deleted", async () =>
    !(await db.doc("users/sara/private/account").get()).exists);
  await waitFor("account files deleted", async () => !(await fileExists(other)));
  assert.equal((await db.doc("videos/p2").get()).get("comments"), 0);
  const cafe = (await db.doc("restaurants/cafe").get()).data();
  assert.deepEqual([cafe.ratingSum, cafe.ratingCount], [5, 1]);
  console.log("ok - comment count and rating corrected");
}

main().then(() => process.exit(0), (error) => {
  console.error(error);
  process.exit(1);
});
