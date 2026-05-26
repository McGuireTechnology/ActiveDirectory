[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$OldMangerUpn,

    [Parameter(Mandatory = $true)]
    [string]$NewManagerUpn,

    [Parameter(Mandatory = $true)]
    [string]$Ou
)

Import-Module ActiveDirectory

$oldManager = Get-ADUser `
    -Filter "UserPrincipalName -eq '$OldMangerUpn'" `
    -Properties DisplayName, DistinguishedName, UserPrincipalName

if (-not $oldManager) {
    throw "No Active Directory user was found with old manager UPN '$OldMangerUpn'."
}

$newManager = Get-ADUser `
    -Filter "UserPrincipalName -eq '$NewManagerUpn'" `
    -Properties DisplayName, DistinguishedName, UserPrincipalName

if (-not $newManager) {
    throw "No Active Directory user was found with new manager UPN '$NewManagerUpn'."
}

if ($oldManager.DistinguishedName -eq $newManager.DistinguishedName) {
    throw "Old manager and new manager are the same account."
}

$targetOu = Get-ADOrganizationalUnit -Identity $Ou -ErrorAction Stop

$users = Get-ADUser `
    -Filter * `
    -SearchBase $targetOu.DistinguishedName `
    -SearchScope Subtree `
    -Properties DisplayName, UserPrincipalName, Manager

$proposedChanges = foreach ($user in $users) {
    if ($user.DistinguishedName -eq $newManager.DistinguishedName) {
        continue
    }

    if ($user.Manager -ne $oldManager.DistinguishedName) {
        continue
    }

    [pscustomobject]@{
        Name              = $user.DisplayName
        UserPrincipalName = $user.UserPrincipalName
        OldManager        = $oldManager.UserPrincipalName
        NewManager        = $newManager.UserPrincipalName
        DistinguishedName = $user.DistinguishedName
    }
}

if (-not $proposedChanges) {
    Write-Host "No changes proposed. No users in the OU currently report to '$OldMangerUpn'."
    return
}

Write-Host ""
Write-Host "Proposed manager update:"
Write-Host "OU: $($targetOu.DistinguishedName)"
Write-Host "Old manager: $($oldManager.DisplayName) <$($oldManager.UserPrincipalName)>"
Write-Host "New manager: $($newManager.DisplayName) <$($newManager.UserPrincipalName)>"
Write-Host ""

$proposedChanges |
    Sort-Object Name, UserPrincipalName |
    Select-Object Name, UserPrincipalName, OldManager, NewManager |
    Format-Table -AutoSize

Write-Host ""
$confirmation = Read-Host "Apply these $($proposedChanges.Count) change(s)? Type APPLY to continue, or anything else to cancel"

if ($confirmation -ne "APPLY") {
    Write-Host "Cancelled. No changes were made."
    return
}

foreach ($change in $proposedChanges) {
    Set-ADUser -Identity $change.DistinguishedName -Manager $newManager.DistinguishedName
}

Write-Host "Applied $($proposedChanges.Count) manager update(s)."
