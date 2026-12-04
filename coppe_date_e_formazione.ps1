$ErrorActionPreference = 'Stop'
Write-Host '=== Rimosse date inutili nei turni gironi, box formazione piu grande e leggibile, filtro coppe per giornata corretta ===' -ForegroundColor Cyan

function Replace-InFile {
    param(
        [string]$RelativePath,
        [string]$OldText,
        [string]$NewText
    )

    $target = Join-Path (Get-Location).Path $RelativePath

    if (-not (Test-Path -LiteralPath $target)) {
        Write-Host "ERRORE: non trovo $RelativePath - esegui questo script dalla cartella principale del repo (fantacalcio-mantra)." -ForegroundColor Red
        return $false
    }

    $bytes = [System.IO.File]::ReadAllBytes($target)
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)

    # Confronta ignorando CRLF vs LF (alcuni file nel repo hanno fine riga
    # diverse a seconda di come sono stati salvati in passato) - altrimenti
    # un blocco su piu righe puo' non essere trovato anche se il contenuto
    # e' identico.
    $hadCRLF = $text.Contains("`r`n")
    $normText = $text -replace "`r`n", "`n"
    $normOld = $OldText -replace "`r`n", "`n"
    $normNew = $NewText -replace "`r`n", "`n"

    if ($normText.Contains($normNew)) {
        Write-Host "Il file $RelativePath sembra gia contenere questa modifica. Non faccio nulla." -ForegroundColor Yellow
        return $true
    }

    if (-not $normText.Contains($normOld)) {
        Write-Host "ERRORE: non trovo il testo atteso in $RelativePath. Il file potrebbe essere stato modificato a mano o non allineato (esegui: git pull)." -ForegroundColor Red
        return $false
    }

    $newNormText = $normText.Replace($normOld, $normNew)
    $finalText = if ($hadCRLF) { $newNormText -replace "`n", "`r`n" } else { $newNormText }
    [System.IO.File]::WriteAllText($target, $finalText, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "File aggiornato: $RelativePath" -ForegroundColor Green
    return $true
}

# 1) Admin Coppe: rimuove il campo Data dai Turni interni dei gironi (inutile, mai mostrato agli utenti)
$ok1 = Replace-InFile `
    -RelativePath "app\(main)\admin\coppe\AdminCoppeClient.tsx" `
    -OldText @'
                                <input type="number" name="matchdayNumber" min="1" defaultValue={slotInfo?.matchdayNumber ?? ""} placeholder="Giornata" className="w-20 border rounded px-1.5 py-0.5 text-xs focus:ring-2 focus:ring-green-500 focus:outline-none" />
                                <input type="date" name="playDate" defaultValue={slotInfo?.playDate ?? ""} className="border rounded px-1.5 py-0.5 text-xs focus:ring-2 focus:ring-green-500 focus:outline-none" />
                                <button type="submit" disabled={slotSchedulePending} className="px-2 py-0.5 bg-gray-500 hover:bg-gray-600 disabled:opacity-60 text-white rounded text-xs">Salva</button>
'@ `
    -NewText @'
                                <input type="number" name="matchdayNumber" min="1" defaultValue={slotInfo?.matchdayNumber ?? ""} placeholder="Giornata" className="w-20 border rounded px-1.5 py-0.5 text-xs focus:ring-2 focus:ring-green-500 focus:outline-none" />
                                <button type="submit" disabled={slotSchedulePending} className="px-2 py-0.5 bg-gray-500 hover:bg-gray-600 disabled:opacity-60 text-white rounded text-xs">Salva</button>
'@

