import { createServerClient, type CookieOptions } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

const PROTECTED_ROUTES = [
  "/admin-panel",
] as const;

function isProtectedPath(pathname: string) {
  return PROTECTED_ROUTES.some(
    (route) => pathname === route || pathname.startsWith(`${route}/`),
  );
}

const CHAPTER_PATH = /^\/library\/([^/]+)\/([^/]+)\/?$/;
const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// The site-wide loading screen starts streaming before the chapter page runs,
// so notFound() there can only send 200 + noindex. Checking here first lets a
// missing chapter return a real 404. If the database fails, the page handles it.
async function isMissingChapter(request: NextRequest, storyId: string, orderIndex: string) {
  if (!UUID_PATTERN.test(storyId) || !/^\d{1,6}$/.test(orderIndex)) return true;

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        get(name: string) {
          return request.cookies.get(name)?.value;
        },
        // The page refreshes the session cookies itself.
        set() {},
        remove() {},
      },
    },
  );

  // RLS decides what this visitor may see, so an author still reaches their own draft.
  const { data, error } = await supabase
    .from("chapters")
    .select("id")
    .eq("story_id", storyId)
    .eq("order_index", Number(orderIndex))
    .limit(1)
    .maybeSingle();

  return !error && !data;
}

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  const chapterMatch = pathname.match(CHAPTER_PATH);
  if (chapterMatch) {
    const [, storyId, orderIndex] = chapterMatch;
    if (await isMissingChapter(request, storyId, orderIndex)) {
      const url = request.nextUrl.clone();
      url.pathname = "/_missing-chapter";
      url.search = "";
      return NextResponse.rewrite(url);
    }
    return NextResponse.next();
  }

  if (pathname === "/news") {
    const articleId = request.nextUrl.searchParams.get("article");

    if (articleId) {
      const url = request.nextUrl.clone();
      url.pathname = `/news/${articleId}`;
      url.search = "";
      return NextResponse.redirect(url, 308);
    }
  }

  if (!isProtectedPath(pathname)) {
    return NextResponse.next();
  }

  let response = NextResponse.next({
    request: {
      headers: request.headers,
    },
  });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        get(name: string) {
          return request.cookies.get(name)?.value;
        },
        set(name: string, value: string, options: CookieOptions) {
          request.cookies.set({
            name,
            value,
            ...options,
          });
          response = NextResponse.next({
            request: {
              headers: request.headers,
            },
          });
          response.cookies.set({
            name,
            value,
            ...options,
          });
        },
        remove(name: string, options: CookieOptions) {
          request.cookies.set({
            name,
            value: "",
            ...options,
          });
          response = NextResponse.next({
            request: {
              headers: request.headers,
            },
          });
          response.cookies.set({
            name,
            value: "",
            ...options,
          });
        },
      },
    },
  );

  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    const url = request.nextUrl.clone();
    url.pathname = "/";
    return NextResponse.redirect(url);
  }

  return response;
}

export const config = {
  matcher: [
    "/news",
    "/library/:storyId/:orderIndex",
    "/admin-panel/:path*",
  ],
};
