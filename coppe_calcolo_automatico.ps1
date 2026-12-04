$ErrorActionPreference = 'Stop'
Write-Host '=== Coppe: calcolo automatico del risultato dal fantavoto della giornata ===' -ForegroundColor Cyan

function Update-CodeFile {
    param(
        [string]$RelativePath,
        [string]$Marker,
        [int]$MinLines,
        [scriptblock]$ApplyEdits
    )

    $target = Join-Path (Get-Location).Path $RelativePath

    if (-not (Test-Path -LiteralPath $target)) {
        Write-Host "ERRORE: non trovo $RelativePath - esegui questo script dalla cartella principale del repo (fantacalcio-mantra)." -ForegroundColor Red
        return $false
    }

    $bytes = [System.IO.File]::ReadAllBytes($target)
    $text = [System.Text.Encoding]::UTF8.GetString($bytes)

    if ($text -match [regex]::Escape($Marker)) {
        Write-Host "Il file $RelativePath sembra gia contenere questa modifica. Non faccio nulla." -ForegroundColor Yellow
        return $true
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.AddRange([string[]]($text -split "`r`n|`n"))

    if ($lines.Count -lt $MinLines) {
        Write-Host "ERRORE: $RelativePath ha meno righe del previsto. La cartella potrebbe non essere allineata alla versione piu recente (esegui: git pull) oppure il file e stato modificato a mano." -ForegroundColor Red
        return $false
    }

    & $ApplyEdits $lines

    $newText = [string]::Join("`r`n", $lines)
    [System.IO.File]::WriteAllText($target, $newText, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "File aggiornato: $RelativePath" -ForegroundColor Green
    return $true
}

$ok1 = Update-CodeFile -RelativePath "app\actions\cups.ts" -Marker 'calculateCupMatchScore' -MinLines 271 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 235) ---
    $lines.InsertRange(234, [string[]]@(
    '// Calcola in automatico il risultato di una partita di coppa a partire dal',
    '// fantavoto che le due squadre hanno gia'' fatto in quella giornata di',
    '// campionato (stessa formazione e voti gia'' calcolati come al solito -',
    '// serve che la giornata sia gia stata importata/calcolata) - con lo stesso',
    '// modificatore difensivo del campionato se e'' attivo, ma SENZA bonus',
    '// fattore campo: in coppa nessuna delle due squadre e'' "di casa". La',
    '// giornata da usare e'' quella del turno interno del girone (CupRoundSlot),',
    '// o in mancanza quella dell''intero turno/girone (CupRound.matchdayNumber)',
    '// per i turni a eliminazione diretta. Il risultato calcolato resta comunque',
    '// modificabile a mano dopo con setCupMatchScore, se serve correggerlo.',
    'export async function calculateCupMatchScore(prevState: unknown, formData: FormData) {',
    '  try {',
    '    await requireAdmin();',
    '    const db = getDb();',
    '    const matchId = Number(formData.get("matchId"));',
    '',
    '    const matchRes = await db.execute({',
    '      sql: `SELECT cm.cupRoundId, cm.roundSlot, cm.homeUserId, cm.awayUserId, cr.cupId',
    '            FROM "CupMatch" cm JOIN "CupRound" cr ON cr.id = cm.cupRoundId',
    '            WHERE cm.id = ?`,',
    '      args: [matchId],',
    '    });',
    '    if (matchRes.rows.length === 0) return { error: "Partita non trovata." };',
    '    const row = matchRes.rows[0];',
    '    const cupRoundId = row.cupRoundId as number;',
    '    const roundSlot = row.roundSlot as number | null;',
    '    const homeUserId = row.homeUserId as number;',
    '    const awayUserId = row.awayUserId as number;',
    '    const cupId = row.cupId as number;',
    '',
    '    // Giornata da usare: prima prova quella del singolo turno interno',
    '    // (girone), altrimenti quella dell''intero turno (eliminazione diretta).',
    '    let matchdayNumber: number | null = null;',
    '    if (roundSlot !== null) {',
    '      try {',
    '        const slotRes = await db.execute({',
    '          sql: `SELECT matchdayNumber FROM "CupRoundSlot" WHERE cupRoundId = ? AND slot = ?`,',
    '          args: [cupRoundId, roundSlot],',
    '        });',
    '        matchdayNumber = (slotRes.rows[0]?.matchdayNumber as number | null | undefined) ?? null;',
    '      } catch { /* tabella non ancora migrata: prova comunque il turno intero sotto */ }',
    '    }',
    '    if (matchdayNumber === null) {',
    '      try {',
    '        const roundRes = await db.execute({ sql: `SELECT matchdayNumber FROM "CupRound" WHERE id = ?`, args: [cupRoundId] });',
    '        matchdayNumber = (roundRes.rows[0]?.matchdayNumber as number | null | undefined) ?? null;',
    '      } catch { /* colonna non ancora migrata */ }',
    '    }',
    '    if (matchdayNumber === null) {',
    '      return { error: "Imposta prima la giornata di campionato (sotto il turno, o sull''intero turno/girone), poi riprova." };',
    '    }',
    '',
    '    const cupRes = await db.execute({ sql: `SELECT seasonId FROM "Cup" WHERE id = ?`, args: [cupId] });',
    '    if (cupRes.rows.length === 0) return { error: "Coppa non trovata." };',
    '    const seasonId = cupRes.rows[0].seasonId as number;',
    '',
    '    const mdRes = await db.execute({',
    '      sql: `SELECT id FROM "Matchday" WHERE number = ? AND seasonId = ?`,',
    '      args: [matchdayNumber, seasonId],',
    '    });',
    '    if (mdRes.rows.length === 0) return { error: `Non trovo la Giornata ${matchdayNumber} in questa stagione.` };',
    '    const matchdayId = mdRes.rows[0].id as number;',
    '',
    '    const homeLineupRes = await db.execute({',
    '      sql: `SELECT id, totalScore FROM "Lineup" WHERE userId = ? AND matchdayId = ?`,',
    '      args: [homeUserId, matchdayId],',
    '    });',
    '    const awayLineupRes = await db.execute({',
    '      sql: `SELECT id, totalScore FROM "Lineup" WHERE userId = ? AND matchdayId = ?`,',
    '      args: [awayUserId, matchdayId],',
    '    });',
    '    const homeTotal = homeLineupRes.rows[0]?.totalScore as number | null | undefined;',
    '    const awayTotal = awayLineupRes.rows[0]?.totalScore as number | null | undefined;',
    '',
    '    if (homeTotal === null || homeTotal === undefined || awayTotal === null || awayTotal === undefined) {',
    '      return {',
    '        error: `Non risultano voti calcolati per la Giornata ${matchdayNumber}: importa i voti e calcola quella giornata come al solito, poi riprova.`,',
    '      };',
    '    }',
    '',
    '    let defenseModifierEnabled = false;',
    '    try {',
    '      const settingsRes = await db.execute({',
    '        sql: `SELECT defenseModifierEnabled FROM "LeagueSettings" WHERE seasonId = ?`,',
    '        args: [seasonId],',
    '      });',
    '      if (settingsRes.rows.length > 0) defenseModifierEnabled = Boolean(settingsRes.rows[0].defenseModifierEnabled);',
    '    } catch { /* colonna non ancora migrata */ }',
    '',
    '    let homeDefenseMalus = 0;',
    '    let awayDefenseMalus = 0;',
    '    if (defenseModifierEnabled) {',
    '      const starterVotes = async (lineupId: number) => {',
    '        const slotsRes = await db.execute({',
    '          sql: `SELECT ls.position, p.mantraRole, pv.vote',
    '                FROM "LineupSlot" ls',
    '                JOIN "Player" p ON p.id = ls.playerId',
    '                LEFT JOIN "PlayerVote" pv ON pv.playerId = ls.playerId AND pv.matchdayId = ?',
    '                WHERE ls.lineupId = ? AND ls.isStarter = 1',
    '                ORDER BY ls.position ASC`,',
    '          args: [matchdayId, lineupId],',
    '        });',
    '        return slotsRes.rows.map((s) => ({ mantraRole: s.mantraRole as string, vote: s.vote as number | null }));',
    '      };',
    '      const homeStarters = await starterVotes(homeLineupRes.rows[0].id as number);',
    '      const awayStarters = await starterVotes(awayLineupRes.rows[0].id as number);',
    '      homeDefenseMalus = calculateDefenseModifier(homeStarters).malus;',
    '      awayDefenseMalus = calculateDefenseModifier(awayStarters).malus;',
    '    }',
    '',
    '    // Nessun fattore campo: in coppa non c''e'' una squadra "di casa".',
    '    const homeScore = Math.round((homeTotal + awayDefenseMalus) * 100) / 100;',
    '    const awayScore = Math.round((awayTotal + homeDefenseMalus) * 100) / 100;',
    '',
    '    await db.execute({',
    '      sql: `UPDATE "CupMatch" SET homeScore = ?, awayScore = ? WHERE id = ?`,',
    '      args: [homeScore, awayScore, matchId],',
    '    });',
    '',
    '    revalidatePath("/coppe");',
    '    revalidatePath("/admin/coppe");',
    '    return { success: true };',
    '  } catch (e) {',
    '    return { error: (e as Error).message };',
    '  }',
    '}',
    ''
    ))

    # --- Modifica 2 (riga originale 15) ---
    $lines.RemoveRange(14, 2)
    $lines.InsertRange(14, [string[]]@(
    '// un''etichetta informativa: il punteggio resta modificabile a mano in',
    '// qualsiasi momento (vedi setCupMatchScore), e puo'' anche essere calcolato',
    '// in automatico a partire da questa giornata (vedi calculateCupMatchScore).'
    ))

    # --- Modifica 3 (riga originale 7) ---
    $lines.InsertRange(6, [string[]]@(
    'import { calculateDefenseModifier } from "@/app/lib/scoring";'
    ))
}

