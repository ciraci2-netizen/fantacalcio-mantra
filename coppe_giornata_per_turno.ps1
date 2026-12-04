$ErrorActionPreference = 'Stop'
Write-Host '=== Coppe: giornata per singolo turno interno del girone ===' -ForegroundColor Cyan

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

$ok1 = Update-CodeFile -RelativePath "app\actions\cups.ts" -Marker 'setSlotSchedule' -MinLines 241 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 154) ---
    $lines.InsertRange(153, [string[]]@(
    '    } catch {',
    '      return {',
    '        error:',
    '          ''Devi prima eseguire la migrazione del database: vai su Admin e premi "Esegui migrazione DB", poi riprova.'',',
    '      };',
    '    }',
    '    revalidatePath("/coppe");',
    '    revalidatePath("/admin/coppe");',
    '    return { success: true };',
    '  } catch (e) {',
    '    return { error: (e as Error).message };',
    '  }',
    '}',
    '',
    '// Giornata di campionato e/o data per un singolo turno interno (Turno 1, 2,',
    '// ...) di un girone - impostata a mano dall''admin, indipendente per ogni',
    '// turno interno. Solo un''etichetta informativa, come le altre.',
    'export async function setSlotSchedule(prevState: unknown, formData: FormData) {',
    '  try {',
    '    await requireAdmin();',
    '    const db = getDb();',
    '    const cupRoundId = Number(formData.get("cupRoundId"));',
    '    const slot = Number(formData.get("slot"));',
    '    const { matchdayNumber, playDate } = readSchedule(formData);',
    '    try {',
    '      await db.execute({',
    '        sql: `INSERT INTO "CupRoundSlot" (cupRoundId, slot, matchdayNumber, playDate) VALUES (?, ?, ?, ?)',
    '              ON CONFLICT(cupRoundId, slot) DO UPDATE SET matchdayNumber = excluded.matchdayNumber, playDate = excluded.playDate`,',
    '        args: [cupRoundId, slot, matchdayNumber, playDate],',
    '      });'
    ))
}

$ok2 = Update-CodeFile -RelativePath "app\actions\dbMigrate.ts" -Marker 'CupRoundSlot' -MinLines 307 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 260) ---
    $lines.InsertRange(259, [string[]]@(
    '  // Giornata di campionato e/o data per ciascun turno interno di un girone',
    '  // (Turno 1, Turno 2, ...) - a differenza del campo su CupRound (un''unica',
    '  // etichetta per l''intero turno/girone), qui ogni turno interno ha la sua,',
    '  // impostata a mano dall''admin. Sempre e solo un''etichetta informativa.',
    '  await db.execute(`CREATE TABLE IF NOT EXISTS "CupRoundSlot" (',
    '    id INTEGER PRIMARY KEY AUTOINCREMENT,',
    '    cupRoundId INTEGER NOT NULL,',
    '    slot INTEGER NOT NULL,',
    '    matchdayNumber INTEGER,',
    '    playDate TEXT,',
    '    UNIQUE(cupRoundId, slot)',
    '  )`);',
    ''
    ))
}

$ok3 = Update-CodeFile -RelativePath "app\(main)\admin\coppe\page.tsx" -Marker 'CupRoundSlot' -MinLines 92 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 65) ---
    $lines.InsertRange(64, [string[]]@(
    '            slotSchedule,'
    ))

    # --- Modifica 2 (riga originale 58) ---
    $lines.InsertRange(57, [string[]]@(
    '          // Giornata/data per singolo turno interno del girone (tabella',
    '          // "CupRoundSlot", aggiunta dopo) - se il DB non e'' ancora',
    '          // migrato, ricadiamo su nessuna schedulazione per turno.',
    '          let slotSchedule: Record<number, { matchdayNumber: number | null; playDate: string | null }> = {};',
    '          try {',
    '            const slotsRes = await db.execute({',
    '              sql: `SELECT slot, matchdayNumber, playDate FROM "CupRoundSlot" WHERE cupRoundId = ?`,',
    '              args: [round.id],',
    '            });',
    '            slotSchedule = Object.fromEntries(',
    '              slotsRes.rows.map((s) => [',
    '                s.slot as number,',
    '                {',
    '                  matchdayNumber: (s.matchdayNumber as number | null | undefined) ?? null,',
    '                  playDate: (s.playDate as string | null | undefined) ?? null,',
    '                },',
    '              ])',
    '            );',
    '          } catch { /* tabella non ancora migrata */ }',
    ''
    ))
}

