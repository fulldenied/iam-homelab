# Cheat sheet: Azure CLI, PowerShell and Active Directory

Every command used in [Lab 1](../lab1-active-directory/README.md), grouped by what it's for. Each one was run in the lab, so the examples use the lab's names (`homelab.internal`, `dc01`, `rg-lab1`).

**Legend:** 🟢 only reads, never changes anything · 🟠 changes something, so try it with `-WhatIf` first when the command supports it

**Where to run it:** 💻 Terminal on your own computer · 🖥️ PowerShell on the domain controller

---

## How to read a PowerShell command

| Piece | Example | What it means |
|---|---|---|
| Verb-Noun | `Get-ADUser` | `Get-` only reads. `New-`, `Set-`, `Add-`, `Remove-` change things |
| `-Filter *` | `Get-ADUser -Filter *` | `*` alone means "all of them" |
| Wildcard | `-Filter 'Name -like "GRP-*"'` | Inside a pattern, `*` means "anything": names that start with `GRP-` |
| Pipeline `\|` | `... \| Select-Object Name` | Sends the result of one command to the next |
| `Select-Object` | `Select-Object Name, Enabled` | Keeps only the columns you care about |
| `-WhatIf` | `New-ADGroup ... -WhatIf` | Shows what it would do, without doing it |
| Distinguished name | `OU=Sales,DC=homelab,DC=internal` | An object's full address in AD, read right to left |
| `CN=` | `CN=Maya Torres` | Common name: the object's own name (a user, group or computer). `OU=` is an organizational unit, `DC=` a piece of the domain name |
| `.\` | `.\New-LabUsers.ps1` | "In the folder I'm in". A new PowerShell window starts in `C:\Windows\system32` |

---

## 1. Azure: build and run the VM (Azure CLI) 💻

| | Command | What it does |
|---|---|---|
| 🟢 | `az login` | Signs in to Azure from the terminal. Never share its output: it shows subscription and tenant IDs |
| 🟠 | `az group create --name rg-lab1 --location southcentralus` | Creates the resource group, the folder that holds the lab's resources |
| 🟢 | `az vm list-skus --location centralus --size Standard_D2 --output table` | Lists the VM sizes available to your subscription in a region |
| 🟢 | `az vm image list-skus --location centralus --publisher MicrosoftWindowsServer --offer WindowsServer --output table` | Lists the Windows Server images you can use |
| 🟠 | `az vm create --resource-group rg-lab1 --name dc01 --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-g2:latest --size Standard_D2s_v7 --location centralus --admin-username <admin> --nsg-rule NONE` | Creates the VM with no inbound ports open. It asks for the password at the prompt |
| 🟠 | `az vm auto-shutdown --resource-group rg-lab1 --name dc01 --time 0300 --location centralus` | Turns the VM off every day. The time is in UTC: 03:00 UTC is 9:00 pm US Central time (CST) |
| 🟠 | `az vm start --resource-group rg-lab1 --name dc01` | Starts the VM |
| 🟠 | `az vm deallocate --resource-group rg-lab1 --name dc01` | Stops it and releases the hardware, so compute stops costing money |
| 🟢 | `az vm show -d --resource-group rg-lab1 --name dc01 --query powerState --output tsv` | Shows whether the VM is running or deallocated |
| 🟠 | `az network nsg rule create --resource-group rg-lab1 --nsg-name dc01NSG --name Allow-RDP-MyIP --priority 1000 --direction Inbound --access Allow --protocol Tcp --source-address-prefixes <my-public-ip>/32 --destination-port-ranges 3389` | Opens RDP (TCP 3389) only for your public IP |
| 🟠 | `az network nic ip-config update --resource-group rg-lab1 --nic-name dc01VMNic --name ipconfigdc01 --private-ip-address <current-private-ip>` | Makes the VM's private IP static, which a domain controller needs |

---

## 2. Turn the server into a domain controller 🖥️

| | Command | What it does |
|---|---|---|
| 🟠 | `Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools` | Installs the AD DS role and its consoles. It doesn't create a domain yet |
| 🟠 | `Install-ADDSForest -DomainName "homelab.internal" -DomainNetbiosName "HOMELAB" -InstallDns -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password")` | Promotes the server: creates the forest, the domain, the AD database and DNS, then restarts |
| 🟢 | `net share` | Lists the folders this computer shares. On a DC you should see `SYSVOL` and `NETLOGON` |
| 🟢 | `Get-Service NTDS, DNS, Netlogon, DFSR, Kdc \| Select-Object Name, Status, DisplayName` | Checks the services that make the server a DC: AD database, DNS, Netlogon, SYSVOL replication and Kerberos |

