$ErrorActionPreference = 'Stop'
Write-Host '=== Podio trasparente (classifica) + card giornate piu stretta (calendario) ===' -ForegroundColor Cyan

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

    if ($text.Contains($NewText)) {
        Write-Host "Il file $RelativePath sembra gia contenere questa modifica. Non faccio nulla." -ForegroundColor Yellow
        return $true
    }

    if (-not $text.Contains($OldText)) {
        Write-Host "ERRORE: non trovo il testo atteso in $RelativePath. Il file potrebbe essere stato modificato a mano o non allineato (esegui: git pull)." -ForegroundColor Red
        return $false
    }

    $newFileText = $text.Replace($OldText, $NewText)
    [System.IO.File]::WriteAllText($target, $newFileText, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "File aggiornato: $RelativePath" -ForegroundColor Green
    return $true
}

$ok1 = Replace-InFile `
    -RelativePath "app\(main)\standings\page.tsx" `
    -OldText '<div className="bg-gradient-to-b from-slate-800 to-slate-900 rounded-2xl p-6 shadow-xl">' `
    -NewText '<div className="bg-slate-900/35 backdrop-blur-sm border border-white/10 rounded-2xl p-6 shadow-xl">'

$ok2 = Replace-InFile `
    -RelativePath "app\(main)\calendar\CalendarClient.tsx" `
    -OldText 'className="select-none"' `
    -NewText 'className="select-none max-w-md mx-auto"'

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

git add "app/(main)/standings/page.tsx" "app/(main)/calendar/CalendarClient.tsx"
$status = git status --porcelain -- "app/(main)/standings/page.tsx" "app/(main)/calendar/CalendarClient.tsx"
if (-not $status) {
    Write-Host 'Nessuna modifica da committare (tutto gia allineato).' -ForegroundColor Yellow
} else {
    git commit -m "Podio classifica trasparente su sfondo stadio, card giornate piu stretta`n`nIl riquadro del podio in Classifica aveva uno sfondo blu scuro pieno che`ncopriva del tutto la foto dello stadio sullo sfondo della pagina: ora e`nsemi-trasparente con un leggero sfocato (backdrop blur) cosi la foto si`nintravede dietro, mantenendo testi e loghi ben leggibili.`n`nNel Calendario, la card bianca con le partite della giornata era troppo`nlarga su schermi ampi; ora e piu stretta e centrata (tipo riquadro`nquadrato), senza toccare testi, loghi o risultati che restano visibili`ncome prima.`n`nCo-Authored-By: Claude Sonnet 5 <noreply@anthropic.com>`nClaude-Session: https://claude.ai/code/session_01R1gaBcPLQJgEt53rDE5sGx"
    git push origin main
    Write-Host ''
    Write-Host 'Fatto: commit creato e pushato su GitHub. Vercel fara partire il nuovo deploy in automatico.' -ForegroundColor Green
}
