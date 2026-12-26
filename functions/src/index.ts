import * as functions from "firebase-functions/v1";
import * as admin from "firebase-admin";
import { FieldValue } from "firebase-admin/firestore";

admin.initializeApp();
const db = admin.firestore();

const FCM_BATCH_SIZE = 500;
const GET_ALL_BATCH_SIZE = 300;

interface Message {
  title: string;
  body: string;
  videoId?: string;
}

function chunk<T>(items: T[], size: number): T[][] {
  const chunks: T[][] = [];
  for (let i = 0; i < items.length; i += size) {
    chunks.push(items.slice(i, i + size));
  }
  return chunks;
}

/** Sends a push to every device of these users and forgets dead tokens. */
async function notify(userIds: string[], message: Message): Promise<void> {
  const targets: { token: string; ref: admin.firestore.DocumentReference }[] = [];
  for (const ids of chunk(userIds, GET_ALL_BATCH_SIZE)) {
    const accounts = await db.getAll(
      ...ids.map((id) => db.doc(`users/${id}/private/account`))
    );
    for (const account of accounts) {
      for (const token of account.get("fcmTokens") ?? []) {
        targets.push({ token, ref: account.ref });
      }
    }
  }

  for (const batch of chunk(targets, FCM_BATCH_SIZE)) {
    const result = await admin.messaging().sendEachForMulticast({
      tokens: batch.map((target) => target.token),
      notification: { title: message.title, body: message.body },
      data: message.videoId ? { videoId: message.videoId } : {},
    });
    await Promise.all(
      result.responses.map((response, i) =>
        response.error?.code === "messaging/registration-token-not-registered"
          ? batch[i].ref.update({
              fcmTokens: FieldValue.arrayRemove(batch[i].token),
            })
          : undefined
      )
    );
  }
}

/** Tells followers about a restaurant's post, or a restaurant about a customer's. */
export const onNewVideo = functions.firestore
  .document("videos/{videoId}")
  .onCreate(async (snapshot, context) => {
    const post = snapshot.data();
    const videoId = context.params.videoId;
    if (!post.restaurantId) return;

    if (post.userId !== post.restaurantId) {
      await notify([post.restaurantId], {
        title: `@${post.username} posted about you`,
        body: post.dishName,
        videoId,
      });
      return;
    }

    const followers = await db
      .collection("users")
      .where("following", "array-contains", post.restaurantId)
      .select()
      .get();
    await notify(
      followers.docs.map((doc) => doc.id),
      {
        title: post.offerText
          ? `New offer from ${post.restaurantName}`
          : `Fresh from ${post.restaurantName}`,
        body: post.offerText || post.dishName,
        videoId,
      }
    );
  });

export const onNewComment = functions.firestore
  .document("videos/{videoId}/comments/{commentId}")
  .onCreate(async (snapshot, context) => {
    const comment = snapshot.data();
    const videoId = context.params.videoId;
    const post = await db.doc(`videos/${videoId}`).get();
    const ownerId = post.get("userId");
    if (!ownerId || ownerId === comment.userId) return;
    await notify([ownerId], {
      title: `${comment.username} commented on your post`,
      body: comment.text,
      videoId,
    });
  });

/** Lets an owner know when their page is approved or sent back. */
export const onRestaurantReviewed = functions.firestore
  .document("restaurants/{restaurantId}")
  .onUpdate(async (change, context) => {
    const before = change.before.data();
    const after = change.after.data();
    if (!before.isVerified && after.isVerified) {
      await notify([context.params.restaurantId], {
        title: `${after.name} is verified`,
        body: "You can start posting on Akalt.",
      });
    } else if (after.reviewNote && after.reviewNote !== before.reviewNote) {
      await notify([context.params.restaurantId], {
        title: "Your restaurant page needs changes",
        body: after.reviewNote,
      });
    }
  });

/** Removes what the app can't: likes, comments, reports and leftover files. */
export const onVideoDeleted = functions.firestore
  .document("videos/{videoId}")
  .onDelete(async (snapshot, context) => {
    await db.recursiveDelete(snapshot.ref);

    const reports = await db
      .collection("reports")
      .where("videoId", "==", context.params.videoId)
      .get();
    await Promise.all(reports.docs.map((doc) => doc.ref.delete()));

    const post = snapshot.data();
    const urls: string[] = [post.videoUrl, post.thumbnailUrl, ...(post.imageUrls ?? [])];
    const bucket = admin.storage().bucket();
    await Promise.all(
      urls.map((url) => {
        const path = /\/o\/([^?]+)/.exec(url ?? "")?.[1];
        if (!path) return undefined;
        const name = decodeURIComponent(path);
        // The URL comes from the client, so only touch the author's own files.
        if (name.split("/")[1] !== post.userId) return undefined;
        return bucket.file(name).delete({ ignoreNotFound: true });
      })
    );
  });

/** Clears what a deleted account leaves on other people's pages. */
export const onUserDeleted = functions.auth.user().onDelete(async (user) => {
  const comments = await db
    .collectionGroup("comments")
    .where("userId", "==", user.uid)
    .get();
  for (const comment of comments.docs) {
    const post = comment.ref.parent.parent!;
    await comment.ref.delete();
    if ((await post.get()).exists) {
      await post.update({ comments: FieldValue.increment(-1) });
    }
  }

  const reviews = await db
    .collectionGroup("reviews")
    .where("userId", "==", user.uid)
    .get();
  for (const review of reviews.docs) {
    const restaurant = review.ref.parent.parent!;
    await review.ref.delete();
    if ((await restaurant.get()).exists) {
      await restaurant.update({
        ratingSum: FieldValue.increment(-review.get("rating")),
        ratingCount: FieldValue.increment(-1),
      });
    }
  }

  const bucket = admin.storage().bucket();
  await Promise.all(
    ["videos", "photos", "thumbnails", "avatars", "restaurants", "menu"].map(
      (folder) => bucket.deleteFiles({ prefix: `${folder}/${user.uid}/` })
    )
  );
  await db.recursiveDelete(db.doc(`users/${user.uid}`));
  await db.recursiveDelete(db.doc(`restaurants/${user.uid}`));
});