---

## 3. Look around Active Directory 🖥️

| | Command | What it does |
|---|---|---|
| 🟢 | `Get-ADOrganizationalUnit -Filter * \| Select-Object Name, DistinguishedName` | Lists every OU with its full address |
| 🟢 | `Get-ADGroup -Filter 'Name -like "GRP-*"' \| Select-Object Name, GroupScope, GroupCategory` | Lists the groups that follow the `GRP-` naming convention, with their scope and type |
| 🟢 | `Get-ADUser -Filter * \| Select-Object Name, Enabled` | Lists every user account and whether it's enabled |
| 🟢 | `(Get-ADUser -Filter * -SearchBase "OU=Sales,DC=homelab,DC=internal").Count` | Counts the users inside one OU |
| 🟢 | `(Get-ADGroupMember GRP-IT).Count` | Counts the members of a group |

---

## 4. Create things in Active Directory 🖥️

| | Command | What it does |
|---|---|---|
| 🟠 | `New-ADOrganizationalUnit -Name "Sales" -Path "DC=homelab,DC=internal"` | Creates an OU, protected from accidental deletion by default |
| 🟠 | `New-ADGroup -Name "GRP-IT-Admins" -GroupScope Global -GroupCategory Security -Path "OU=IT,DC=homelab,DC=internal" -WhatIf` | Creates a global security group. Run it with `-WhatIf` first, then without it |
| 🟠 | `.\New-LabUsers.ps1 -WhatIf` then `.\New-LabUsers.ps1` | Creates users in bulk from a CSV. See [the script](../lab1-active-directory/scripts/New-LabUsers.ps1) and its [CSV](../lab1-active-directory/scripts/users.csv) |
| 🟠 | `Add-ADGroupMember -Identity GRP-Sales -Members obennett` | Adds a user to a group |

**The pattern behind almost every admin script:**

```powershell
$users = Import-Csv -Path C:\Lab\users.csv     # 1. read the data
foreach ($u in $users) {                       # 2. go through each row
    New-ADUser -Name "$($u.FirstName) $($u.LastName)" -SamAccountName $u.SamAccountName   # 3. one action per row
}
```

---

## 5. Password policy and account lockouts 🖥️

| | Command | What it does |
|---|---|---|
| 🟢 | `Get-ADDefaultDomainPasswordPolicy` | Shows the domain's password and lockout settings. `LockoutThreshold 0` means accounts never lock |
| 🟠 | `gpupdate /force` | Applies Group Policy changes now, instead of waiting for the next refresh (every 5 minutes on a DC) |
| 🟢 | `Search-ADAccount -LockedOut \| Select-Object Name, SamAccountName` | Lists every locked-out account |
| 🟢 | `Get-ADUser obennett -Properties LockedOut, BadLogonCount \| Select-Object Name, LockedOut, BadLogonCount` | Shows whether one user is locked and how many bad attempts they have |
| 🟢 | `Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4740} -MaxEvents 1 \| Format-List TimeCreated, Message` | Finds the most recent lockout event (4740). Its **Caller Computer Name** tells you which computer sent the bad passwords |
| 🟠 | `Unlock-ADAccount obennett` | Unlocks a user. The GUI way: Properties → Account → Unlock account |
| 🟠 | `runas /user:HOMELAB\obennett cmd` | Tries to start a program as another user. Used in the lab to type wrong passwords on purpose. **Only in the regular console:** PowerShell ISE can't run programs that ask you to type something |

---

## 6. Joiner, mover and leaver 🖥️

