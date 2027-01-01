#requires -Version 7.4
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path ([IO.Path]::GetTempPath()) "eshop-registry-tests-$([guid]::NewGuid())"
$artifact = Join-Path $root 'Course'
$metadata = Join-Path $root 'Metadata'
$script = Join-Path $PSScriptRoot '../../scripts/Deploy-Course.ps1'
$global:RegistryTestCalls = [Collections.Generic.List[string]]::new()
function global:az {
    $global:RegistryTestCalls.Add(($args -join ' '))
    $global:LASTEXITCODE = 0
}
function global:docker {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'image' -and $args[1] -eq 'inspect') {
        if ($args -contains '{{.Id}}') { return 'sha256:test' }
        return ('["registry.azurecr.io/eshoponweb/chat@sha256:' + ('a' * 64) + '"]')
    }
}
try {
    New-Item $artifact, $metadata -ItemType Directory -Force | Out-Null
    @{ hasChatImage = $true; imageTag = 'eshoponweb/chat:test'; imageId = 'sha256:test' } |
        ConvertTo-Json | Set-Content (Join-Path $artifact 'manifest.json')
    @{ registryName = @{ value = 'registry' }; registryLoginServer = @{ value = 'registry.azurecr.io' } } |
        ConvertTo-Json -Depth 4 | Set-Content (Join-Path $metadata 'foundation.json')
    $env:AZURE_RESOURCE_GROUP = 'provisioned-group'
    $env:AZURE_LOCATION = 'eastus'
    $env:CHAT_API_CLIENT_ID = '11111111-1111-1111-1111-111111111111'
    & $script -Phase PublishImage -ArtifactRoot $artifact -MetadataRoot $metadata
    if ($global:RegistryTestCalls.Count -ne 1 -or
        $global:RegistryTestCalls[0] -ne 'acr login --name registry --resource-group provisioned-group') {
        throw 'ACR login must target the provisioned resource group explicitly.'
    }
    Write-Host 'Course registry tests passed.'
} finally {
    if (Test-Path $root) { Remove-Item $root -Recurse -Force }
    Remove-Item Function:\az, Function:\docker
    Remove-Variable RegistryTestCalls -Scope Global
}
