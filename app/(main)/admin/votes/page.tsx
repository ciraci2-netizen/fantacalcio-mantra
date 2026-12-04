import { getSession } from "@/app/lib/session";
import { redirect } from "next/navigation";
import { getDb } from "@/app/lib/db";
import VotesAdminClient from "./VotesAdminClient";
import MatchdayFlow, { type FlowOpenMatchday, type FlowReviewMatchday } from "./MatchdayFlow";
import { ensureLineupPenaltyColumn, getLineupPenalties, isLineupPenaltyActive, penaltyForMatchday } from "@/app/lib/lineupPenalties";

export default async function AdminVotesPage() {
  const session = await getSession();
  if (!session?.isAdmin) redirect("/");

  const db = getDb();

  const seasonRes = await db.execute(
    `SELECT id, name, currentMatchday FROM "Season" WHERE isActive = 1 LIMIT 1`
  );
  const season = seasonRes.rows[0] ?? null;

  if (!season) {
    return (
      <div className="text-center py-12 text-gray-500">
        Nessuna stagione attiva. Crea prima una stagione.
      </div>
    );
  }

  const matchdaysRes = await db.execute({
    sql: `SELECT id, number, votesImported, isLocked, deadline FROM "Matchday" WHERE seasonId = ? ORDER BY number ASC`,
    args: [season.id],
  });

  const currentMd = matchdaysRes.rows.find(
    (m) => m.number === season.currentMatchday
  ) ?? null;

  // Lineup submission status for the current matchday
  const usersRes = await db.execute(`SELECT id, teamName FROM "User" WHERE isParticipant = 1 ORDER BY teamName ASC`);
  let lineupSubmissions: { userId: number; teamName: string; submitted: boolean; score: number | null }[] = [];

  if (currentMd) {
    try {
      const lineupsRes = await db.execute({
        sql: `SELECT userId, totalScore, isAutomatic, substitutions FROM "Lineup" WHERE matchdayId = ? AND isSubmitted = 1`,
        args: [currentMd.id],
      });
      const lineupMap = new Map(
        lineupsRes.rows.map((l) => [l.userId as number, {
          score: l.totalScore as number | null,
          isAutomatic: Boolean(l.isAutomatic),
          substitutions: (l.substitutions as number) ?? 0,
        }])
      );
      lineupSubmissions = usersRes.rows.map((u) => ({
        userId: u.id as number,
        teamName: u.teamName as string,
        submitted: lineupMap.has(u.id as number),
        score: lineupMap.get(u.id as number)?.score ?? null,
        isAutomatic: lineupMap.get(u.id as number)?.isAutomatic ?? false,
        substitutions: lineupMap.get(u.id as number)?.substitutions ?? 0,
      }));
    } catch {
      // isAutomatic/substitutions columns not yet migrated — fallback
      const lineupsRes = await db.execute({
        sql: `SELECT userId, totalScore FROM "Lineup" WHERE matchdayId = ? AND isSubmitted = 1`,
        args: [currentMd.id],
      });
      const lineupMap = new Map(
        lineupsRes.rows.map((l) => [l.userId as number, { score: l.totalScore as number | null }])
      );
      lineupSubmissions = usersRes.rows.map((u) => ({
        userId: u.id as number,
        teamName: u.teamName as string,
        submitted: lineupMap.has(u.id as number),
        score: lineupMap.get(u.id as number)?.score ?? null,
        isAutomatic: false,
        substitutions: 0,
      }));
    }
  }

  // Giocatori con stato per la giornata corrente — PlayerStatus potrebbe non esistere
  let playerStatuses: { playerId: number; playerName: string; status: string }[] = [];
  if (currentMd) {
    try {
      const statusRes = await db.execute({
        sql: `SELECT ps.playerId, p.name as playerName, ps.status
              FROM "PlayerStatus" ps
              JOIN "Player" p ON p.id = ps.playerId
              WHERE ps.matchdayId = ?`,
        args: [currentMd.id],
      });
      playerStatuses = statusRes.rows.map((r) => ({
        playerId: r.playerId as number,
        playerName: r.playerName as string,
        status: r.status as string,
      }));
    } catch { /* tabella non ancora creata */ }
  }

  // ── Percorso guidato (MatchdayFlow) ─────────────────────────────────
  // Giornata aperta: quella corrente se non ancora bloccata.
  const openFlow: FlowOpenMatchday | null =
    currentMd && !currentMd.isLocked
      ? {
          id: currentMd.id as number,
          number: currentMd.number as number,
          deadline: (currentMd.deadline as string | null) ?? null,
          submitted: lineupSubmissions.filter((l) => l.submitted).length,
          total: lineupSubmissions.length,
        }
      : null;

  // Giornata da chiudere: l'ultima bloccata della stagione.
  let reviewFlow: FlowReviewMatchday | null = null;
  const lastLocked = [...matchdaysRes.rows].reverse().find((m) => Number(m.isLocked) === 1) ?? null;
  if (lastLocked) {
    try {
      const mdId = lastLocked.id as number;
      const matchesRes = await db.execute({
        sql: `SELECT id, homeUserId, awayUserId, homeScore FROM "Match" WHERE matchdayId = ?`,
        args: [mdId],
      });
      const forfeitById = new Map<number, { home: boolean; away: boolean }>();
      try {
        const fRes = await db.execute({
          sql: `SELECT id, homeForfeit, awayForfeit FROM "Match" WHERE matchdayId = ?`,
          args: [mdId],
        });
        for (const r of fRes.rows) {
          forfeitById.set(r.id as number, { home: Number(r.homeForfeit) === 1, away: Number(r.awayForfeit) === 1 });
        }
      } catch { /* colonne tavolino non ancora presenti */ }

      let autoRows: { userId: number; teamName: string }[] = [];
      try {
        const autoRes = await db.execute({
          sql: `SELECT l.userId, u.teamName FROM "Lineup" l JOIN "User" u ON u.id = l.userId
                WHERE l.matchdayId = ? AND l.isAutomatic = 1 ORDER BY u.teamName ASC`,
          args: [mdId],
        });
        autoRows = autoRes.rows.map((r) => ({ userId: r.userId as number, teamName: r.teamName as string }));
      } catch { /* colonna isAutomatic non ancora presente */ }

      // Penalita in classifica per formazione non consegnata: stato della
      // giornata e penalita che ogni squadra prende (se gia calcolata).
      await ensureLineupPenaltyColumn(db);
      const penaltyActive = (await isLineupPenaltyActive(db, mdId)) ?? true;
      const penalties = await getLineupPenalties(db, season.id as number);

      reviewFlow = {
        id: mdId,
        penaltyActive,
        number: lastLocked.number as number,
        votesImported: Boolean(lastLocked.votesImported),
        matchesTotal: matchesRes.rows.length,
        matchesCalculated: matchesRes.rows.filter((m) => m.homeScore !== null).length,
        notSubmitted: autoRows.map((a) => {
          const match = matchesRes.rows.find((m) => m.homeUserId === a.userId || m.awayUserId === a.userId);
          const f = match ? forfeitById.get(match.id as number) : undefined;
          const isHome = match ? (match.homeUserId as number) === a.userId : false;
          return {
            teamName: a.teamName,
            matchId: match ? (match.id as number) : null,
            forfeit: f ? (isHome ? f.home : f.away) : false,
            penalty: penaltyForMatchday(penalties, a.userId, mdId)?.penalty ?? null,
          };
        }),
      };
    } catch { /* lascia il pannello senza la parte "dopo le partite" */ }
  }

  // Tutti i giocatori (per poter segnare disponibilità)
  const allPlayersRes = await db.execute(
    `SELECT id, name, realTeam, mantraRole FROM "Player" ORDER BY mantraRole ASC, name ASC`
  );

  return (
    <VotesAdminClient
      flowPanel={<MatchdayFlow open={openFlow} review={reviewFlow} />}
      seasonId={season.id as number}
      seasonName={season.name as string}
      currentMatchday={season.currentMatchday as number}
      currentMatchdayId={currentMd ? (currentMd.id as number) : null}
      currentMatchdayTotal={matchdaysRes.rows.length}
      currentMatchdayDeadline={(currentMd?.deadline as string | null) ?? null}
      matchdays={matchdaysRes.rows.map((m) => ({
        id: m.id as number,
        number: m.number as number,
        votesImported: Boolean(m.votesImported),
        isLocked: Boolean(m.isLocked),
        deadline: (m.deadline as string | null) ?? null,
      }))}
      lineupSubmissions={lineupSubmissions}
      playerStatuses={playerStatuses}
      allPlayers={allPlayersRes.rows.map((p) => ({
        id: p.id as number,
        name: p.name as string,
        realTeam: p.realTeam as string,
        mantraRole: p.mantraRole as string,
      }))}
    />
  );
}
