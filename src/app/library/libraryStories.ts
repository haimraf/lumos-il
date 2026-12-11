// טיפוסים ופונקציית עזר משותפים לשרת ולדפדפן (בלי "use client", כדי שאפשר יהיה להריץ אותם גם בשרת).

export type StoryAuthor = {
    full_name: string | null;
    avatar_url: string | null;
    is_ghost: boolean | null;
};

export type Story = {
    id: string;
    title: string;
    description: string | null;
    rating: string | null;
    views_count: number | null;
    cover_url: string | null;
    house_theme: string;
    created_at: string;
    author_id: string;
    profiles: StoryAuthor | null;
};

export type StoryRow = Omit<Story, "profiles"> & {
    profiles: StoryAuthor | StoryAuthor[] | null;
};

export function normalizeStoryAuthor(author: StoryRow["profiles"]): StoryAuthor | null {
    if (Array.isArray(author)) {
        return author[0] ?? null;
    }

    return author;
}
