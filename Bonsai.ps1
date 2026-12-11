param([switch]$Verifier)

$ErrorActionPreference = 'Stop'
$version = '0.40.22'
$revision = 'f10afb355f104535e3e3e98cf7ab7795c72bd292'
$huggingFace = "https://huggingface.co/prism-ml/Bonsai-27B-gguf/resolve/$revision"
$archive = 'ollama-windows-amd64.zip'
$poids = 'Bonsai-27B-Q1_0.gguf'
$projecteur = 'Bonsai-27B-mmproj-Q8_0.gguf'
$modele = 'bonsai-27b:q1_0'
$port = 11435
$api = "http://127.0.0.1:$port"

$donnees = Join-Path $PSScriptRoot 'donnees'
$moteur = Join-Path $donnees "ollama-$version"
$ollama = Join-Path $moteur 'ollama.exe'
$journal = Join-Path $donnees 'ollama.log'
$systeme = Join-Path $env:SystemRoot 'System32'
$curl = Join-Path $systeme 'curl.exe'
$tar = Join-Path $systeme 'tar.exe'
$taskkill = Join-Path $systeme 'taskkill.exe'

function Recevoir-Fichier($Nom, $Url, [long]$Octets, $Sha256) {
    $final = Join-Path $donnees $Nom
    $partiel = "$final.part"
    $fichier = $final
    if (-not (Test-Path -LiteralPath $final -PathType Leaf)) {
        $fichier = $partiel
        if ((Get-Item -LiteralPath $partiel -ErrorAction SilentlyContinue).Length -ne $Octets) {
            Write-Host "Téléchargement de $Nom"
            & $curl --disable --fail --location --proto '=https' --proto-redir '=https' `
                --progress-bar --retry 3 --connect-timeout 20 --speed-limit 1024 --speed-time 45 `
                --continue-at - --output $partiel $Url
            if ($LASTEXITCODE -ne 0) { throw "Téléchargement interrompu pour $Nom. Relancez le kit pour reprendre." }
        }
    }

    Write-Host "Vérification SHA-256 de $Nom"
    if ((Get-FileHash -LiteralPath $fichier -Algorithm SHA256).Hash -ne $Sha256) {
        Remove-Item -LiteralPath $fichier
        throw "Empreinte invalide pour $Nom. Relancez le kit pour télécharger une copie complète."
    }
    if ($fichier -eq $partiel) { Move-Item -LiteralPath $partiel -Destination $final }
}

