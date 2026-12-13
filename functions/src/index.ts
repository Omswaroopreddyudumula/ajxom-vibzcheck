import {initializeApp} from "firebase-admin/app";
import {
  getFirestore,
  FieldValue,
  Timestamp,
} from "firebase-admin/firestore";
import {
  onCall,
  HttpsError,
  CallableRequest,
} from "firebase-functions/v2/https";
import {defineSecret} from "firebase-functions/params";

import {SpotifyService} from "./spotify/spotifyService";
import {
  requirePositiveInteger,
  requireString,
  requireStringArray,
} from "./utils/validation";

initializeApp();

const spotifyClientId =
  defineSecret("SPOTIFY_CLIENT_ID");

const spotifyClientSecret =
  defineSecret("SPOTIFY_CLIENT_SECRET");

function requireAuthenticatedUid(
  request: CallableRequest,
): string {
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "Authentication is required.",
    );
  }

  return request.auth.uid;
}

function createSpotifyService(): SpotifyService {
  return new SpotifyService(
    spotifyClientId.value(),
    spotifyClientSecret.value(),
  );
}

export const spotifySearchTracks =
  onCall(
    {
      secrets: [
        spotifyClientId,
        spotifyClientSecret,
      ],
    },
    async (request) => {
      requireAuthenticatedUid(request);

      const query =
        requireString(
          request.data?.query,
          "query",
          {
            minLength: 1,
            maxLength: 100,
          },
        );

      const limit =
        requirePositiveInteger(
          request.data?.limit,
          "limit",
          20,
          50,
        );

      const spotify =
        createSpotifyService();

      const tracks =
        await spotify.searchTracks(
          query,
          limit,
        );

      return {
        tracks,
      };
    },
  );

export const spotifyGetArtistGenres =
  onCall(
    {
      secrets: [
        spotifyClientId,
        spotifyClientSecret,
      ],
    },
    async (request) => {
      requireAuthenticatedUid(request);

      const artistIds =
        requireStringArray(
          request.data?.artistIds,
          "artistIds",
          50,
        );

      const spotify =
        createSpotifyService();

      const genres =
        await spotify.getArtistGenres(
          artistIds,
        );

      return {
        genres,
      };
    },
  );

export const joinRoom =
  onCall(async (request) => {
    const uid =
      requireAuthenticatedUid(request);

    const inviteCode =
      requireString(
        request.data?.inviteCode,
        "inviteCode",
        {
          minLength: 4,
          maxLength: 20,
        },
      ).toUpperCase();

    const firestore =
      getFirestore();

    const inviteRef =
      firestore
        .collection("roomInvites")
        .doc(inviteCode);

    const inviteSnapshot =
      await inviteRef.get();

    if (!inviteSnapshot.exists) {
      throw new HttpsError(
        "not-found",
        "No room was found for that invite code.",
      );
    }

    const roomId =
      inviteSnapshot.data()?.roomId;

    if (
      typeof roomId !== "string" ||
      roomId.length === 0
    ) {
      throw new HttpsError(
        "failed-precondition",
        "The invite is invalid.",
      );
    }

    const roomRef =
      firestore.collection("rooms").doc(roomId);

    const memberRef =
      firestore
        .collection("roomMembers")
        .doc(roomId)
        .collection("members")
        .doc(uid);

    const userRoomRef =
      firestore
        .collection("userRooms")
        .doc(uid)
        .collection("rooms")
        .doc(roomId);

    await firestore.runTransaction(
      async (transaction) => {
        const roomSnapshot =
          await transaction.get(roomRef);

        const memberSnapshot =
          await transaction.get(memberRef);

        if (!roomSnapshot.exists) {
          throw new HttpsError(
            "not-found",
            "The room no longer exists.",
          );
        }

        const now =
          Timestamp.now();

        if (memberSnapshot.exists) {
          const isActive =
            memberSnapshot.data()?.isActive === true;

          if (isActive) {
            return;
          }

          transaction.update(memberRef, {
            isActive: true,
            joinedAt: now,
          });

          transaction.set(userRoomRef, {
            roomId,
            joinedAt: now,
          });

          transaction.update(roomRef, {
            memberCount:
              FieldValue.increment(1),
          });

          return;
        }

        transaction.set(memberRef, {
          role: "member",
          isActive: true,
          joinedAt: now,
        });

        transaction.set(userRoomRef, {
          roomId,
          joinedAt: now,
        });

        transaction.update(roomRef, {
          memberCount:
            FieldValue.increment(1),
        });
      },
    );

    return {
      roomId,
    };
  });