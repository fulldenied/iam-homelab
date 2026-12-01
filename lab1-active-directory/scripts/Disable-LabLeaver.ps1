<#
.SYNOPSIS
    Offboards a leaver: disables the account, records why, removes their groups
    and moves them to the Leavers OU.

.DESCRIPTION
    The leaver process from Lab 1, Part 6, in the order an IAM analyst does it:
      1. Disable the account first, because that cuts access right away.
      2. Record why, in the Description.
      3. Remove every group in MemberOf. The primary group (Domain Users)
         isn't in MemberOf, so it stays.
      4. Move the account to the Leavers OU last, as the sign the work is done.
    The account is disabled, not deleted: disabling can be undone, deleting can't.

.PARAMETER SamAccountName
    The leaver's logon name, for example mhale. It's the only thing you give
    the script: it looks up everything else.

.EXAMPLE
    .\Disable-LabLeaver.ps1 -SamAccountName mhale -WhatIf
    Shows what would change, without changing anything.

.EXAMPLE
    .\Disable-LabLeaver.ps1 -SamAccountName mhale
    Offboards Marcus Hale for real.

.NOTES
    Lab 1, Part 6 (Nov 25, 2026). Built from the commands used by hand for the
    joiner and mover. Run it on the domain controller, in PowerShell as an
    administrator.
#>

# HOW TO READ THIS SCRIPT
# You give it one thing: -SamAccountName. Step 1 looks up that account and
# keeps it in $user. The foreach puts each of the user's groups in $group, one
# at a time. Every AD cmdlet below honors -WhatIf, because of
# SupportsShouldProcess on the next line.

[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]          # leave it out and PowerShell asks for it
    [string]$SamAccountName
)
Import-Module ActiveDirectory

$leaversOU = "OU=Leavers,DC=homelab,DC=internal"   # where leavers go
$today     = Get-Date -Format "MM/dd/yyyy"         # for example 11/25/2026

# 1. Get the user, including the groups they're in
$user = Get-ADUser $SamAccountName -Properties MemberOf

# 2. Disable the account (first: it cuts access right away).
#    Disabled is not locked: a lockout ends by itself after the lockout
#    duration (15 minutes here); a disabled account stays disabled until an
#    admin runs Enable-ADAccount.
Disable-ADAccount $user

# 3. Record why, in the Description. $today is a plain variable, so it goes
#    straight inside the quotes; a property like $user.Name would need $( ).
Set-ADUser $user -Description "Disabled $today - left the company"

# 4. Remove every group the user is in. -Confirm:$false stops it asking
#    "Are you sure?" once per group. -WhatIf shows this as a change to the
#    group, because the member list lives on the group.
foreach ($group in $user.MemberOf) {
    Remove-ADGroupMember -Identity $group -Members $user -Confirm:$false
}

# 5. Move the user to Leavers (last)
$user | Move-ADObject -TargetPath $leaversOU

# Report. Write-Host doesn't know about -WhatIf, so the script checks
# $WhatIfPreference itself. (Added after the lab run: the first version said
# "Offboarded" even during -WhatIf.)
if ($WhatIfPreference) {
    Write-Host "What if: no changes made. Would offboard $($user.Name): disable, remove $($user.MemberOf.Count) group(s), move to Leavers"
} else {
    Write-Host "Offboarded $($user.Name): disabled, $($user.MemberOf.Count) group(s) removed, moved to Leavers"
}