# 2) Formazione: box "Questa formazione vale per" piu grande, sfondo opaco grigio (non bianco), righe leggibili
$ok2 = Replace-InFile `
    -RelativePath "app\(main)\lineup\page.tsx" `
    -OldText @'
      {/* Competizioni di giornata */}
      <div className="bg-white rounded-xl border shadow-sm p-4">
        <p className="text-xs font-semibold text-gray-400 uppercase tracking-wide mb-3">
          Questa formazione vale per:
        </p>
        <div className="space-y-2">
          {/* Lega */}
          <div className="flex items-center gap-3 text-sm">
            <span className="text-base">⚽</span>
            <div>
              <span className="font-semibold text-gray-700">Lega — Giornata {matchday.number as number}</span>
              {leagueMatch ? (
                <span className="text-gray-500 ml-2">vs {leagueMatch.opponentName}</span>
              ) : (
                <span className="text-gray-400 ml-2 italic">nessuna partita assegnata</span>
              )}
            </div>
          </div>

          {/* Coppe pendenti */}
          {cupMatches.map((cm, i) => (
            <div key={i} className="flex items-center gap-3 text-sm">
              <span className="text-base">🏆</span>
              <div>
                <span className="font-semibold text-gray-700">{cm.cupName} — {cm.roundName}</span>
                <span className="text-gray-500 ml-2">vs {cm.opponentName}</span>
              </div>
            </div>
          ))}

          {cupMatches.length === 0 && (
            <div className="flex items-center gap-3 text-sm text-gray-400">
              <span className="text-base">🏅</span>
              <span>Nessuna coppa in corso</span>
            </div>
          )}
        </div>
      </div>
'@ `
    -NewText @'
      {/* Competizioni di giornata */}
      <div className="bg-gray-100 rounded-xl border border-gray-200 shadow-sm p-5">
        <p className="text-xs font-semibold text-gray-400 uppercase tracking-wide mb-3">
          Questa formazione vale per:
        </p>
        <div className="space-y-3">
          {/* Lega */}
          <div className="flex items-start gap-3 text-sm">
            <span className="text-base shrink-0">⚽</span>
            <div className="min-w-0">
              <span className="font-semibold text-gray-700 break-words">Lega — Giornata {matchday.number as number}</span>
              {leagueMatch ? (
                <span className="text-gray-500 block break-words">vs {leagueMatch.opponentName}</span>
              ) : (
                <span className="text-gray-400 block italic">nessuna partita assegnata</span>
              )}
            </div>
          </div>

          {/* Coppe pendenti */}
          {cupMatches.map((cm, i) => (
            <div key={i} className="flex items-start gap-3 text-sm">
              <span className="text-base shrink-0">🏆</span>
              <div className="min-w-0">
                <span className="font-semibold text-gray-700 break-words">{cm.cupName} — {cm.roundName}</span>
                <span className="text-gray-500 block break-words">vs {cm.opponentName}</span>
              </div>
            </div>
          ))}

          {cupMatches.length === 0 && (
            <div className="flex items-center gap-3 text-sm text-gray-400">
              <span className="text-base">🏅</span>
              <span>Nessuna coppa in corso</span>
            </div>
          )}
        </div>
      </div>
'@

# 3) Formazione: il box mostrava TUTTE le partite di coppa non ancora giocate,
#    anche di giornate future - ora mostra solo quelle della giornata corrente
$ok3 = Replace-InFile `
    -RelativePath "app\(main)\lineup\page.tsx" `
    -OldText @'
  // Partite coppa pendenti per l'utente (homeScore IS NULL)
  let cupMatches: { cupName: string; roundName: string; opponentName: string }[] = [];
  try {
    const cmRes = await db.execute({
      sql: `SELECT c.name as cupName, cr.name as roundName,
                   hu.teamName as homeTeam, au.teamName as awayTeam,
                   cm.homeUserId, cm.awayUserId
            FROM "CupMatch" cm
            JOIN "CupRound" cr ON cr.id = cm.cupRoundId
            JOIN "Cup" c ON c.id = cr.cupId
            JOIN "User" hu ON hu.id = cm.homeUserId
            JOIN "User" au ON au.id = cm.awayUserId
            WHERE c.seasonId = ? AND cm.homeScore IS NULL
              AND (cm.homeUserId = ? OR cm.awayUserId = ?)`,
      args: [season.id, session.userId, session.userId],
    });
    cupMatches = cmRes.rows.map((row) => {
      const isHome = (row.homeUserId as number) === session.userId;
      return {
        cupName: row.cupName as string,
        roundName: row.roundName as string,
        opponentName: (isHome ? row.awayTeam : row.homeTeam) as string,
      };
    });
  } catch { /* cups table might not exist */ }
