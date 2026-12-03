[CmdletBinding()]
param([Parameter(Mandatory)][pscredential]$AdminCredential)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\Tp5.ps1"
$headers = Get-Tp5AdminHeaders $AdminCredential
$secret = Get-Tp5ClientSecret $headers

$userTokens = Get-Tp5UserTokens 'user1' $secret
$adminTokens = Get-Tp5UserTokens 'admin1' $secret
$userAccess = Read-Tp5Jwt $userTokens.access_token
$adminAccess = Read-Tp5Jwt $adminTokens.access_token
$userRefresh = Read-Tp5Jwt $userTokens.refresh_token
$userIdentity = Read-Tp5Jwt $userTokens.id_token
Confirm-Tp5 ([bool]($adminTokens.refresh_token -and $adminTokens.id_token)) 'Refresh token ou ID token manquant pour admin1'
Confirm-Tp5 ($userAccess.payload.preferred_username -eq 'user1') 'Username user1 absent'
Confirm-Tp5 ($adminAccess.payload.preferred_username -eq 'admin1') 'Username admin1 absent'
Confirm-Tp5 ('USER' -in $userAccess.payload.realm_access.roles -and 'ADMIN' -notin $userAccess.payload.realm_access.roles) 'Roles user1 incorrects'
Confirm-Tp5 ('USER' -in $adminAccess.payload.realm_access.roles -and 'ADMIN' -in $adminAccess.payload.realm_access.roles) 'Roles admin1 incorrects'
Confirm-Tp5 ($userIdentity.payload.aud -eq 'tp5-client') 'Audience du jeton ID incorrecte'
$userInfo = Invoke-Tp5Http -Uri "$script:Tp5Oidc/userinfo" -Headers @{ Authorization = "Bearer $($userTokens.access_token)" }
Confirm-Tp5 ($userInfo.Status -eq 200 -and ($userInfo.Body | ConvertFrom-Json).sub -eq $userAccess.payload.sub) 'UserInfo ne correspond pas au JWT'

Write-Tp5Evidence '05_password_grant' @(
    "POST $script:Tp5Oidc/token"
    'grant_type=password, client_id=tp5-client, scope=openid'
    ''
    "user1  -> HTTP 200 | roles : $($userAccess.payload.realm_access.roles -join ', ')"
    "admin1 -> HTTP 200 | roles : $($adminAccess.payload.realm_access.roles -join ', ')"
    'Access token, refresh token et ID token recus pour les deux comptes.'
    'Identifiants confidentiels et JWT bruts masques dans cette sortie.'
    ''
    "GET /userinfo -> HTTP $($userInfo.Status) | sub identique a celui du jeton d'acces"
    "ID token de user1 : aud=$($userIdentity.payload.aud), typ=$($userIdentity.payload.typ)"
)

Write-Tp5Evidence '06_jwt_access_token_decode' @(
    'Access token de user1 - Base64URL (signature non verifiee ici)'
    ''
    "HEADER  $($userAccess.header | ConvertTo-Json -Compress -Depth 4)"
    ''
    'PAYLOAD'
    ($userAccess.payload | ConvertTo-Json -Depth 12)
)
Write-Tp5Evidence '07_jwt_refresh_token_decode' @(
    'Refresh token de user1 - Base64URL (signature non verifiee ici)'
    ''
    "HEADER  $($userRefresh.header | ConvertTo-Json -Compress -Depth 4)"
    ''
    'PAYLOAD'
    ($userRefresh.payload | ConvertTo-Json -Depth 12)
)

$refreshed = Invoke-Tp5Token -Form @{
    grant_type = 'refresh_token'
    client_id = 'tp5-client'
    client_secret = $secret
    refresh_token = $userTokens.refresh_token
}
$newAccess = Read-Tp5Jwt $refreshed.access_token
$newRefresh = Read-Tp5Jwt $refreshed.refresh_token
Confirm-Tp5 ($newAccess.payload.jti -ne $userAccess.payload.jti) 'Access token non renouvele'
Confirm-Tp5 ($newRefresh.payload.jti -ne $userRefresh.payload.jti) 'Refresh token non renouvele'
Confirm-Tp5 ($newAccess.payload.sub -eq $userAccess.payload.sub) 'Le sujet a change'
Confirm-Tp5 ($newAccess.payload.session_state -eq $userAccess.payload.session_state) 'La session a change'
Write-Tp5Evidence '08_refresh_token_grant' @(
    "POST $script:Tp5Oidc/token"
    'grant_type=refresh_token, client_id=tp5-client'
    'HTTP 200 | memes utilisateur et session'
    ''
    "Ancien jti access : $($userAccess.payload.jti)"
    "Nouveau jti access : $($newAccess.payload.jti)"
    "Ancien jti refresh : $($userRefresh.payload.jti)"
    "Nouveau jti refresh : $($newRefresh.payload.jti)"
    'JWT bruts masques dans cette sortie.'
)

$service = Invoke-Tp5Token -Form @{
    grant_type = 'client_credentials'
    client_id = 'tp5-client'
    client_secret = $secret
}
$serviceJwt = Read-Tp5Jwt $service.access_token
Confirm-Tp5 ($serviceJwt.payload.preferred_username -eq 'service-account-tp5-client') 'Compte de service inattendu'
Confirm-Tp5 (-not $service.PSObject.Properties['refresh_token']) 'Refresh token inattendu'
Write-Tp5Evidence '09_client_credentials' @(
    "POST $script:Tp5Oidc/token"
    'grant_type=client_credentials, client_id=tp5-client, client_secret=[masque]'
    "HTTP 200 | access token de type $($serviceJwt.payload.typ)"
    ''
    "preferred_username : $($serviceJwt.payload.preferred_username)"
    "azp : $($serviceJwt.payload.azp)"
    "realm_access.roles : $($serviceJwt.payload.realm_access.roles -join ', ')"
    "exp - iat : $($serviceJwt.payload.exp - $serviceJwt.payload.iat) s"
    'Aucun refresh token dans la reponse.'
)
