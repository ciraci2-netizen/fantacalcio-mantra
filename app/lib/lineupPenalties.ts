import type { Client } from "@libsql/client/http";

/**
 * Penalita in classifica per formazione non consegnata.
 *
 * Regola: chi non consegna gioca con la formazione d'ufficio (vedi
 * app/lib/missingLineups.ts) e la partita si calcola normalmente; in piu
 * perde punti in classifica:
 *   - 1a mancata consegna della stagione: -1
 *   - 2a: -2
 *   - 3a e tutte le successive: -3
 *
 * La penalita e' automatica dalla giornata indicata in
 * LINEUP_PENALTY_START (G12 nella stagione 2026-27, G1 nelle altre).
 * L'admin puo comunque cambiarla per una singola giornata
 * (colonna Matchday.lineupPenalty: 1 = si, 0 = no, NULL = regola automatica).
 * Le giornate in cui la penalita non si applica non contano nemmeno per la
 * progressione (-1, -2, -3).
 *
 * La penalita scatta solo quando la giornata e' stata calcolata (almeno una
 * partita con punti), come i punti della classifica.
 */

export const MAX_LINEUP_PENALTY = 3;

/**
 * Prima giornata in cui la penalita scatta da sola, per nome stagione.
 * Le stagioni non elencate partono dalla G1.
 */
export const LINEUP_PENALTY_START: Record<string, number> = { "2026-27": 12 };

export function penaltyStartFor(seasonName: string | null | undefined): number {
  return (seasonName && LINEUP_PENALTY_START[seasonName]) || 1;
}

/** Espressione SQL: la penalita vale per la giornata md (regola automatica o scelta admin). */
const PENALTY_ACTIVE_SQL = `COALESCE(md.lineupPenalty, CASE WHEN md.number >= ? THEN 1 ELSE 0 END) = 1`;

export function penaltyForNth(n: number): number {
  return Math.min(Math.max(n, 1), MAX_LINEUP_PENALTY);
}

export type LineupPenaltyDetail = { matchdayId: number; matchdayNumber: number; nth: number; penalty: number };
export type UserLineupPenalty = { count: number; points: number; details: LineupPenaltyDetail[] };

/**
 * Crea la colonna Matchday.lineupPenalty se manca (NULL = regola automatica).
 */
export async function ensureLineupPenaltyColumn(db: Client): Promise<void> {
  try {
    await db.execute(`ALTER TABLE "Matchday" ADD COLUMN "lineupPenalty" INTEGER`);
  } catch { /* gia presente */ }
}

async function getSeasonName(db: Client, seasonId: number): Promise<string | null> {
  try {
    const res = await db.execute({ sql: `SELECT name FROM "Season" WHERE id = ?`, args: [seasonId] });
    return (res.rows[0]?.name as string | undefined) ?? null;
  } catch {
    return null;
  }
}

/**
 * Penalita per squadra nella stagione. Se la colonna non esiste ancora
 * (migrazione non fatta) non applica nessuna penalita.
 */
export async function getLineupPenalties(db: Client, seasonId: number): Promise<Map<number, UserLineupPenalty>> {
  const result = new Map<number, UserLineupPenalty>();
  const start = penaltyStartFor(await getSeasonName(db, seasonId));
  const query = (activeSql: string) => `SELECT l.userId, md.id as matchdayId, md.number as matchdayNumber
            FROM "Lineup" l
            JOIN "Matchday" md ON md.id = l.matchdayId
            WHERE md.seasonId = ?
              AND l.isAutomatic = 1
              AND ${activeSql}
              AND EXISTS (SELECT 1 FROM "Match" m WHERE m.matchdayId = md.id AND m.homePoints IS NOT NULL)
            ORDER BY l.userId ASC, md.number ASC`;
  let rows;
  try {
    rows = (await db.execute({ sql: query(PENALTY_ACTIVE_SQL), args: [seasonId, start] })).rows;
  } catch {
    // Colonna lineupPenalty non ancora creata: vale solo la regola automatica
    try {
      rows = (await db.execute({ sql: query(`md.number >= ?`), args: [seasonId, start] })).rows;
    } catch {
      return result; // colonna isAutomatic non ancora presente
    }
  }

  for (const r of rows) {
    const userId = r.userId as number;
    const entry = result.get(userId) ?? { count: 0, points: 0, details: [] };
    entry.count += 1;
    const penalty = penaltyForNth(entry.count);
    entry.points += penalty;
    entry.details.push({
      matchdayId: r.matchdayId as number,
      matchdayNumber: r.matchdayNumber as number,
      nth: entry.count,
      penalty,
    });
    result.set(userId, entry);
  }
  return result;
}

/** Penalita in classifica che la squadra prende in una certa giornata (0 se nessuna). */
export function penaltyForMatchday(
  penalties: Map<number, UserLineupPenalty>,
  userId: number,
  matchdayId: number
): LineupPenaltyDetail | null {
  return penalties.get(userId)?.details.find((d) => d.matchdayId === matchdayId) ?? null;
}

/** Stato della penalita per una giornata: true se si applica (regola automatica o scelta admin). */
export async function isLineupPenaltyActive(db: Client, matchdayId: number): Promise<boolean | null> {
  try {
    const res = await db.execute({
      sql: `SELECT md.lineupPenalty, md.number, s.name as seasonName
            FROM "Matchday" md LEFT JOIN "Season" s ON s.id = md.seasonId
            WHERE md.id = ?`,
      args: [matchdayId],
    });
    const row = res.rows[0];
    if (!row) return null;
    const v = row.lineupPenalty;
    if (v !== null && v !== undefined) return Number(v) === 1;
    return (row.number as number) >= penaltyStartFor(row.seasonName as string | null);
  } catch {
    // Colonna lineupPenalty non ancora creata: solo regola automatica
    try {
      const res = await db.execute({
        sql: `SELECT md.number, s.name as seasonName
              FROM "Matchday" md LEFT JOIN "Season" s ON s.id = md.seasonId
              WHERE md.id = ?`,
        args: [matchdayId],
      });
      const row = res.rows[0];
      if (!row) return null;
      return (row.number as number) >= penaltyStartFor(row.seasonName as string | null);
    } catch {
      return null;
    }
  }
}
