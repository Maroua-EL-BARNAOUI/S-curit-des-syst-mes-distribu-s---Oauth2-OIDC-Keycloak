[CmdletBinding()]
param([Parameter(Mandatory)][pscredential]$AdminCredential)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\part1-keycloak\scripts\Tp5.ps1"
$adminHeaders = Get-Tp5AdminHeaders $AdminCredential
$secret = Get-Tp5ClientSecret $adminHeaders
$tokens = @{
    user1 = (Get-Tp5UserTokens 'user1' $secret).access_token
    admin1 = (Get-Tp5UserTokens 'admin1' $secret).access_token
}

function Test-Status {
    param([string]$Method, [string]$Uri, [string]$Account, [int]$Expected, [string]$Body)

    $request = @{ Uri = $Uri; Method = $Method }
    if ($Account) { $request.Headers = @{ Authorization = "Bearer $($tokens[$Account])" } }
    if ($Body) { $request.Body = $Body }
    $response = Invoke-Tp5Http @request
    $identity = if ($Account) { $Account } else { 'sans token' }
    $message = '{0,-6} {1,-39} {2,-10} HTTP {3}' -f $Method, $Uri, $identity, $response.Status
    Confirm-Tp5 ($response.Status -eq $Expected) "$message (attendu : $Expected)"
    Write-Host $message
    [pscustomobject]@{ Message = $message; Body = $response.Body }
}

$lines = @('Appels HTTP reels - Gateway Spring Cloud :8888', '')
$resources = @(
    @{ Path = 'customers'; Port = 8081; Json = '{"name":"Validation API","email":"validation@example.test"}' },
    @{ Path = 'products'; Port = 8082; Json = '{"name":"Validation API","price":12.50}' }
)
foreach ($resource in $resources) {
    $uri = "http://localhost:8888/$($resource.Path)"
    $directUri = "http://localhost:$($resource.Port)/$($resource.Path)"
    $lines += (Test-Status 'GET' $uri '' 401).Message
    $lines += (Test-Status 'GET' $uri 'user1' 200).Message
    $lines += (Test-Status 'POST' $uri 'user1' 403 $resource.Json).Message
    $lines += (Test-Status 'DELETE' "$uri/1" 'user1' 403).Message
    $lines += (Test-Status 'GET' $uri 'admin1' 200).Message
    $created = Test-Status 'POST' $uri 'admin1' 201 $resource.Json
    $lines += $created.Message
    $id = ($created.Body | ConvertFrom-Json).id
    Confirm-Tp5 ($id -gt 0) 'Identifiant de la ressource creee absent'
    $lines += (Test-Status 'DELETE' "$uri/$id" 'admin1' 204).Message
    $lines += (Test-Status 'GET' $directUri '' 401).Message
    $lines += (Test-Status 'POST' $directUri 'user1' 403 $resource.Json).Message
    $lines += ''
}
Write-Tp5Evidence '12_api_401_403_200' $lines
