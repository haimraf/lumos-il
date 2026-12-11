import type { Metadata } from "next";

export const SITE_URL = "https://lumos-il.co.il";

export function getCanonicalUrl(path: string = "/") {
  return new URL(path, SITE_URL).toString();
}

export function getNewsArticlePath(articleId: string) {
  return `/news/${articleId}`;
}

export function getNewsArticleUrl(articleId: string) {
  return getCanonicalUrl(getNewsArticlePath(articleId));
}

export function withCanonical(metadata: Metadata, path: string): Metadata {
  return {
    ...metadata,
    alternates: {
      ...metadata.alternates,
      canonical: getCanonicalUrl(path),
    },
  };
}

const NAMED_ENTITIES: Record<string, string> = {
  nbsp: " ",
  amp: "&",
  quot: '"',
  apos: "'",
  lt: "<",
  gt: ">",
  ndash: "–",
  mdash: "—",
  hellip: "…",
  rlm: "",
  lrm: "",
  zwj: "",
  zwnj: "",
};

/** HTML from the editor → plain text for meta descriptions (no tags, no &nbsp;). */
export function htmlToPlainText(value: string | null | undefined) {
  return String(value || "")
    .replace(/<[^>]*>?/gm, " ")
    .replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (match, code: string) => {
      const lower = code.toLowerCase();
      if (lower.startsWith("#x")) return safeCodePoint(parseInt(lower.slice(2), 16), match);
      if (lower.startsWith("#")) return safeCodePoint(parseInt(lower.slice(1), 10), match);
      return NAMED_ENTITIES[lower] ?? match;
    })
    .replace(/[ \s]+/g, " ")
    .trim();
}

function safeCodePoint(codePoint: number, fallback: string) {
  if (!Number.isFinite(codePoint) || codePoint <= 0 || codePoint > 0x10ffff) return fallback;
  return codePoint === 0xa0 ? " " : String.fromCodePoint(codePoint);
}
