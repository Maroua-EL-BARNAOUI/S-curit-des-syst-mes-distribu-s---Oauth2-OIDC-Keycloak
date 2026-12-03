[CmdletBinding()]
param(
    [Parameter(Mandatory)][pscredential]$AdminCredential,
    [string]$OutputPath = (Join-Path $PSScriptRoot '..\realm-export\tp5-realm.json')
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Tp5.ps1"
$headers = Get-Tp5AdminHeaders $AdminCredential
$realm = Invoke-Tp5Admin -Headers $headers -Method Post -Path "$script:Tp5Realm/partial-export?exportClients=true&exportGroupsAndRoles=true"

foreach ($client in $realm.clients) {
    $client.PSObject.Properties.Remove('secret')
    $client.PSObject.Properties.Remove('registrationAccessToken')
}
$realm.components.PSObject.Properties.Remove('org.keycloak.keys.KeyProvider')
$realm.smtpServer.PSObject.Properties.Remove('password')

# Keycloak's partial export omits users. Add the live user records and their direct role mappings.
$accounts = foreach ($name in @('user1', 'admin1')) {
    $account = Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/users?exact=true&username=$name" |
        Where-Object username -CEQ $name
    Confirm-Tp5 ($null -ne $account) "Compte $name introuvable lors de l'export"
    $roles = @(Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/users/$($account.id)/role-mappings/realm")
    [ordered]@{
        id = $account.id
        username = $account.username
        enabled = $account.enabled
        firstName = $account.firstName
        lastName = $account.lastName
        email = $account.email
        emailVerified = $account.emailVerified
        realmRoles = @($roles | ForEach-Object name)
        credentials = @(@{ type = 'password'; value = $script:Tp5DemoPasswords[$name]; temporary = $false })
    }
}

$confidential = Get-Tp5Client 'tp5-client' $headers
$service = Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/clients/$($confidential.id)/service-account-user"
$serviceRoles = @(Invoke-Tp5Admin -Headers $headers -Path "$script:Tp5Realm/users/$($service.id)/role-mappings/realm")
$accounts += [ordered]@{
    id = $service.id
    username = $service.username
    enabled = $service.enabled
    serviceAccountClientId = $confidential.clientId
    realmRoles = @($serviceRoles | ForEach-Object name)
}
$realm | Add-Member -MemberType NoteProperty -Name users -Value @($accounts) -Force

$resolved = [IO.Path]::GetFullPath($OutputPath)
New-Item -ItemType Directory -Path (Split-Path $resolved -Parent) -Force | Out-Null
[IO.File]::WriteAllText($resolved, (ConvertTo-Json -InputObject $realm -Depth 60) + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
Write-Output "Export assaini de $($realm.realm) : $resolved"