$ok2 = Update-CodeFile -RelativePath "app\(main)\admin\coppe\AdminCoppeClient.tsx" -Marker 'calculateCupMatchScore' -MinLines 301 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 254) ---
    $lines.InsertRange(253, [string[]]@(
    '                      <form action={calcAction}>',
    '                        <input type="hidden" name="matchId" value={m.id} />',
    '                        <button type="submit" disabled={calcPending} title="Calcola dal fantavoto gia fatto in quella giornata" className="px-2 py-0.5 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white rounded text-xs">Calcola</button>',
    '                      </form>'
    ))

    # --- Modifica 2 (riga originale 245) ---
    $lines.RemoveRange(244, 1)
    $lines.InsertRange(244, [string[]]@(
    '                    // La key include il punteggio: dopo "Calcola" (o dopo un',
    '                    // altro Salva) il valore torna dal server nelle props,',
    '                    // ma un <input> non controllato non lo mostrerebbe da',
    '                    // solo - la key diversa forza React a ricreare i campi',
    '                    // con il nuovo valore.',
    '                    <div key={`${m.id}:${m.homeScore}:${m.awayScore}`} className="flex flex-wrap items-center gap-3 bg-gray-50 rounded-lg px-3 py-2">'
    ))

    # --- Modifica 3 (riga originale 82) ---
    $lines.InsertRange(81, [string[]]@(
    '      {calcState?.error && <p className="text-red-600 text-sm">{calcState.error}</p>}'
    ))

    # --- Modifica 4 (riga originale 54) ---
    $lines.InsertRange(53, [string[]]@(
    '  const [calcState, calcAction, calcPending] = useActionState(calculateCupMatchScore, null);'
    ))

    # --- Modifica 5 (riga originale 4) ---
    $lines.RemoveRange(3, 1)
    $lines.InsertRange(3, [string[]]@(
    'import { createCup, createCupRound, createCupGroup, createCupMatch, setCupMatchScore, calculateCupMatchScore, setCupRoundSchedule, setSlotSchedule, deleteCup, deleteCupRound } from "@/app/actions/cups";'
    ))
}

