[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Ou,

    [string]$OutputPath = ".\KnowBe4-ManagerExport.csv",

    [switch]$IncludeDisabledUsers,

    [switch]$IncludeUsersWithoutManager
)

Import-Module ActiveDirectory

$targetOu = Get-ADOrganizationalUnit -Identity $Ou -ErrorAction Stop

$userFilter = if ($IncludeDisabledUsers) {
    "*"
}
else {
    "Enabled -eq 'True'"
}

$users = Get-ADUser `
    -Filter $userFilter `
    -SearchBase $targetOu.DistinguishedName `
    -SearchScope Subtree `
    -Properties Mail, UserPrincipalName, Manager

$managerCache = @{}
$skippedUsers = @()

$exportRows = foreach ($user in $users) {
    $userEmail = if ($user.Mail) {
        $user.Mail
    }
    else {
        $user.UserPrincipalName
    }

    if (-not $userEmail) {
        $skippedUsers += [pscustomobject]@{
            Name              = $user.Name
            UserPrincipalName = $user.UserPrincipalName
            Reason            = "User does not have mail or userPrincipalName populated."
        }

        continue
    }

    $managerEmail = $null
    $managerName = $null

    if ($user.Manager) {
        if (-not $managerCache.ContainsKey($user.Manager)) {
            $manager = Get-ADUser `
                -Identity $user.Manager `
                -Properties DisplayName, Mail, UserPrincipalName

            $managerCache[$user.Manager] = [pscustomobject]@{
                Email = if ($manager.Mail) {
                    $manager.Mail
                }
                else {
                    $manager.UserPrincipalName
                }
                Name = $manager.DisplayName
            }
        }

        $managerEmail = $managerCache[$user.Manager].Email
        $managerName = $managerCache[$user.Manager].Name
    }

    if (-not $managerEmail -and -not $IncludeUsersWithoutManager) {
        $skippedUsers += [pscustomobject]@{
            Name              = $user.Name
            UserPrincipalName = $user.UserPrincipalName
            Reason            = "User does not have a manager with mail or userPrincipalName populated."
        }

        continue
    }

    [pscustomobject]@{
        Email           = $userEmail
        "Manager Email" = $managerEmail
        "Manager Name"  = $managerName
    }
}

if (-not $exportRows) {
    Write-Host "No KnowBe4 manager rows were exported from '$($targetOu.DistinguishedName)'."

    if ($skippedUsers) {
        Write-Host ""
        Write-Host "Skipped users:"
        $skippedUsers | Format-Table -AutoSize
    }

    return
}

$resolvedOutputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
$outputDirectory = Split-Path -Path $resolvedOutputPath -Parent

if ($outputDirectory -and -not (Test-Path -Path $outputDirectory)) {
    New-Item -Path $outputDirectory -ItemType Directory -Force | Out-Null
}

$exportRows |
    Sort-Object Email |
    Export-Csv -Path $resolvedOutputPath -NoTypeInformation -Encoding UTF8

Write-Host "Exported $($exportRows.Count) KnowBe4 manager row(s) to '$resolvedOutputPath'."

if ($skippedUsers) {
    Write-Host ""
    Write-Host "Skipped $($skippedUsers.Count) user(s):"
    $skippedUsers | Format-Table -AutoSize
}
