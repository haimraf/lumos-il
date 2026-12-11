import { createClient, hasSupabaseServerEnv } from "@/utils/supabase/server";
import LibraryClient from "./LibraryClient";
import { normalizeStoryAuthor, type Story, type StoryRow } from "./libraryStories";

// אותה שאילתה שהדפדפן מריץ, רק בשרת: כך רשימת הסיפורים והקישורים אליהם נמצאים ב-HTML הראשוני.
async function getInitialStories(): Promise<Story[] | null> {
  if (!hasSupabaseServerEnv()) return null;

  try {
    const supabase = await createClient();
    const { data, error } = await supabase
      .from("stories")
      .select(`
        id,
        title,
        description,
        rating,
        views_count,
        cover_url,
        house_theme,
        created_at,
        author_id,
        profiles!author_id (
          full_name,
          avatar_url,
          is_ghost
        )
      `)
      .eq("is_published", true)
      .order("created_at", { ascending: false });

    if (error) return null;

    return ((data as unknown as StoryRow[] | null) || [])
      .map((story) => ({ ...story, profiles: normalizeStoryAuthor(story.profiles) }))
      .filter((story) => !story.profiles?.is_ghost);
  } catch {
    return null;
  }
}

export default async function LibraryPage() {
  const initialStories = await getInitialStories();
  return <LibraryClient initialStories={initialStories} />;
}