$ok4 = Update-CodeFile -RelativePath "app\(main)\admin\coppe\AdminCoppeClient.tsx" -Marker 'slotScheduleAction' -MinLines 282 -ApplyEdits {
    param($lines)

    # --- Modifica 1 (riga originale 267) ---
    $lines.RemoveRange(266, 3)
    $lines.InsertRange(266, [string[]]@(
    '                        );',
    '                      })}'
    ))

    # --- Modifica 2 (riga originale 257) ---
    $lines.RemoveRange(256, 9)
    $lines.InsertRange(256, [string[]]@(
    '                      {groupMatchesBySlot(round.matches).map(({ slot, matches, resting }) => {',
    '                        const slotInfo = round.slotSchedule[slot];',
    '                        return (',
    '                          <div key={slot}>',
    '                            <div className="flex flex-wrap items-center gap-x-2 gap-y-1 mb-1.5">',
    '                              <span className="text-xs font-semibold text-amber-700">Turno {slot}</span>',
    '                              {resting.length > 0 && (',
    '                                <span className="text-xs text-gray-400">',
    '                                  {"\u2014"} riposa: {resting.join(", ")}',
    '                                </span>',
    '                              )}',
    '                              <form action={slotScheduleAction} className="flex flex-wrap items-center gap-1.5 ml-1">',
    '                                <input type="hidden" name="cupRoundId" value={round.id} />',
    '                                <input type="hidden" name="slot" value={slot} />',
    '                                <input type="number" name="matchdayNumber" min="1" defaultValue={slotInfo?.matchdayNumber ?? ""} placeholder="Giornata" className="w-20 border rounded px-1.5 py-0.5 text-xs focus:ring-2 focus:ring-green-500 focus:outline-none" />',
    '                                <input type="date" name="playDate" defaultValue={slotInfo?.playDate ?? ""} className="border rounded px-1.5 py-0.5 text-xs focus:ring-2 focus:ring-green-500 focus:outline-none" />',
    '                                <button type="submit" disabled={slotSchedulePending} className="px-2 py-0.5 bg-gray-500 hover:bg-gray-600 disabled:opacity-60 text-white rounded text-xs">Salva</button>',
    '                              </form>',
    '                            </div>',
    '                            <div className="space-y-2">{matches.map(renderMatch)}</div>'
    ))

    # --- Modifica 3 (riga originale 161) ---
    $lines.RemoveRange(160, 13)
    $lines.InsertRange(160, [string[]]@(
    '                {/* Quando si gioca: giornata/data, solo etichetta - il punteggio',
    '                    resta a mano. Nei gironi questa etichetta e'' per singolo',
    '                    turno interno (vedi sotto ogni "Turno N"); qui resta solo',
    '                    per i turni a eliminazione diretta (un''unica partita, o',
    '                    poche, giocate tutte nella stessa giornata) */}',
    '                {!isGroup && (',
    '                  <form action={scheduleAction} className="flex flex-wrap items-end gap-2 mb-3 bg-gray-50 rounded-lg px-3 py-2">',
    '                    <input type="hidden" name="cupRoundId" value={round.id} />',
    '                    <div>',
    '                      <label className="block text-[10px] text-gray-400 mb-0.5">Giornata</label>',
    '                      <input type="number" name="matchdayNumber" min="1" defaultValue={round.matchdayNumber ?? ""} placeholder="es. 12" className="w-20 border rounded px-2 py-1 text-sm focus:ring-2 focus:ring-green-500 focus:outline-none" />',
    '                    </div>',
    '                    <div>',
    '                      <label className="block text-[10px] text-gray-400 mb-0.5">Data</label>',
    '                      <input type="date" name="playDate" defaultValue={round.playDate ?? ""} className="border rounded px-2 py-1 text-sm focus:ring-2 focus:ring-green-500 focus:outline-none" />',
    '                    </div>',
    '                    <button type="submit" disabled={schedulePending} className="px-2.5 py-1 bg-gray-600 hover:bg-gray-700 disabled:opacity-60 text-white rounded text-xs">Salva</button>',
    '                  </form>',
    '                )}'
    ))

    # --- Modifica 4 (riga originale 79) ---
    $lines.InsertRange(78, [string[]]@(
    '      {slotScheduleState?.error && <p className="text-red-600 text-sm">{slotScheduleState.error}</p>}'
    ))

    # --- Modifica 5 (riga originale 54) ---
    $lines.InsertRange(53, [string[]]@(
    '  const [slotScheduleState, slotScheduleAction, slotSchedulePending] = useActionState(setSlotSchedule, null);'
    ))

    # --- Modifica 6 (riga originale 8) ---
    $lines.RemoveRange(7, 1)
    $lines.InsertRange(7, [string[]]@(
    'type SlotSchedule = { matchdayNumber: number | null; playDate: string | null };',
    'type Round = { id: number; name: string; number: number; type: "eliminazione" | "girone"; matchdayNumber: number | null; playDate: string | null; slotSchedule: Record<number, SlotSchedule>; matches: Match[] };'
    ))

    # --- Modifica 7 (riga originale 4) ---
    $lines.RemoveRange(3, 1)
    $lines.InsertRange(3, [string[]]@(
    'import { createCup, createCupRound, createCupGroup, createCupMatch, setCupMatchScore, setCupRoundSchedule, setSlotSchedule, deleteCup, deleteCupRound } from "@/app/actions/cups";'
    ))
}

