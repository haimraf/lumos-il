type MemberEmailRow = { user_id: string; email: string | null };

type RpcClient = {
  rpc: (fn: "admin_list_member_emails") => PromiseLike<{ data: unknown; error: { message: string } | null }>;
};

/**
 * Member emails for staff screens. They live only in auth.users; the database
 * function refuses anyone who is not staff.
 */
export async function fetchMemberEmails(supabase: RpcClient) {
  const emails = new Map<string, string>();
  const { data, error } = await supabase.rpc("admin_list_member_emails");
  if (error) return { emails, error };

  ((data as MemberEmailRow[] | null) || []).forEach((row) => {
    if (row.user_id && row.email) emails.set(row.user_id, row.email);
  });
  return { emails, error: null };
}

export function withMemberEmails<T extends { id?: string | null; email?: string | null }>(
  rows: T[],
  emails: Map<string, string>,
) {
  return rows.map((row) => ({
    ...row,
    email: (row.id && emails.get(row.id)) || row.email || null,
  }));
}
