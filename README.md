# ActiveDirectory

PowerShell scripts for common Active Directory, Microsoft Teams, KnowBe4, and ServiceDesk Plus user administration tasks.

![ActiveDirectory repo icon](assets/repo-icon.png)

Repository social preview image: [`assets/repo-social-preview.jpg`](assets/repo-social-preview.jpg)

## Scripts

| Script | Purpose |
| --- | --- |
| `Get-UserTeamsChannels.ps1` | Lists the Teams and channels visible to a specific user. |
| `Set-OuUsersManager.ps1` | Replaces an old AD manager with a new AD manager for users in a specific OU after preview and confirmation. |
| `Export-KnowBe4Managers.ps1` | Exports a KnowBe4 manager CSV for users in a specific OU. |
| `Set-ServiceDeskPlusDepartmentManager.ps1` | Updates the Service Desk Plus reporting manager for users in a specific department after preview and confirmation. |

## Requirements

- Windows PowerShell or PowerShell 7+
- Active Directory PowerShell module for AD scripts
- MicrosoftTeams PowerShell module for Teams channel lookup
- Network/API access and a technician key for Service Desk Plus API updates

Run scripts from a PowerShell session with permissions appropriate to the target system.

## Active Directory Manager Update

Updates users in an OU whose current manager matches `OldMangerUpn`, setting their manager to `NewManagerUpn`.

```powershell
.\Set-OuUsersManager.ps1 `
  -OldMangerUpn "old.manager@domain.com" `
  -NewManagerUpn "new.manager@domain.com" `
  -Ou "OU=Users,DC=domain,DC=com"
```

The script previews proposed changes and only applies them after you type `APPLY`.

## KnowBe4 Manager Export

Exports a CSV suitable for KnowBe4 manager imports.

```powershell
.\Export-KnowBe4Managers.ps1 `
  -Ou "OU=Users,DC=domain,DC=com" `
  -OutputPath ".\KnowBe4-ManagerExport.csv"
```

The CSV includes:

- `Email`
- `Manager Email`
- `Manager Name`

By default, disabled users and users without manager details are skipped.

Optional switches:

```powershell
-IncludeDisabledUsers
-IncludeUsersWithoutManager
```

The default export file, `KnowBe4-ManagerExport.csv`, is ignored by Git.

## Microsoft Teams Channel Lookup

Lists Teams channels available to a user, including standard channels and private/shared channels where the user is a member.

```powershell
.\Get-UserTeamsChannels.ps1 -UserUpn "user@domain.com"
```

The script installs and imports the `MicrosoftTeams` module for the current user, then prompts for Teams authentication.

## Service Desk Plus Department Manager Update

Updates the Service Desk Plus `reporting_to` value for users in a department.

```powershell
.\Set-ServiceDeskPlusDepartmentManager.ps1 `
  -BaseUrl "https://servicedesk.domain.com" `
  -TechnicianKey "your-technician-key" `
  -DepartmentName "Finance" `
  -ManagerEmail "manager@domain.com"
```

The script previews proposed changes and only applies them after you type `APPLY`.

Optional parameters:

```powershell
-RowCount 100
-DelaySeconds 1
```

## Notes

- Prefer updating manager data in the source directory and syncing downstream tools when possible.
- Use direct Service Desk Plus API updates when a reimport does not update the reporting manager field.
- Review script output before confirming changes in production.
