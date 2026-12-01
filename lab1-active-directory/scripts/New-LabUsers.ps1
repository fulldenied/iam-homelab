<#
.SYNOPSIS
    Creates lab users in homelab.internal from a CSV file.

.DESCRIPTION
    For each row in the CSV, creates an enabled user in the OU from the OU column,
    sets a temporary password that must be changed at first sign-in, and adds the
    user to the group from the Group column. Users that already exist are skipped,
    so the script is safe to run more than once.

.EXAMPLE
    .\New-LabUsers.ps1 -WhatIf     # shows what it would do, changes nothing
    .\New-LabUsers.ps1             # creates the users
#>

# ---------------------------------------------------------------------------
# HOW TO READ THIS SCRIPT
# Most admin scripts follow the same three pieces:
#   1. Read the data        -> Import-Csv
#   2. Go through each row  -> foreach
#   3. Do one action per row -> New-ADUser, then Add-ADGroupMember
# Everything else is there for safety: -WhatIf, skipping users who already
# exist, and keeping the password out of the file.
#
# The block between <# and #> above is "comment-based help". It's what
# Get-Help .\New-LabUsers.ps1 shows.
# ---------------------------------------------------------------------------

# [CmdletBinding(SupportsShouldProcess)] turns this script into an "advanced
# script" and gives it the -WhatIf and -Confirm parameters for free. Without
# this line, -WhatIf could be silently ignored and the script would run for real.
# When you run it with -WhatIf, $WhatIfPreference becomes $true, and every
# cmdlet inside that supports -WhatIf (New-ADUser does) only reports what it
# would do.
[CmdletBinding(SupportsShouldProcess)]
param(
    # Where the CSV lives. You can point to another file with:
    #   .\New-LabUsers.ps1 -CsvPath D:\other.csv
    [string]$CsvPath = "C:\Lab\users.csv"
)

# Loads the Active Directory cmdlets (New-ADUser, Get-ADUser, Add-ADGroupMember...).
# On a domain controller they're installed with the AD DS management tools.
Import-Module ActiveDirectory

# Written once here and reused below:
#   $domain   builds each user's sign-in name: obennett@homelab.internal
#   $domainDN builds the OU path: OU=Sales,DC=homelab,DC=internal
$domain   = "homelab.internal"
$domainDN = "DC=homelab,DC=internal"

# DISSECT #1: where does the password come from?
# Read-Host asks for it when the script runs, so it's typed at the prompt and
# never written in this file. Scripts end up in GitHub, shared folders and other
# people's hands. -AsSecureString hides what you type and keeps it encrypted in
# memory. Every user gets this same temporary password and must change it at
# first sign-in (see -ChangePasswordAtLogon below).
$password = Read-Host -AsSecureString "Temporary password for the new users"

# Import-Csv turns each row of the CSV into an object whose properties are the
# column names. That's why $u.FirstName works: there's a FirstName column.
$users = Import-Csv -Path $CsvPath

# $u is the current row. The block between { } runs once per user.
foreach ($u in $users) {

    # DISSECT #3: for a Sales row, $ouPath becomes
    #   OU=Sales,DC=homelab,DC=internal
    # That's the distinguished name of the OU, its full "route" in AD,
    # read right to left: domain homelab.internal, then OU Sales.
    $ouPath = "OU=$($u.OU),$domainDN"

    # DISSECT #2: what happens if you run the script twice?
    # Get-ADUser looks for someone with this logon name. If it finds them, the
    # script prints a warning and "continue" jumps to the next row. Nobody is
    # created twice or replaced, so the script is safe to run again. That's also
    # how you add a new hire later: add one row and run it; it skips everyone else.
    if (Get-ADUser -Filter "SamAccountName -eq '$($u.SamAccountName)'") {
        Write-Warning "$($u.SamAccountName) already exists. Skipping."
        continue
    }

    # Creates the account. Each parameter is a field from the New User wizard:
    #   -Name                  the name shown in Active Directory Users and Computers
    #   -GivenName / -Surname  first and last name
    #   -SamAccountName        the logon name (HOMELAB\obennett)
    #   -UserPrincipalName     the sign-in name in email format (obennett@homelab.internal)
    #   -Department            fills the Department field on the Organization tab
    #   -Path                  the OU where the account is created
    #   -AccountPassword       the temporary password from Read-Host
    #   -ChangePasswordAtLogon the user must pick their own password at first sign-in
    #   -Enabled               the account can sign in right away
    # The backtick (`) at the end of each line means "this command continues on
    # the next line". It must be the very last character: a space or a comment
    # after it breaks the command.
    New-ADUser `
        -Name "$($u.FirstName) $($u.LastName)" `
        -GivenName $u.FirstName `
        -Surname $u.LastName `
        -SamAccountName $u.SamAccountName `
        -UserPrincipalName "$($u.SamAccountName)@$domain" `
        -Department $u.Department `
        -Path $ouPath `
        -AccountPassword $password `
        -ChangePasswordAtLogon $true `
        -Enabled $true

    # DISSECT #4: why this if block?
    # With -WhatIf, New-ADUser above doesn't really create the user. If the script
    # then ran Add-ADGroupMember, it would try to add someone who doesn't exist
    # and throw an error. So in dry-run mode it only prints what it would add.
    if ($WhatIfPreference) {
        Write-Host "What if: would add $($u.FirstName) $($u.LastName) ($($u.SamAccountName)) to $($u.Group)"
    }
    else {
        Add-ADGroupMember -Identity $u.Group -Members $u.SamAccountName

        # Inside double quotes, $variable is replaced with its value, but to read a
        # property like $u.FirstName you need $( ). Without it, PowerShell prints
        # the whole $u object followed by the text ".FirstName".
        Write-Host "Created $($u.FirstName) $($u.LastName) ($($u.SamAccountName)) in $($u.OU) and added to $($u.Group)"
    }
}
