import {HttpsError} from "firebase-functions/v2/https";

export function requireString(
  value: unknown,
  fieldName: string,
  options: {
    minLength?: number;
    maxLength?: number;
  } = {},
): string {
  if (typeof value !== "string") {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} must be a string.`,
    );
  }

  const trimmedValue = value.trim();

  const minLength = options.minLength ?? 1;
  const maxLength = options.maxLength ?? 500;

  if (trimmedValue.length < minLength) {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} is required.`,
    );
  }

  if (trimmedValue.length > maxLength) {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} is too long.`,
    );
  }

  return trimmedValue;
}

export function requireStringArray(
  value: unknown,
  fieldName: string,
  maxItems: number,
): string[] {
  if (!Array.isArray(value)) {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} must be an array.`,
    );
  }

  const validItems = value
    .filter(
      (item): item is string =>
        typeof item === "string" &&
        item.trim().length > 0,
    )
    .map((item) => item.trim())
    .slice(0, maxItems);

  return [...new Set(validItems)];
}

export function requirePositiveInteger(
  value: unknown,
  fieldName: string,
  defaultValue: number,
  maximum: number,
): number {
  if (value === undefined || value === null) {
    return defaultValue;
  }

  if (
    typeof value !== "number" ||
    !Number.isInteger(value) ||
    value < 1
  ) {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} must be a positive integer.`,
    );
  }

  return Math.min(value, maximum);
}

export function requireObject(
  value: unknown,
  fieldName: string,
): Record<string, unknown> {
  if (
    value === null ||
    typeof value !== "object" ||
    Array.isArray(value)
  ) {
    throw new HttpsError(
      "invalid-argument",
      `${fieldName} must be an object.`,
    );
  }

  return value as Record<string, unknown>;
}