"use server";

import { revalidatePath } from "next/cache";
import { getDb } from "@/app/lib/db";
import { getSession } from "@/app/lib/session";
import { ensureLineupPenaltyColumn } from "@/app/lib/lineupPenalties";

/**
 * Admin: attiva o disattiva, per una giornata, la penalita in classifica
 * per formazione non consegnata (-1 / -2 / -3, vedi app/lib/lineupPenalties.ts).
 * La classifica si legge al volo, quindi non serve ricalcolare la giornata.
 */
export async function setLineupPenalty(formData: FormData): Promise<void> {
  const session = await getSession();
  if (!session?.isAdmin) return;

  const matchdayId = parseInt(formData.get("matchdayId") as string);
  const active = formData.get("active") === "1" ? 1 : 0;
  if (!matchdayId) return;

  const db = getDb();
  await ensureLineupPenaltyColumn(db);
  await db.execute({
    sql: `UPDATE "Matchday" SET lineupPenalty = ? WHERE id = ?`,
    args: [active, matchdayId],
  });

  revalidatePath("/standings");
  revalidatePath("/public/standings");
  revalidatePath("/dashboard");
  revalidatePath("/calendar", "layout");
  revalidatePath("/admin/votes");
}