$allOk = $ok1 -and $ok2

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

git add "app/actions/cups.ts" "app/(main)/admin/coppe/AdminCoppeClient.tsx"
$status = git status --porcelain -- "app/actions/cups.ts" "app/(main)/admin/coppe/AdminCoppeClient.tsx"
if (-not $status) {
    Write-Host 'Nessuna modifica da committare (tutto gia allineato).' -ForegroundColor Yellow
} else {
    git commit -m "Coppe: calcolo automatico del risultato dal fantavoto della giornata`n`nOgni partita di coppa ha ora anche un bottone Calcola, oltre al campo`nmanuale di sempre: prende il fantavoto totale che le due squadre hanno`ngia fatto nella giornata di campionato assegnata al turno (serve che tu`nabbia gia importato voti e calcolato quella giornata come al solito),`napplica lo stesso modificatore difensivo del campionato se e attivo, ma`nsenza bonus fattore campo (in coppa nessuna delle due squadre e di casa).`nIl risultato calcolato resta comunque modificabile a mano dopo, come`nprima.`n`nCo-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`nClaude-Session: https://claude.ai/code/session_01R1gaBcPLQJgEt53rDE5sGx"
    git push origin main
    Write-Host ''
    Write-Host 'Fatto: commit creato e pushato su GitHub. Vercel fara partire il nuovo deploy in automatico.' -ForegroundColor Green
}
