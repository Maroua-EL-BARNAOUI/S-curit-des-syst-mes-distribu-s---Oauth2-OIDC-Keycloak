Set-StrictMode -Version Latest

$script:Tp5Base = 'http://localhost:8080'
$script:Tp5Realm = 'tp5-realm'
$script:Tp5Issuer = "$script:Tp5Base/realms/$script:Tp5Realm"
$script:Tp5Oidc = "$script:Tp5Issuer/protocol/openid-connect"
$script:Tp5Admin = "$script:Tp5Base/admin/realms"
$script:Tp5DemoPasswords = @{
    user1 = 'Tp5-User1-demo!'
    admin1 = 'Tp5-Admin1-demo!'
}

function Invoke-Tp5Token {
    param([hashtable]$Form, [string]$Endpoint = "$script:Tp5Oidc/token")

    Invoke-RestMethod -Uri $Endpoint -Method Post -Body $Form -ContentType 'application/x-www-form-urlencoded' -TimeoutSec 20
}

function Get-Tp5AdminHeaders {
    param([pscredential]$Credential)

    $result = Invoke-Tp5Token -Endpoint "$script:Tp5Base/realms/master/protocol/openid-connect/token" -Form @{
        grant_type = 'password'
        client_id = 'admin-cli'
        username = $Credential.UserName
        password = $Credential.GetNetworkCredential().Password
    }
    @{ Authorization = "Bearer $($result.access_token)" }
}

function Invoke-Tp5Admin {
    param([string]$Path, [hashtable]$Headers, [string]$Method = 'Get', $Data)

    $request = @{ Uri = "$script:Tp5Admin/$Path"; Headers = $Headers; Method = $Method; TimeoutSec = 20 }
    if ($PSBoundParameters.ContainsKey('Data')) {
        $request.ContentType = 'application/json; charset=utf-8'
        $request.Body = ConvertTo-Json -InputObject $Data -Depth 50 -Compress
    }
    $result = Invoke-RestMethod @request
    $result
}

function Get-Tp5Client {
    param([string]$ClientId, [hashtable]$Headers)

    $clients = @(Invoke-Tp5Admin -Headers $Headers -Path "$script:Tp5Realm/clients?clientId=$ClientId")
    $clients | Where-Object clientId -EQ $ClientId | Select-Object -First 1
}

function Get-Tp5ClientSecret {
    param([hashtable]$Headers)

    $client = Get-Tp5Client -ClientId 'tp5-client' -Headers $Headers
    (Invoke-Tp5Admin -Headers $Headers -Path "$script:Tp5Realm/clients/$($client.id)/client-secret").value
}

function Get-Tp5UserTokens {
    param([string]$User, [string]$ClientSecret)

    Invoke-Tp5Token -Form @{
        grant_type = 'password'
        client_id = 'tp5-client'
        client_secret = $ClientSecret
        username = $User
        password = $script:Tp5DemoPasswords[$User]
        scope = 'openid'
    }
}

function Read-Tp5Jwt {
    param([Parameter(Mandatory)][string]$Token)

    $parts = $Token.Split('.')
    if ($parts.Count -ne 3) { throw 'Un JWT signe doit contenir trois segments.' }
    $objects = foreach ($part in $parts[0..1]) {
        $base64 = $part.Replace('-', '+').Replace('_', '/')
        $base64 += '=' * ((4 - ($base64.Length % 4)) % 4)
        [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($base64)) | ConvertFrom-Json
    }
    [pscustomobject]@{ header = $objects[0]; payload = $objects[1] }
}

function Invoke-Tp5Http {
    param([string]$Uri, [string]$Method = 'Get', [hashtable]$Headers = @{}, [string]$Body)

    $request = @{ Uri = $Uri; Method = $Method; Headers = $Headers; UseBasicParsing = $true; TimeoutSec = 20 }
    if ($PSBoundParameters.ContainsKey('Body')) {
        $request.Body = $Body
        $request.ContentType = 'application/json'
    }
    try {
        $result = Invoke-WebRequest @request
        [pscustomobject]@{ Status = [int]$result.StatusCode; Body = $result.Content }
    } catch {
        $responseProperty = $_.Exception.PSObject.Properties['Response']
        if (-not $responseProperty -or -not $responseProperty.Value) { throw }
        [pscustomobject]@{ Status = [int]$responseProperty.Value.StatusCode; Body = $null }
    }
}

function Confirm-Tp5 {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

function Write-Tp5Evidence {
    param([string]$Name, [string[]]$Lines)

    $folder = Join-Path (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path '.evidence'
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
    $file = Join-Path $folder "$Name.txt"
    [IO.File]::WriteAllLines($file, $Lines, [Text.UTF8Encoding]::new($false))
    $Lines | Write-Output
}