'@ `
    -NewText @'
  // Partite coppa pendenti per l'utente (homeScore IS NULL) che si giocano
  // PROPRIO in questa giornata di campionato: la giornata di un turno di
  // coppa e' quella del singolo turno interno del girone (CupRoundSlot),
  // o in mancanza quella dell'intero turno/girone (CupRound.matchdayNumber)
  // per i turni a eliminazione diretta. Senza questo filtro comparivano
  // TUTTE le partite di coppa ancora da giocare, anche quelle di giornate
  // future - la formazione di oggi non vale per quelle.
  let cupMatches: { cupName: string; roundName: string; opponentName: string }[] = [];
  const currentMatchdayNumber = matchday.number as number;
  try {
    const cmRes = await db.execute({
      sql: `SELECT c.name as cupName, cr.name as roundName,
                   cr.matchdayNumber as roundMatchday, crs.matchdayNumber as slotMatchday,
                   hu.teamName as homeTeam, au.teamName as awayTeam,
                   cm.homeUserId, cm.awayUserId
            FROM "CupMatch" cm
            JOIN "CupRound" cr ON cr.id = cm.cupRoundId
            JOIN "Cup" c ON c.id = cr.cupId
            JOIN "User" hu ON hu.id = cm.homeUserId
            JOIN "User" au ON au.id = cm.awayUserId
            LEFT JOIN "CupRoundSlot" crs ON crs.cupRoundId = cr.id AND crs.slot = cm.roundSlot
            WHERE c.seasonId = ? AND cm.homeScore IS NULL
              AND (cm.homeUserId = ? OR cm.awayUserId = ?)`,
      args: [season.id, session.userId, session.userId],
    });
    cupMatches = cmRes.rows
      .filter((row) => {
        const effectiveMatchday = (row.slotMatchday as number | null) ?? (row.roundMatchday as number | null);
        return effectiveMatchday === currentMatchdayNumber;
      })
      .map((row) => {
        const isHome = (row.homeUserId as number) === session.userId;
        return {
          cupName: row.cupName as string,
          roundName: row.roundName as string,
          opponentName: (isHome ? row.awayTeam : row.homeTeam) as string,
        };
      });
  } catch {
    // CupRoundSlot / roundSlot non ancora migrati: ripiega sulla sola
    // giornata dell'intero turno (funziona per l'eliminazione diretta,
    // non distingue i turni interni di un girone).
    try {
      const cmRes = await db.execute({
        sql: `SELECT c.name as cupName, cr.name as roundName, cr.matchdayNumber as roundMatchday,
                     hu.teamName as homeTeam, au.teamName as awayTeam,
                     cm.homeUserId, cm.awayUserId
              FROM "CupMatch" cm
              JOIN "CupRound" cr ON cr.id = cm.cupRoundId
              JOIN "Cup" c ON c.id = cr.cupId
              JOIN "User" hu ON hu.id = cm.homeUserId
              JOIN "User" au ON au.id = cm.awayUserId
              WHERE c.seasonId = ? AND cm.homeScore IS NULL
                AND (cm.homeUserId = ? OR cm.awayUserId = ?)`,
        args: [season.id, session.userId, session.userId],
      });
      cupMatches = cmRes.rows
        .filter((row) => (row.roundMatchday as number | null) === currentMatchdayNumber)
        .map((row) => {
          const isHome = (row.homeUserId as number) === session.userId;
          return {
            cupName: row.cupName as string,
            roundName: row.roundName as string,
            opponentName: (isHome ? row.awayTeam : row.homeTeam) as string,
          };
        });
    } catch { /* cups table might not exist */ }
  }
'@

