[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BaseUrl,

    [Parameter(Mandatory = $true)]
    [string]$TechnicianKey,

    [Parameter(Mandatory = $true)]
    [string]$DepartmentName,

    [Parameter(Mandatory = $true)]
    [string]$ManagerEmail,

    [int]$RowCount = 100,

    [int]$DelaySeconds = 1
)

$BaseUrl = $BaseUrl.TrimEnd("/")

function Invoke-ServiceDeskPlusApi {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet("GET", "PUT")]
        [string]$Method,

        [Parameter(Mandatory = $true)]
        [string]$Path,

        [hashtable]$InputData
    )

    $headers = @{
        Accept = "application/vnd.manageengine.sdp.v3+json"
    }

    $uri = "$BaseUrl$Path"
    $body = @{
        TECHNICIAN_KEY = $TechnicianKey
    }

    if ($InputData) {
        $body.input_data = $InputData | ConvertTo-Json -Depth 10 -Compress
    }

    if ($Method -eq "GET") {
        $queryParts = @()

        foreach ($key in $body.Keys) {
            $encodedKey = [System.Uri]::EscapeDataString($key)
            $encodedValue = [System.Uri]::EscapeDataString([string]$body[$key])
            $queryParts += "$encodedKey=$encodedValue"
        }

        $uri = "$uri`?$($queryParts -join '&')"

        return Invoke-RestMethod `
            -Method Get `
            -Uri $uri `
            -Headers $headers
    }

    return Invoke-RestMethod `
        -Method $Method `
        -Uri $uri `
        -Headers $headers `
        -Body $body `
        -ContentType "application/x-www-form-urlencoded"
}

function Get-ServiceDeskPlusUsers {
    $users = @()
    $startIndex = 1

    do {
        $inputData = @{
            list_info = @{
                start_index = $startIndex
                row_count = $RowCount
                sort_field = "name"
                sort_order = "asc"
                get_total_count = $true
            }
            fields_required = @(
                "id",
                "name",
                "email_id",
                "department",
                "reporting_to"
            )
        }

        $response = Invoke-ServiceDeskPlusApi `
            -Method GET `
            -Path "/api/v3/users" `
            -InputData $inputData

        if ($response.users) {
            $users += $response.users
        }

        $hasMoreRows = $response.list_info.has_more_rows
        $startIndex += $RowCount
    } while ($hasMoreRows)

    return $users
}

Write-Host "Loading ServiceDesk Plus users..."
$users = Get-ServiceDeskPlusUsers

$manager = $users |
    Where-Object { $_.email_id -and $_.email_id.Equals($ManagerEmail, [System.StringComparison]::OrdinalIgnoreCase) } |
    Select-Object -First 1

if (-not $manager) {
    throw "No ServiceDesk Plus user was found with manager email '$ManagerEmail'."
}

$departmentUsers = $users |
    Where-Object {
        $_.department -and
        $_.department.name -and
        $_.department.name.Equals($DepartmentName, [System.StringComparison]::OrdinalIgnoreCase)
    }

$proposedChanges = foreach ($user in $departmentUsers) {
    if ($user.id -eq $manager.id) {
        continue
    }

    if ($user.reporting_to -and $user.reporting_to.id -eq $manager.id) {
        continue
    }

    [pscustomobject]@{
        Name           = $user.name
        Email          = $user.email_id
        Department     = $user.department.name
        CurrentManager = $user.reporting_to.name
        NewManager     = $manager.name
        UserId         = $user.id
    }
}

if (-not $proposedChanges) {
    Write-Host "No changes proposed. No users in '$DepartmentName' need manager '$($manager.name) <$($manager.email_id)>'."
    return
}

Write-Host ""
Write-Host "Proposed ServiceDesk Plus manager update:"
Write-Host "Department: $DepartmentName"
Write-Host "New manager: $($manager.name) <$($manager.email_id)>"
Write-Host ""

$proposedChanges |
    Sort-Object Name, Email |
    Select-Object Name, Email, Department, CurrentManager, NewManager |
    Format-Table -AutoSize

Write-Host ""
$confirmation = Read-Host "Apply these $($proposedChanges.Count) change(s)? Type APPLY to continue, or anything else to cancel"

if ($confirmation -ne "APPLY") {
    Write-Host "Cancelled. No changes were made."
    return
}

foreach ($change in $proposedChanges) {
    $inputData = @{
        user = @{
            reporting_to = @{
                id = $manager.id
            }
        }
    }

    Invoke-ServiceDeskPlusApi `
        -Method PUT `
        -Path "/api/v3/users/$($change.UserId)" `
        -InputData $inputData |
        Out-Null

    Write-Host "Updated $($change.Name) <$($change.Email)>."

    if ($DelaySeconds -gt 0) {
        Start-Sleep -Seconds $DelaySeconds
    }
}

Write-Host "Applied $($proposedChanges.Count) ServiceDesk Plus manager update(s)."
