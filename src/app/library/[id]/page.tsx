import { createClient, hasSupabaseServerEnv } from "@/utils/supabase/server";
import StoryClient from "./StoryClient";

// רק השדות שהעמוד מציג. לא שולחים לדפדפן את כל שורת הפרופיל של הכותב.
async function getInitialStory(id: string) {
  if (!hasSupabaseServerEnv()) return { story: null, chapters: null };

  try {
    const supabase = await createClient();
    const { data: story, error } = await supabase
      .from("stories")
      .select("id, title, description, cover_url, rating, house_theme, views_count, author_id, profiles:author_id(full_name, avatar_url, house, role)")
      .eq("id", id)
      .maybeSingle();

    if (error || !story) return { story: null, chapters: null };

    const { data: chapters } = await supabase
      .from("chapters")
      .select("id, order_index, title")
      .eq("story_id", id)
      .order("order_index");

    return { story, chapters: chapters || [] };
  } catch {
    return { story: null, chapters: null };
  }
}

export default async function StoryPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const { story, chapters } = await getInitialStory(id);
  return <StoryClient initialStory={story} initialChapters={chapters} />;
}
