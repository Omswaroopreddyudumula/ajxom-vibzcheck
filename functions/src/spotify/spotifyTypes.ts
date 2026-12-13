export interface SpotifyImage {
  url?: string;
  height?: number;
  width?: number;
}

export interface SpotifyArtistReference {
  id?: string;
  name?: string;
  uri?: string;
}

export interface SpotifyAlbumReference {
  name?: string;
  images?: SpotifyImage[];
}

export interface SpotifyTrack {
  id?: string;
  name?: string;
  uri?: string;
  duration_ms?: number;
  preview_url?: string | null;
  artists?: SpotifyArtistReference[];
  album?: SpotifyAlbumReference;
}

export interface SpotifySearchResponse {
  tracks?: {
    items?: SpotifyTrack[];
  };
}

export interface SpotifyArtist {
  id?: string;
  name?: string;
  genres?: string[];
}

export interface SpotifyArtistsResponse {
  artists?: SpotifyArtist[];
}

export interface SpotifyTokenResponse {
  access_token: string;
  token_type: string;
  expires_in: number;
}