$verrou = $null
$serveur = $null
try {
    # Charge les modules de la version de PowerShell que le lanceur a ouverte.
    Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Management"
    Import-Module "$PSHOME\Modules\Microsoft.PowerShell.Utility"
    if ($env:PROCESSOR_ARCHITECTURE -ne 'AMD64') { throw 'Ce kit requiert Windows x64.' }
    New-Item -ItemType Directory -Force -Path $donnees | Out-Null
    try {
        $verrou = [IO.File]::Open((Join-Path $donnees 'lancement.lock'), 'OpenOrCreate', 'ReadWrite', 'None')
    } catch [IO.IOException] {
        throw 'Ce dossier est déjà utilisé par une session du kit ou est inaccessible.'
    }
    $occupants = @(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue |
        Select-Object -ExpandProperty OwningProcess -Unique)
    if ($occupants.Count -gt 0) {
        $ancienServeur = Get-Process -Id $occupants -ErrorAction SilentlyContinue
        if ($occupants.Count -ne 1 -or $ancienServeur.Path -ne $ollama) {
            throw "Le port $port est utilisé par une autre application. Changez la valeur de `$port dans Bonsai.ps1."
        }
        & $taskkill /pid $ancienServeur.Id /t /f | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not $ancienServeur.WaitForExit(5000)) {
            throw "Impossible d'arrêter la précédente session du kit."
        }
    }

    $zip = Join-Path $donnees $archive
    $installe = Join-Path $moteur '.installation-terminee'
    if (-not (Test-Path -LiteralPath $installe) -or -not (Test-Path -LiteralPath $ollama)) {
        Recevoir-Fichier $archive "https://github.com/ollama/ollama/releases/download/v$version/$archive" `
            1770695005 '8c07d3b7cdc20d8d5a5e129b44f2001e1bd55a06623c448ddcfa91673103f0a8'
        Write-Host "Extraction d'Ollama $version"
        New-Item -ItemType Directory -Force -Path $moteur | Out-Null
        & $tar -xf $zip -C $moteur
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $ollama)) { throw 'Extraction incomplète.' }
        New-Item -ItemType File -Force -Path $installe | Out-Null
    }
    if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip }

    $env:OLLAMA_HOST = "127.0.0.1:$port"
    $env:OLLAMA_MODELS = Join-Path $donnees 'modeles'
    $env:OLLAMA_NO_CLOUD = '1'
    $env:OLLAMA_NOHISTORY = '1'
    $env:OLLAMA_NUM_PARALLEL = '1'
    $env:OLLAMA_ORIGINS = ''

    Write-Host 'Démarrage du serveur local'
    $serveur = Start-Process -FilePath $ollama -ArgumentList 'serve' -WorkingDirectory $moteur `
        -WindowStyle Hidden -PassThru -RedirectStandardError $journal `
        -RedirectStandardOutput (Join-Path $donnees 'ollama-sortie.log')
    $ecoute = $null
    for ($essai = 0; $essai -lt 30 -and -not $ecoute -and -not $serveur.HasExited; $essai++) {
        $ecoute = Get-NetTCPConnection -LocalAddress '127.0.0.1' -LocalPort $port `
            -State Listen -OwningProcess $serveur.Id -ErrorAction SilentlyContinue
        if (-not $ecoute) { Start-Sleep -Milliseconds 500 }
    }
    if (-not $ecoute) { throw "Le serveur Ollama n'a pas démarré sur le port $port." }

    $catalogue = Invoke-RestMethod -UseBasicParsing -Uri "$api/api/tags" -TimeoutSec 60
    if ($modele -notin $catalogue.models.name) {
        Recevoir-Fichier $poids "$huggingFace/$($poids)?download=true" `
            3803452480 '17ef842e47450caeb8eaa3ebfbbab5d2f2278b62b79be107985fb69a2f819aa0'
        Recevoir-Fichier $projecteur "$huggingFace/$($projecteur)?download=true" `
            629246880 'eb561d41a7bbeb0fcf04883c8af11078ef6cae0a66862a0b68443cfca495269d'
        Write-Host "Importation de Bonsai 27B dans Ollama"
        & $ollama create $modele -f (Join-Path $PSScriptRoot 'Modelfile')
        if ($LASTEXITCODE -ne 0) { throw "L'importation du modèle a échoué." }
    }
    foreach ($nom in @($poids, $projecteur)) {
        $gguf = Join-Path $donnees $nom
        if (Test-Path -LiteralPath $gguf) { Remove-Item -LiteralPath $gguf }
    }

    if ($Verifier) {
        $requete = @{
            model = $modele
            messages = @(@{ role = 'user'; content = 'Quelle est la capitale de la France ? Réponds en un mot.' })
            stream = $false
            think = $false
            options = @{ num_predict = 16; temperature = 0 }
        } | ConvertTo-Json -Depth 4
        $reponse = Invoke-RestMethod -UseBasicParsing -Uri "$api/api/chat" -Method Post `
            -ContentType 'application/json; charset=utf-8' -Body $requete -TimeoutSec 180
        if (-not $reponse.done -or -not $reponse.message.content) { throw 'Le modèle a renvoyé une réponse vide.' }
        Write-Host $reponse.message.content
        & $ollama ps
    } else {
        Write-Host 'Patientez pendant le chargement du modèle. Pour quitter le chat, entrez /bye.'
        & $ollama run $modele --hidethinking
    }
    if ($LASTEXITCODE -ne 0) { throw "La commande Ollama a échoué." }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
    if (Test-Path -LiteralPath $journal) { Write-Host "Journal du serveur $journal" }
    exit 1
} finally {
    if ($serveur -and -not $serveur.HasExited) {
        & $taskkill /pid $serveur.Id /t /f | Out-Null
        [void]$serveur.WaitForExit(5000)
    }
    if ($verrou) { $verrou.Dispose() }
}
