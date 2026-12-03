[CmdletBinding()]
param(
    [Parameter(Mandatory)][pscredential]$AdminCredential,
    [switch]$WithGateway
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Tp5.ps1"
$headers = Get-Tp5AdminHeaders $AdminCredential
$secret = Get-Tp5ClientSecret $headers
$realm = Invoke-Tp5Admin -Path $script:Tp5Realm -Headers $headers
$client = Get-Tp5Client 'tp5-client' $headers
$clientPath = "$script:Tp5Realm/clients/$($client.id)"
$lifespanKey = 'access.token.lifespan'
$previousOverride = $client.attributes.PSObject.Properties[$lifespanKey]
$previousValue = if ($previousOverride) { $previousOverride.Value } else { $null }

function Get-Lifespans($Response) {
    $access = (Read-Tp5Jwt $Response.access_token).payload
    $refresh = (Read-Tp5Jwt $Response.refresh_token).payload
    [pscustomobject]@{
        Access = $access.exp - $access.iat
        Refresh = $refresh.exp - $refresh.iat
        AccessExpires = $access.exp
    }
}

$before = Get-Lifespans (Get-Tp5UserTokens 'user1' $secret)
try {
    Invoke-Tp5Admin -Path $script:Tp5Realm -Headers $headers -Method Put -Data @{
        accessTokenLifespan = 60
        ssoSessionIdleTimeout = 120
        ssoSessionMaxLifespan = 600
    } | Out-Null
    Invoke-Tp5Admin -Path $clientPath -Headers $headers -Method Put -Data @{
        attributes = @{ $lifespanKey = $null }
    } | Out-Null
    $realmOverride = Get-Lifespans (Get-Tp5UserTokens 'user1' $secret)

    Invoke-Tp5Admin -Path $clientPath -Headers $headers -Method Put -Data @{
        attributes = @{ $lifespanKey = '12' }
    } | Out-Null

    $short = Get-Tp5UserTokens 'user1' $secret
    $after = Get-Lifespans $short
    Confirm-Tp5 ($realmOverride.Access -eq 60 -and $after.Access -eq 12) 'Surcharges des durees non appliquees'
    Confirm-Tp5 ($after.Refresh -lt $before.Refresh) 'Duree du refresh token inchangee'

    $bearer = @{ Authorization = "Bearer $($short.access_token)" }
    $active = Invoke-Tp5Http -Uri "$script:Tp5Oidc/userinfo" -Headers $bearer
    Confirm-Tp5 ($active.Status -eq 200) 'Jeton deja refuse avant expiration'

    $waitSeconds = [Math]::Max(0, $after.AccessExpires - [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + 2)
    Start-Sleep -Seconds $waitSeconds
    $expired = Invoke-Tp5Http -Uri "$script:Tp5Oidc/userinfo" -Headers $bearer
    Confirm-Tp5 ($expired.Status -eq 401) 'UserInfo doit rejeter le jeton expire'

    $gatewayLine = @()
    if ($WithGateway) {
        $gateway = Invoke-Tp5Http -Uri 'http://localhost:8888/customers' -Headers $bearer
        Confirm-Tp5 ($gateway.Status -eq 401) 'La gateway doit rejeter le jeton expire'
        $gatewayLine = @("Gateway /customers avec le jeton expire : HTTP $($gateway.Status)")
    }

    $renewed = Invoke-Tp5Token -Form @{
        grant_type = 'refresh_token'
        client_id = 'tp5-client'
        client_secret = $secret
        refresh_token = $short.refresh_token
    }
    $usable = Invoke-Tp5Http -Uri "$script:Tp5Oidc/userinfo" -Headers @{ Authorization = "Bearer $($renewed.access_token)" }
    Confirm-Tp5 ($usable.Status -eq 200) 'Le nouveau jeton doit fonctionner'

    $lines = @(
        'Durees mesurees a partir de exp - iat (secondes)'
        "Initial      access=$($before.Access) | refresh=$($before.Refresh) | SSO idle=$($realm.ssoSessionIdleTimeout) max=$($realm.ssoSessionMaxLifespan)"
        "Realm seul   access=$($realmOverride.Access) | refresh=$($realmOverride.Refresh) | SSO idle=120 max=600"
        "Avec client  access=$($after.Access) | refresh=$($after.Refresh)"
        ''
        "UserInfo avant expiration : HTTP $($active.Status)"
        "UserInfo apres expiration : HTTP $($expired.Status)"
    ) + $gatewayLine + @(
        'Nouvelle requete grant_type=refresh_token : HTTP 200'
        "UserInfo avec le nouveau jeton : HTTP $($usable.Status)"
    )
} finally {
    try {
        Invoke-Tp5Admin -Path $clientPath -Headers $headers -Method Put -Data @{
            attributes = @{ $lifespanKey = $previousValue }
        } | Out-Null
    } finally {
        Invoke-Tp5Admin -Path $script:Tp5Realm -Headers $headers -Method Put -Data @{
            accessTokenLifespan = $realm.accessTokenLifespan
            ssoSessionIdleTimeout = $realm.ssoSessionIdleTimeout
            ssoSessionMaxLifespan = $realm.ssoSessionMaxLifespan
        } | Out-Null
    }
}
$restored = Get-Lifespans (Get-Tp5UserTokens 'user1' $secret)
Confirm-Tp5 ($restored.Access -eq $before.Access -and $restored.Refresh -eq $before.Refresh) 'Les durees initiales ne sont pas retablies'
Write-Tp5Evidence '11_token_expiration_test' ($lines + @(
    ''
    "Apres restauration : access=$($restored.Access) | refresh=$($restored.Refresh)"
))
