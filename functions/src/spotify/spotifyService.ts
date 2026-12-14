import {HttpsError} from "firebase-functions/v2/https";
import {
  SpotifyArtistsResponse,
  SpotifySearchResponse,
  SpotifyTokenResponse,
  SpotifyTrack,
} from "./spotifyTypes";

const SPOTIFY_TOKEN_URL =
  "https://accounts.spotify.com/api/token";

const SPOTIFY_API_BASE =
  "https://api.spotify.com/v1";

let cachedAccessToken: string | null = null;
let tokenExpiresAt = 0;

export class SpotifyService {
  constructor(
    private readonly clientId: string,
    private readonly clientSecret: string,
  ) {}

  private async getAppAccessToken(): Promise<string> {
    const now = Date.now();

    if (
      cachedAccessToken &&
      now < tokenExpiresAt - 60_000
    ) {
      return cachedAccessToken;
    }

    const credentials =
      Buffer.from(
        `${this.clientId}:${this.clientSecret}`,
      ).toString("base64");

    const response =
      await fetch(SPOTIFY_TOKEN_URL, {
        method: "POST",
        headers: {
          "Authorization":
            `Basic ${credentials}`,
          "Content-Type":
            "application/x-www-form-urlencoded",
        },
        signal: AbortSignal.timeout(10000),
        body: new URLSearchParams({
          grant_type: "client_credentials",
        }),
      });

    if (!response.ok) {
      throw new HttpsError("unavailable", "Spotify authentication is unavailable.");
    }

    const data =
      await response.json() as
        SpotifyTokenResponse;

    if (
      typeof data.access_token !== "string" ||
      data.access_token.length === 0 ||
      typeof data.expires_in !== "number"
    ) {
      throw new Error(
        "Spotify returned an invalid token response.",
      );
    }

    cachedAccessToken =
      data.access_token;

    tokenExpiresAt =
      now + data.expires_in * 1000;

    return cachedAccessToken;
  }

  private async spotifyRequest(
    path: string,
    searchParams?: URLSearchParams,
    refreshed = false,
  ): Promise<unknown> {
    const accessToken =
      await this.getAppAccessToken();

    const url =
      new URL(
        `${SPOTIFY_API_BASE}${path}`,
      );

    if (searchParams) {
      searchParams.forEach(
        (value, key) => {
          url.searchParams.append(
            key,
            value,
          );
        },
      );
    }

    const response =
      await fetch(url.toString(), {
        signal: AbortSignal.timeout(10000),
        headers: {
          "Authorization":
            `Bearer ${accessToken}`,
          "Accept":
            "application/json",
        },
      });

    if (response.status === 401 && !refreshed) {
      cachedAccessToken = null;
      return this.spotifyRequest(path, searchParams, true);
    }
    if (response.status === 429) {
      throw new HttpsError('resource-exhausted', 'Spotify is busy. Try again later.', {retryAfter:response.headers.get('retry-after')});
    }
    if (!response.ok) throw new HttpsError('unavailable', 'Spotify is temporarily unavailable.');

    return response.json();
  }

  async getTrack(trackId: string): Promise<SpotifyTrack> {
    return await this.spotifyRequest(`/tracks/${encodeURIComponent(trackId)}`) as SpotifyTrack;
  }

  async searchTracks(
    query: string,
    limit: number,
  ): Promise<SpotifyTrack[]> {
    const params =
      new URLSearchParams({
        q: query,
        type: "track",
        limit: String(Math.max(1, Math.min(10, Math.trunc(limit) || 5))),
        market: "US",
      });

    const data =
      await this.spotifyRequest(
        "/search",
        params,
      ) as SpotifySearchResponse;

    const tracks =
      data?.tracks?.items;

    if (!Array.isArray(tracks)) {
      throw new Error(
        "Spotify returned an invalid " +
        "search response.",
      );
    }

    return tracks.filter(
      (track) =>
        typeof track.id === "string" &&
        typeof track.name === "string" &&
        typeof track.uri === "string",
    );
  }

  async getArtistGenreMap(artistIds: string[]): Promise<Record<string,string[]>> {
    const ids=[...new Set(artistIds)].slice(0,50);
    if(!ids.length)return {};
    const data=await this.spotifyRequest('/artists',new URLSearchParams({ids:ids.join(',')})) as SpotifyArtistsResponse;
    const result:Record<string,string[]>={};
    for(const artist of data.artists??[]) {
      if(artist.id)result[artist.id]=(artist.genres??[]).filter((g):g is string=>typeof g==='string');
    }
    return result;
  }

  async getArtistGenres(
    artistIds: string[],
  ): Promise<string[]> {
    const ids =
      artistIds
        .filter(
          (id) =>
            typeof id === "string" &&
            id.length > 0,
        )
        .slice(0, 50)
        .join(",");

    if (ids.length === 0) {
      return [];
    }

    const params =
      new URLSearchParams({
        ids,
      });

    const data =
      await this.spotifyRequest(
        "/artists",
        params,
      ) as SpotifyArtistsResponse;

    const artists =
      data?.artists;

    if (!Array.isArray(artists)) {
      throw new Error(
        "Spotify returned invalid " +
        "artist data.",
      );
    }

    const genres =
      new Set<string>();

    for (const artist of artists) {
      if (!Array.isArray(artist?.genres)) {
        continue;
      }

      for (const genre of artist.genres) {
        if (
          typeof genre === "string" &&
          genre.trim().length > 0
        ) {
          genres.add(
            genre.trim().toLowerCase(),
          );
        }
      }
    }

    return [...genres];
  }
}