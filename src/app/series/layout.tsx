import type { Metadata } from "next";
import { withCanonical } from "@/lib/seo";

export const metadata: Metadata = withCanonical({
  title: "סדרת הארי פוטר של HBO: מתי עולה כל פרק ואיפה מדברים עליו",
  description: "לוח הפרקים של סדרת הארי פוטר של HBO בתאריכים של ישראל, וקישור לדיון על כל פרק בפורום של LUMOS IL. בלי ספוילרים בכותרות.",
  keywords: ["סדרת הארי פוטר", "הארי פוטר HBO", "אבן החכמים סדרה", "מתי עולה פרק", "LUMOS IL"],
  openGraph: {
    title: "סדרת הארי פוטר של HBO | LUMOS IL",
    description: "מתי עולה כל פרק בישראל, ואיפה מדברים עליו בלי ספוילרים.",
    url: "https://lumos-il.co.il/series",
    siteName: "LUMOS IL",
    locale: "he_IL",
    type: "website",
    images: [{ url: "/opengraph-image", width: 1200, height: 630, alt: "סדרת הארי פוטר של HBO ב-LUMOS IL" }],
  },
}, "/series");

export default function SeriesLayout({ children }: { children: React.ReactNode }) {
  return children;
}
