# Publica uma versão nova do AgentSolid ou do 3D PRO para os computadores de fora (sem o Google Drive):
# copia o .zip (botão Atualizar) e o instalador .exe que está ao lado dele (página de vendas) para <App>\, assina o versao.json com a chave privada e envia ao GitHub (repositório público).
# Chamado no fim do Empacotar.ps1 de cada programa. Uso manual:
#   powershell -ExecutionPolicy Bypass -File Publicar.ps1 -App AgentSolid -Zip "...\AgentSolid-2.16.0.zip"
# A chave privada NUNCA entra no repositório, que é público (onde está a cópia dela: GRAFOS-DOS-SISTEMAS.md, "Publicar").
# Sem ela não dá para publicar, e chave nova exige reinstalar à mão em todos os computadores (a pública está dentro do
# Atualizar.ps1 de cada programa).
param(
    [Parameter(Mandatory = $true)][ValidateSet('AgentSolid', '3D PRO')][string]$App,
    [Parameter(Mandatory = $true)][string]$Zip
)

$ErrorActionPreference = 'Stop'
$Zip = (Resolve-Path -LiteralPath $Zip).ProviderPath   # antes de mudar de pasta: o caminho pode ser relativo
Set-Location $PSScriptRoot

$chave = Join-Path $env:APPDATA 'Mantovani\chaves\atualizacoes-privada.xml'
if (-not (Test-Path $chave)) {
    throw "Falta a chave de assinatura neste PC. Veja onde está a cópia dela em C:\Projetos\GRAFOS-DOS-SISTEMAS.md (Publicar)."
}
$nome = Split-Path $Zip -Leaf
$id = $App -replace ' ', '-'
# O nome tem de ser do programa pedido: assinado com o nome trocado, um programa se instalaria por cima do outro nos clientes
$versao = [regex]::Match($nome, "^$id-(\d+(\.\d+)+)\.zip$").Groups[1].Value
if (-not $versao) { throw "O pacote $nome não é do $App (esperado: $id-<versão>.zip)." }
$instalador = "$id-Instalador-$versao.exe"
$exe = Join-Path (Split-Path $Zip) $instalador
if (-not (Test-Path -LiteralPath $exe)) { throw "Falta o $instalador ao lado do $nome." }
$pasta = Join-Path $PSScriptRoot $id   # caminho inteiro: o .NET não segue o Set-Location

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
# Vale a versão do último commit, não a do arquivo solto: publicação interrompida antes do commit é refeita
$atual = if (git ls-tree --name-only HEAD "$id/versao.json") { (git show "HEAD:$id/versao.json") -join "`n" | ConvertFrom-Json }
if ($atual -and $atual.versao -eq $versao -and $atual.instalador) {
    Invoke-Git push -q -u origin main   # o envio pode ter falhado da outra vez (sem internet); em dia, não faz nada
    Write-Host "  $App $versao já estava publicada para atualização automática." -ForegroundColor Yellow
    return
}
if ($atual -and [version]$versao -lt [version]$atual.versao) { throw "$App $versao é mais antiga que a publicada ($($atual.versao))." }
$destino = Join-Path $pasta $nome
Copy-Item -LiteralPath $Zip $destino -Force
Copy-Item -LiteralPath $exe $pasta -Force
$sha = (Get-FileHash $destino -Algorithm SHA256).Hash
# Ficam a nova e a anterior: por alguns minutos ainda circula o versao.json anterior (cache), que aponta para o pacote dela
Get-ChildItem $pasta -File | Where-Object Name -notin $nome, $instalador, 'versao.json', $atual.arquivo, $atual.instalador | Remove-Item -Force

$rsa = New-Object Security.Cryptography.RSACryptoServiceProvider
try {
    $rsa.FromXmlString([IO.File]::ReadAllText($chave))
    $assinatura = [Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes("$App|$versao|$nome|$sha"), 'SHA256'))
} finally { $rsa.Dispose() }
$json = [ordered]@{ app = $App; versao = $versao; arquivo = $nome; instalador = $instalador; sha256 = $sha; data = (Get-Date -Format 'yyyy-MM-dd'); assinatura = $assinatura } | ConvertTo-Json
[IO.File]::WriteAllText((Join-Path $pasta 'versao.json'), $json, (New-Object Text.UTF8Encoding $false))

# Um por um, nunca "add -A": arquivo esquecido nesta pasta iria para a internet
Invoke-Git add "$id/$nome" "$id/$instalador" "$id/versao.json"
Invoke-Git commit -q -m "$App $versao" $id   # leva junto a saída dos pacotes velhos desta pasta
Invoke-Git push -q -u origin main
Write-Host "Publicado para atualização automática: $App $versao" -ForegroundColor Green