| | Command | What it does |
|---|---|---|
| 🟠 | `New-ADUser -Name "Maya Torres" -SamAccountName mtorres -Path "OU=IT,DC=homelab,DC=internal" -Title "Help Desk Technician" -Department IT -Manager kwatanabe ...` | Joiner: creates a user with title, department and manager. Full command in [Lab 1, Part 8](../lab1-active-directory/NOTES.md#part-8-joiner-mover-and-leaver) |
| 🟢 | `Get-ADUser mtorres -Properties Title, Department, Manager \| Select-Object Name, Title, Department, Manager` | Shows a user's job info. Properties outside the default set need `-Properties` |
| 🟢 | `Get-ADUser kwatanabe -Properties DirectReports \| Select-Object -ExpandProperty DirectReports` | Lists everyone who reports to a manager. AD fills this list from each employee's Manager field |
| 🟠 | `Set-ADUser lala -SamAccountName jperez -UserPrincipalName "jperez@homelab.internal"` | Mover: renames a user's logon names. The CN, groups and SID stay the same |
| 🟠 | `Get-ADUser hcole \| Move-ADObject -TargetPath "OU=IT,DC=homelab,DC=internal"` | Mover: moves a user to another OU. Changes where the account lives, **not** its groups or department |
| 🟠 | `Set-ADUser hcole -Title "Help Desk Technician" -Department IT -Manager kwatanabe` | Mover: updates job details, the Organization tab in the GUI |
| 🟠 | `Remove-ADGroupMember -Identity GRP-Sales -Members hcole -Confirm:$false` | Removes a user from a group. It asks "Are you sure?" unless you add `-Confirm:$false` |
| 🟢 | `Get-ADUser hcole -Properties Title, Department, Manager, MemberOf \| Select-Object Name, Title, Department, Manager, DistinguishedName, MemberOf` | Checks a mover in one go: where the user lives, job details and groups |
| 🟠 | `Disable-ADAccount lcarter` | Leaver: disables an account. It stays disabled until an admin runs `Enable-ADAccount`. A lockout is different: it ends by itself |
| 🟢 | `Get-ADPrincipalGroupMembership lcarter \| Select-Object Name` | Every group a user is in, including the primary group (Domain Users) that MemberOf leaves out |
| 🟠 | `C:\Lab\Disable-LabLeaver.ps1 -SamAccountName mhale -WhatIf` | Offboards a leaver with [the lab script](../lab1-active-directory/scripts/Disable-LabLeaver.ps1): disable, record why, remove groups, move to Leavers. `-WhatIf` first, then without it |

**A leaver, in order:** disable (cuts access at once), record why, remove the groups, move to Leavers. Disable, don't delete: disabling can be undone.

**A mover has three parts:** the OU (where the account lives), the job details (title, department, manager) and the groups (add the new ones **and** remove the old ones). Moving the account alone changes none of the others.

---

## 7. Tailscale and the domain-joined client

| | Command | Where | What it does |
|---|---|---|---|
| 🟠 | `tailscale set --accept-dns=false --advertise-routes=10.0.0.4/32` | 🖥️ dc01 | Offers dc01's Azure address to the tailnet (one address only) and keeps Tailscale away from the DC's DNS. The route still needs approval in the admin console |
| 🟢 | `tailscale ip -4` | 🖥️ dc01 or the VM | Shows the device's tailnet address (`100.x.x.x`) |
| 🟢 | `Resolve-DnsName dc01.homelab.internal` | Windows 11 VM | Asks DNS for dc01's address |
| 🟢 | `Resolve-DnsName _ldap._tcp.dc._msdcs.homelab.internal -Type SRV` | Windows 11 VM | Asks where the domain's controllers are, the question every computer asks before joining or signing in |
| 🟢 | `Test-NetConnection 10.0.0.4 -Port 389` | Windows 11 VM | Checks that the VM reaches dc01 on LDAP. `InterfaceAlias : Tailscale` shows it went through the tunnel |
| 🟢 | `whoami` | Windows 11 VM | Shows who you're signed in as: `homelab\mtorres` means a domain account |

---

## 8. Files and folders 🖥️

| | Command | What it does |
|---|---|---|
| 🟠 | `cd C:\Lab` | Moves you into a folder, so `.\` points there |
| 🟢 | `Get-ChildItem C:\Lab \| Select-Object Name` | Shows the real names of the files, including the extension |
| 🟠 | `Rename-Item C:\Lab\New-LabUsers.ps1.txt New-LabUsers.ps1` | Renames a file. Here it removed the `.txt` Notepad had added |

---

## Habits that save you

- **Read a script before you run it.** If you can't say what each part does, don't run it yet.
- **`-WhatIf` first** for anything that changes the domain. On someone else's script, look for `SupportsShouldProcess` at the top first; without it, `-WhatIf` can be ignored.
- **Save scripts with the name in quotes** (`"Name.ps1"`) in any Save As window, or save them from PowerShell ISE. Otherwise Notepad adds `.txt` and PowerShell can't find the script.
- **Guess before you run.** Write down what you expect a command to show, then compare. The surprises are what you learn.
- **Never put passwords, subscription IDs, tenant IDs or public IPs** in scripts, screenshots or a repo.
- **Deallocate the VM** when you're done, so it stops costing money.
