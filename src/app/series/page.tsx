import Link from "next/link";
import { createClient, hasSupabaseServerEnv } from "@/utils/supabase/server";

// העמוד עונה על שתי שאלות: מתי עולה הפרק בישראל, ואיפה מדברים עליו.
// הדיון עצמו קורה רק בפורום. קישור לאשכול מופיע רק אחרי שאשכול הפרק נפתח.
// מוצאים את אשכול הפרק לפי הכותרת שלו בפורום הסדרה: היא צריכה להתחיל ב"פרק N".

const FORUM_SLUG = "hbo-series";

// תאריכים בישראל. השידור של יום ראשון בערב בארה"ב יוצא אצלנו ביום שני.
// שעות לא מפרסמים עד שמאמתים אותן מול HBO Max בישראל ביום העלייה.
const EPISODES: { number: number; date: string; note?: string }[] = [
  { number: 1, date: "2026-12-25", note: "בכורה" },
  { number: 2, date: "2026-12-25", note: "בכורה" },
  { number: 3, date: "2027-01-04" },
  { number: 4, date: "2027-01-11" },
  { number: 5, date: "2027-01-18" },
  { number: 6, date: "2027-01-25" },
  { number: 7, date: "2027-02-01" },
  { number: 8, date: "2027-02-08", note: "פרק הסיום" },
];

function formatIsraeliDate(isoDate: string) {
  return new Date(`${isoDate}T12:00:00Z`).toLocaleDateString("he-IL", {
    weekday: "long",
    day: "numeric",
    month: "long",
    year: "numeric",
    timeZone: "Asia/Jerusalem",
  });
}

async function getEpisodeThreads(): Promise<Map<number, string>> {
  const links = new Map<number, string>();
  if (!hasSupabaseServerEnv()) return links;

  try {
    const supabase = await createClient();
    const { data: forum } = await supabase.from("forums").select("id").eq("slug", FORUM_SLUG).maybeSingle();
    if (!forum) return links;

    const { data: threads } = await supabase
      .from("threads")
      .select("id, title, created_at")
      .eq("forum_id", forum.id)
      .order("created_at", { ascending: true });

    for (const thread of threads || []) {
      const match = /^\s*פרק\s*(\d+)/.exec(thread.title || "");
      if (!match) continue;
      const episode = Number(match[1]);
      // אם נפתחו שני אשכולות לאותו פרק, הראשון נשאר.
      if (!links.has(episode)) links.set(episode, `/forums/${FORUM_SLUG}/${thread.id}`);
    }
  } catch {
    // בלי בסיס נתונים העמוד עדיין מציג את לוח התאריכים.
  }

  return links;
}

export default async function SeriesPage() {
  const threadLinks = await getEpisodeThreads();

  return (
    <main dir="rtl" className="min-h-screen bg-[#060608] text-white px-4 py-16 md:py-24">
      <div className="max-w-3xl mx-auto">
        <header className="text-center mb-12">
          <h1 className="font-cinzel text-3xl md:text-5xl font-black text-amber-300 mb-4">
            סדרת הארי פוטר של HBO
          </h1>
          <p className="font-crimson text-lg md:text-xl text-white/60 leading-relaxed">
            מתי עולה כל פרק בישראל, ואיפה מדברים עליו. הדיון על כל פרק נפתח בפורום ביום שהוא עולה.
          </p>
        </header>

        <ol className="space-y-3 mb-12">
          {EPISODES.map((episode) => {
            const href = threadLinks.get(episode.number);
            return (
              <li
                key={episode.number}
                className="flex items-center justify-between gap-4 rounded-2xl border border-white/10 bg-white/[0.02] px-5 py-4"
              >
                <div>
                  <p className="font-cinzel font-black text-white">
                    פרק {episode.number}
                    {episode.note && <span className="text-amber-400/80 font-crimson font-normal text-sm mr-2">{episode.note}</span>}
                  </p>
                  <p className="font-crimson text-white/50 text-sm">{formatIsraeliDate(episode.date)}</p>
                </div>
                {href ? (
                  <Link href={href} className="shrink-0 font-cinzel text-sm text-amber-400 hover:text-amber-300 underline underline-offset-4">
                    לדיון על הפרק
                  </Link>
                ) : (
                  <span className="shrink-0 font-crimson text-sm text-white/30">הדיון ייפתח ביום העלייה</span>
                )}
              </li>
            );
          })}
        </ol>

        <section className="rounded-2xl border border-amber-500/20 bg-amber-950/20 p-6 mb-10" aria-labelledby="series-rules-title">
          <h2 id="series-rules-title" className="font-cinzel text-xl text-amber-300 mb-3">כללי ספוילרים</h2>
          <ul className="font-crimson text-white/70 space-y-2 list-disc pr-5">
            <li>בלי ספוילרים בכותרות. אף פעם.</li>
            <li>בשבוע הראשון אחרי שפרק עולה, מדברים עליו רק באשכול שלו.</li>
            <li>באשכול של פרק מדברים רק עד הפרק הזה, כדי שמי שראה רק עד אותו פרק יוכל להיכנס בבטחה.</li>
          </ul>
        </section>

        <p className="text-center font-crimson text-white/50">
          כל הדיונים על הסדרה נמצאים ב
          <Link href={`/forums/${FORUM_SLUG}`} className="text-amber-400 hover:text-amber-300 underline underline-offset-4 mx-1">
            פורום הסדרה של HBO
          </Link>
          .
        </p>
      </div>
    </main>
  );
}
