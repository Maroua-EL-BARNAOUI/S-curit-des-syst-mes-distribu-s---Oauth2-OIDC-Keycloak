[CmdletBinding()]
param(
    [Parameter(Mandatory)][pscredential]$AdminCredential,
    [switch]$IncludeAngular
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Tp5.ps1"
$headers = Get-Tp5AdminHeaders $AdminCredential
$realm = @(Invoke-Tp5Admin -Headers $headers -Path '' | Where-Object realm -EQ $script:Tp5Realm)
if ($realm.Count -eq 0) {
    Invoke-Tp5Admin -Headers $headers -Path '' -Method Post -Data @{
        realm = $script:Tp5Realm
        enabled = $true
        accessTokenLifespan = 300
        ssoSessionIdleTimeout = 1800
        ssoSessionMaxLifespan = 36000
    } | Out-Null
}

foreach ($role in @('USER', 'ADMIN')) {
    $existing = Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/roles" | Where-Object name -EQ $role
    if (-not $existing) {
        Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/roles" -Method Post -Data @{ name = $role } | Out-Null
    }
}

$audienceMapper = @{
    name = 'Audience tp5-api'
    protocol = 'openid-connect'
    protocolMapper = 'oidc-audience-mapper'
    config = @{
        'included.custom.audience' = 'tp5-api'
        'access.token.claim' = 'true'
        'id.token.claim' = 'false'
    }
}
$clients = @(@{
    clientId = 'tp5-client'
    enabled = $true
    protocol = 'openid-connect'
    publicClient = $false
    clientAuthenticatorType = 'client-secret'
    standardFlowEnabled = $true
    directAccessGrantsEnabled = $true
    serviceAccountsEnabled = $true
    redirectUris = @('http://localhost:4200/*')
    protocolMappers = @($audienceMapper)
})
if ($IncludeAngular) {
    $clients += @{
        clientId = 'tp5-angular'
        enabled = $true
        protocol = 'openid-connect'
        publicClient = $true
        standardFlowEnabled = $true
        directAccessGrantsEnabled = $false
        serviceAccountsEnabled = $false
        redirectUris = @('http://localhost:4200/*')
        webOrigins = @('http://localhost:4200')
        attributes = @{ 'pkce.code.challenge.method' = 'S256'; 'post.logout.redirect.uris' = 'http://localhost:4200/*' }
        protocolMappers = @($audienceMapper)
    }
}
foreach ($client in $clients) {
    if (-not (Get-Tp5Client -ClientId $client.clientId -Headers $headers)) {
        Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/clients" -Method Post -Data $client | Out-Null
    }
}

foreach ($name in @('user1', 'admin1')) {
    $path = "$script:Tp5Realm/users?exact=true&username=$name"
    $account = Invoke-Tp5Admin -Headers $headers -Path $path | Where-Object username -CEQ $name
    if (-not $account) {
        Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/users" -Method Post -Data @{
            username = $name
            enabled = $true
            firstName = 'Compte'
            lastName = $name
            email = "$name@example.test"
            credentials = @(@{ type = 'password'; value = $script:Tp5DemoPasswords[$name]; temporary = $false })
        } | Out-Null
        $account = Invoke-Tp5Admin -Headers $headers -Path $path | Where-Object username -CEQ $name
    }
    $roleNames = @('USER')
    if ($name -eq 'admin1') { $roleNames += 'ADMIN' }
    $roles = @(
        foreach ($role in $roleNames) {
            Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/roles/$role"
        }
    )
    Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/users/$($account.id)/role-mappings/realm" -Method Post -Data $roles | Out-Null
    Write-Output "$name : $($roleNames -join ', ')"
}

Write-Output "Realm $script:Tp5Realm : $($clients.clientId -join ', ')"