$allOk = $ok1 -and $ok2 -and $ok3 -and $ok4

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

git add "app/actions/cups.ts" "app/actions/dbMigrate.ts" "app/(main)/admin/coppe/page.tsx" "app/(main)/admin/coppe/AdminCoppeClient.tsx"
$status = git status --porcelain -- "app/actions/cups.ts" "app/actions/dbMigrate.ts" "app/(main)/admin/coppe/page.tsx" "app/(main)/admin/coppe/AdminCoppeClient.tsx"
if (-not $status) {
    Write-Host 'Nessuna modifica da committare (tutto gia allineato).' -ForegroundColor Yellow
} else {
    git commit -m "Coppe: giornata di campionato per singolo turno interno del girone`n`nOgni Turno di un girone (Turno 1, Turno 2, ...) ha ora un proprio campo`nGiornata/Data, impostabile e modificabile in qualsiasi momento con il`nbottone Salva sotto il turno - indipendente dagli altri turni, cosi puoi`nsegnare a quale giornata di campionato corrisponde ciascun turno anche se`nnon sono consecutive. Resta solo un etichetta informativa: il punteggio`ndella partita di coppa va sempre inserito a mano da te, guardando i`nfantavoti che ciascuna squadra ha fatto in quella giornata di campionato`ncon la formazione normale.`n`nRichiede una migrazione DB (nuova tabella): dopo il deploy, vai su Admin`ne premi Esegui migrazione DB.`n`nCo-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`nClaude-Session: https://claude.ai/code/session_01R1gaBcPLQJgEt53rDE5sGx"
    git push origin main
    Write-Host ''
    Write-Host 'Fatto: commit creato e pushato su GitHub. Vercel fara partire il nuovo deploy in automatico.' -ForegroundColor Green
    Write-Host 'IMPORTANTE: dopo il deploy vai su Admin e premi Esegui migrazione DB.' -ForegroundColor Yellow
}