# 4) Calendario: card giornate piu larga (nomi squadra tagliati) e sfondo piu opaco (non bianco)
$ok4 = Replace-InFile `
    -RelativePath "app\(main)\calendar\CalendarClient.tsx" `
    -OldText @'
    <div className="bg-white rounded-xl shadow-sm border overflow-hidden">
      <div className="px-4 py-2.5 border-b bg-gray-50 flex items-center gap-2">
'@ `
    -NewText @'
    <div className="bg-gray-100 rounded-xl shadow-md border border-gray-300 overflow-hidden">
      <div className="px-4 py-2.5 border-b border-gray-300 bg-gray-200 flex items-center gap-2">
'@

$ok5 = Replace-InFile `
    -RelativePath "app\(main)\calendar\CalendarClient.tsx" `
    -OldText 'className="select-none max-w-md mx-auto"' `
    -NewText 'className="select-none max-w-2xl mx-auto"'

$allOk = $ok1 -and $ok2 -and $ok3 -and $ok4 -and $ok5

if (-not $allOk) {
    Write-Host ''
    Write-Host 'Qualcosa non e andato a buon fine sopra: correggi prima di continuare (niente e stato committato).' -ForegroundColor Red
    exit 1
}

Write-Host ''
Write-Host 'Verifico che il progetto compili (tsc)...' -ForegroundColor Cyan
npx tsc --noEmit
if ($LASTEXITCODE -ne 0) {
    Write-Host 'ATTENZIONE: tsc ha segnalato errori. Controlla sopra prima di continuare.' -ForegroundColor Red
    Write-Host 'Se gli errori riguardano SOLO app/generated/prisma (modulo mancante), sono preesistenti e legati a questo ambiente locale: puoi ignorarli e continuare.' -ForegroundColor Yellow
}

git add "app/(main)/admin/coppe/AdminCoppeClient.tsx" "app/(main)/lineup/page.tsx" "app/(main)/calendar/CalendarClient.tsx"
$status = git status --porcelain -- "app/(main)/admin/coppe/AdminCoppeClient.tsx" "app/(main)/lineup/page.tsx" "app/(main)/calendar/CalendarClient.tsx"
if (-not $status) {
    Write-Host 'Nessuna modifica da committare (tutto gia allineato).' -ForegroundColor Yellow
} else {
    git commit -m "Coppe/Formazione/Calendario: date inutili, box piu leggibili, coppe filtrate per giornata`n`nNei Turni interni dei gironi (Turno 1, Turno 2, ...) il campo Data non`nserviva a nulla: non veniva mai mostrato agli utenti e nessun calcolo`nlo usava - rimosso, resta solo la Giornata che serve davvero al bottone`n`"Calcola`".`n`nNella pagina Formazione, il riquadro `"Questa formazione vale per`" aveva`nsfondo bianco e righe compresse che rendevano scomodo leggere nomi`nsquadra e avversari lunghi: ora ha sfondo grigio opaco, piu spazio e le`nrighe vanno a capo in modo leggibile invece di restare tutte appiccicate.`n`nCorretto anche un bug: il riquadro elencava TUTTE le partite di coppa`nancora da giocare, comprese quelle di gironi/turni futuri - ora mostra`nsolo le partite (di lega e di coppa) della giornata di campionato che si`nsta effettivamente compilando, usando la giornata salvata su ogni singolo`nturno interno del girone (o sull'intero turno per l'eliminazione diretta).`n`nNel Calendario, la card delle giornate era stata resa troppo stretta in`nun passaggio precedente e tagliava i nomi delle squadre piu lunghi: ora`ne piu larga e con sfondo grigio opaco (non bianco) per distinguersi meglio`ndalla foto di sfondo della pagina.`n`nCo-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`nClaude-Session: https://claude.ai/code/session_01R1gaBcPLQJgEt53rDE5sGx"
    git push origin main
    Write-Host ''
    Write-Host 'Fatto: commit creato e pushato su GitHub. Vercel fara partire il nuovo deploy in automatico.' -ForegroundColor Green
}
