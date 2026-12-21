# Publica uma versão nova do AgentSolid ou do 3D PRO para os computadores de fora (sem o Google Drive):
# copia o .zip para <App>\, assina o versao.json com a chave privada e envia ao GitHub (repositório público).
# Chamado no fim do Empacotar.ps1 de cada programa. Uso manual:
#   powershell -ExecutionPolicy Bypass -File Publicar.ps1 -App AgentSolid -Zip "...\AgentSolid-2.16.0.zip"
# A chave privada NUNCA entra no repositório: fica em %APPDATA%\Mantovani\chaves (cópia no Google Drive, pasta
# "Arquivos dos sistemas\Chaves (NAO COMPARTILHAR)"). Sem ela não dá para publicar, e chave nova exige reinstalar
# à mão em todos os computadores (a pública está dentro do Atualizar.ps1 de cada programa).
param(
    [Parameter(Mandatory = $true)][ValidateSet('AgentSolid', '3D PRO')][string]$App,
    [Parameter(Mandatory = $true)][string]$Zip
)

$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$chave = Join-Path $env:APPDATA 'Mantovani\chaves\atualizacoes-privada.xml'
if (-not (Test-Path $chave)) {
    throw "Falta a chave de assinatura em $chave. Copie o atualizacoes-privada.xml do Google Drive (Arquivos dos sistemas\Chaves (NAO COMPARTILHAR))."
}
$nome = Split-Path $Zip -Leaf
$versao = [regex]::Match($nome, '-(\d+(\.\d+)+)\.zip$').Groups[1].Value
if (-not $versao) { throw "Não achei a versão no nome do pacote: $nome" }
$pasta = Join-Path $PSScriptRoot ($App -replace ' ', '-')   # caminho inteiro: o .NET não segue o Set-Location

# git escreve o progresso no stderr: com 'Stop' (e saída redirecionada) o PowerShell 5.1 abortaria
function Invoke-Git {
    $ErrorActionPreference = 'Continue'
    git -c credential.helper= -c credential.helper=manager @args 2>&1 | ForEach-Object { "$_" }
    if ($LASTEXITCODE -ne 0) { throw "git $($args[0]) falhou." }
}

if (git branch -r) { Invoke-Git pull --ff-only -q }
New-Item -ItemType Directory -Force $pasta | Out-Null
# Mesma versão de novo (empacotou outra vez): fica a já publicada. Trocar o zip com o mesmo nome deixaria, por até 5 min
# de cache, o versao.json velho com o zip novo (ou o contrário) e a atualização seria recusada nos clientes.
$atual = Join-Path $pasta 'versao.json'
if ((Test-Path $atual) -and (Get-Content $atual -Raw | ConvertFrom-Json).versao -eq $versao) {
    Write-Host "  $App $versao já estava publicada para atualização automática." -ForegroundColor Yellow
    return
}
# Ficam a nova e a anterior: por alguns minutos ainda circula o versao.json anterior (cache), que aponta para o pacote dela
$anterior = if (Test-Path $atual) { (Get-Content $atual -Raw | ConvertFrom-Json).arquivo }
Get-ChildItem $pasta -Filter '*.zip' | Where-Object Name -notin $nome, $anterior | Remove-Item -Force
$destino = Join-Path $pasta $nome
Copy-Item $Zip $destino -Force
$sha = (Get-FileHash $destino -Algorithm SHA256).Hash

$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
$rsa.FromXmlString([IO.File]::ReadAllText($chave))
$assinatura = [Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes("$App|$versao|$nome|$sha"), 'SHA256'))
$json = [ordered]@{ app = $App; versao = $versao; arquivo = $nome; sha256 = $sha; data = (Get-Date -Format 'yyyy-MM-dd'); assinatura = $assinatura } | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $pasta 'versao.json'), $json, (New-Object Text.UTF8Encoding $false))

Invoke-Git add -A
Invoke-Git commit -q -m "$App $versao"
Invoke-Git push -q -u origin main
Write-Host "Publicado para atualização automática: $App $versao" -ForegroundColor Green
