# Lab 1: Active Directory in Azure

**English** · [Español](README.es.md)

![Identity Lab 01: a Windows 11 VM at home signs in to homelab.internal over Tailscale; joiner, mover and leaver across 28 lab accounts](screenshots/00-cover.jpg)

## About 15 hours to build it yourself

Ten sessions of about 1.5 hours. Azure cost me $11.79. You'll need a Mac with Apple silicon, VMware Fusion Pro (free), an Azure free account and Tailscale (free).

Build a small company's identity setup from scratch: a domain controller in Azure, 28 user accounts managed with PowerShell, and a Windows 11 computer at home that joins the domain. Here's the step-by-step.

![How it works: the Windows 11 VM on a MacBook signs in to dc01 in Azure over Tailscale, admin access to dc01 is by Remote Desktop, and the domain homelab.internal has Sales (14), IT (12) and Leavers (2 disabled)](screenshots/00-how-it-works.jpg)

Want the long version, with my guesses, what went wrong and why each choice? It's in [NOTES.md](NOTES.md).

**Contents:** [1. Windows 11 VM](#1-a-windows-11-vm-on-the-mac) · [2. Azure and the CLI](#2-azure-account-budget-and-the-cli) · [3. The server](#3-the-domain-controller-vm) · [4. Promote it](#4-rdp-and-promotion-to-domain-controller) · [5. OUs and groups](#5-ous-and-groups) · [6. 25 users from a CSV](#6-25-users-from-a-csv) · [7. Lockout policy](#7-lockout-policy) · [8. Joiner, mover, leaver](#8-joiner-mover-and-leaver) · [9. Tailscale](#9-tailscale-between-home-and-azure) · [10. Join and sign in](#10-join-the-domain-and-sign-in) · [Every session](#every-session)

## 1. A Windows 11 VM on the Mac

This VM is the employee's computer. The server goes in Azure because a Mac with Apple silicon can only run Arm systems, and Windows Server only comes for x64.

1. Download **VMware Fusion Pro** from the Broadcom Support Portal and install it. No license key needed.

   ![About VMware Fusion: Professional 26H1u1](screenshots/p01-01-fusion-version.png)

2. **File → New → Get Windows from Microsoft** → Windows 11. Fusion downloads the Arm version for you.
3. When it asks about encryption, choose **Only the files needed to support a TPM**. Save that password in your password manager.

   ![Encryption settings: only the files needed to support a virtual TPM are encrypted](screenshots/p01-02-tpm-encryption.png)

4. Install **Windows 11 Pro**. Home can't join a domain. If setup gets stuck at "Let's connect you to a network", run Virtual Machine → Install VMware Tools, then **Install driver** → the Tools drive → `vmxnet3`.

   ![The VM's General settings: Windows 11 Pro, 64-bit, created Nov 12, 2026](screenshots/p01-03-windows-11-pro.png)

5. Install **VMware Tools** (Virtual Machine → Install VMware Tools) and check it's running:

   ```powershell
   Get-Service vmtools
   ```

   ![Get-Service vmtools: Running](screenshots/p01-04-vmware-tools.png)

6. Rename the PC to `WIN11-LAB01` (Settings → System → About) and restart. Mine runs with 4 cores, 8 GB of memory, a 64 GB disk and NAT networking.

   ![VM settings: 4 processor cores, 8192 MB of memory, network on Share with my Mac](screenshots/p01-05-vm-settings.png)

7. Take a snapshot (Virtual Machine → Snapshots).

[My notes on Part 1](NOTES.md#part-1-a-windows-11-vm-on-the-mac)

## 2. Azure account, budget and the CLI

1. Create an Azure free account with a **personal** Microsoft account.
2. Before creating anything: **Cost Management → Budgets → Add**, $20 a month with alerts.

   ![Cost so far: $11.79 of the $20 budget. Most of it is the disk, which bills even when the VM is off](screenshots/p02-01-budget.png)

3. Install Homebrew and the Azure CLI, then sign in:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   brew install azure-cli
   az login
   ```

   ![brew --version and az version on the Mac](screenshots/p02-02-brew-az-version.png)

[My notes on Part 2](NOTES.md#part-2-azure-account-budget-and-the-azure-cli)

## 3. The domain controller VM

Create the resource group and the VM, with no ports open to the internet. The CLI asks for the admin password.

```bash
az group create --name rg-lab1 --location centralus
az vm create --resource-group rg-lab1 --name dc01 \
  --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-g2:latest \
  --size Standard_D2s_v7 --location centralus \
  --admin-username <admin-username> --nsg-rule NONE
```

If a size isn't available on a free subscription, `az vm list-skus --location centralus --size Standard_D2 --output table` shows which ones are.

Then an auto-shutdown every night (the time is in UTC: 0300 = 9:00 pm US Central time), and turn it off:

```bash
az vm auto-shutdown --resource-group rg-lab1 --name dc01 --time 0300 --location centralus
az vm deallocate --resource-group rg-lab1 --name dc01
```

![dc01 in the portal: Windows Server 2025, Standard D2s v7, Central US, stopped (deallocated)](screenshots/p03-01-dc01-overview.png)

[My notes on Part 3](NOTES.md#part-3-create-the-domain-controller-vm-in-azure)

## 4. RDP and promotion to domain controller

1. Allow RDP (port 3389) **only from your own IP**: `dc01` → Networking → Create port rule → Inbound.

   ![NSG rule: RDP on TCP 3389 only from my IP](screenshots/p04-01-nsg-rdp-rule.png)

2. Start the VM, download the RDP file (Connect → Native RDP) and open it with Windows App.
3. In PowerShell on dc01, install the role:

   ```powershell
   Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
   ```

4. In Azure, set dc01's private IP to **Static**: a domain controller can't change addresses.

   ![Static private IP 10.0.0.4 on the network interface](screenshots/p04-02-static-private-ip.png)

5. Promote it to the first domain controller of a new forest:

   ```powershell
   Install-ADDSForest -DomainName "homelab.internal" -DomainNetbiosName "HOMELAB" -InstallDns `
     -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password")
   ```

   ![Promotion wizard: new forest homelab.internal, NetBIOS name HOMELAB](screenshots/p04-03-promotion-new-forest.png)

6. After the restart, `net share` should show **SYSVOL** and **NETLOGON**, and dc01 shows up under Domain Controllers.

   ![net share showing SYSVOL and NETLOGON](screenshots/p04-04-net-share.png)

   ![dc01 in the Domain Controllers OU](screenshots/p04-05-domain-controllers.png)

[My notes on Part 4](NOTES.md#part-4-open-rdp-and-promote-dc01-to-a-domain-controller)

## 5. OUs and groups

Three OUs (**Sales**, **IT**, **Leavers**) and their groups (**GRP-Sales**, **GRP-IT**, **GRP-IT-Admins**), Global and Security. If you're on another network, add an RDP rule for that IP first.

![NSG rules: RDP from home and from my phone's hotspot](screenshots/p05-01-nsg-hotspot-rule.png)

![Creating the Sales OU and the GRP-IT security group](screenshots/p05-02-ou-and-group.png)

The same in PowerShell, and a check:

```powershell
New-ADOrganizationalUnit -Name "Sales" -Path "DC=homelab,DC=internal"
New-ADGroup -Name "GRP-IT-Admins" -GroupScope Global -GroupCategory Security -Path "OU=IT,DC=homelab,DC=internal"
Get-ADOrganizationalUnit -Filter * | Select-Object Name, DistinguishedName
Get-Service NTDS, DNS, Netlogon, DFSR, Kdc | Select-Object Name, Status, DisplayName
```

![The services that make dc01 a domain controller, all running](screenshots/p05-03-dc-services.png)

[My notes on Part 5](NOTES.md#part-5-ous-and-groups)

## 6. 25 users from a CSV

First one user by hand, with a temporary password that has to be changed at first sign-in.

![New user wizard: temporary password, must change at next logon](screenshots/p06-01-manual-user.png)

Then the rest from [`users.csv`](scripts/users.csv) with [`New-LabUsers.ps1`](scripts/New-LabUsers.ps1): it reads each row, skips users that already exist, creates the user and adds them to their group.

![users.csv with 25 users](screenshots/p06-02-csv-in-vscode.png)

![The script's loop](screenshots/p06-03-script-in-vscode.png)

Copy both files to `C:\Lab` on dc01 (in Notepad, save as **All files** so it doesn't add `.txt`). Run it with `-WhatIf` first: it shows what it would do without changing anything.

```powershell
cd C:\Lab
.\New-LabUsers.ps1 -WhatIf
.\New-LabUsers.ps1
```

![The -WhatIf dry run](screenshots/p06-04-whatif.png)

![The real run, then 16 users in Sales and 10 in IT](screenshots/p06-05-real-run.png)

A new hire is just a new row: run it again and it only creates the new one.

![A second run that skips existing users and creates only Juana Perez](screenshots/p06-06-second-run.png)

[My notes on Part 6](NOTES.md#part-6-bulk-user-provisioning-from-a-csv)

## 7. Lockout policy

Group Policy Management → **Default Domain Policy** → Account Lockout Policy: **10** attempts, **15** minutes locked, counter reset after **15** minutes.

![Before: LockoutThreshold 0](screenshots/p07-01-default-policy.png)

![The lockout policy in the Default Domain Policy](screenshots/p07-02-lockout-gpo.png)

```powershell
gpupdate /force
Get-ADDefaultDomainPasswordPolicy
```

![After: LockoutThreshold 10](screenshots/p07-03-policy-applied.png)

To test it, get a user's password wrong on purpose with `runas /user:HOMELAB\obennett cmd` until it locks.

![Error 1326 with a wrong password, then 1909 when the account locks](screenshots/p07-04-lockout-test.png)

Event Viewer → Security → event **4740** shows who got locked out and from which computer. Unlock the account in its **Account** tab.

![Event 4740: account locked out](screenshots/p07-05-event-4740.png)

![Unlocked: LockedOut False](screenshots/p07-06-unlock.png)

[My notes on Part 7](NOTES.md#part-7-password-and-account-lockout-policy)

## 8. Joiner, mover and leaver

**Joiner.** Maya Torres starts in IT as a Help Desk Technician, reporting to Kenji Watanabe.

```powershell
New-ADUser -Name "Maya Torres" -GivenName "Maya" -Surname "Torres" -SamAccountName "mtorres" `
  -UserPrincipalName "mtorres@homelab.internal" -Path "OU=IT,DC=homelab,DC=internal" `
  -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe" `
  -AccountPassword (Read-Host -AsSecureString "Temporary password") -ChangePasswordAtLogon $true -Enabled $true
Add-ADGroupMember -Identity "GRP-IT" -Members "mtorres"
```

![Maya's Organization tab, and Kenji's direct reports](screenshots/p08-01-joiner.png)

**Mover A: a rename.** Juana Perez's logon name changes from `lala` to `jperez`.

```powershell
Set-ADUser lala -SamAccountName jperez -UserPrincipalName "jperez@homelab.internal"
```

![Juana's Account tab with jperez](screenshots/p08-02-rename.png)

**Mover B: Sales to IT.** Moving Hannah Cole to the IT OU doesn't change her groups or her department: you have to do each one.

```powershell
Get-ADUser hcole | Move-ADObject -TargetPath "OU=IT,DC=homelab,DC=internal"
Set-ADUser hcole -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe"
Add-ADGroupMember -Identity "GRP-IT" -Members "hcole"
Remove-ADGroupMember -Identity "GRP-Sales" -Members "hcole" -Confirm:$false
```

![Checks after each step: the department was still Sales after the group swap](screenshots/p08-03-mover-check.png)

![Member Of before (GRP-Sales) and after (GRP-IT)](screenshots/p08-04-mover-groups.png)

**Leaver.** Disable the account, remove its groups and move it to Leavers. Don't delete it: the account and its history are kept. Liam Carter by hand, Marcus Hale with my script [`Disable-LabLeaver.ps1`](scripts/Disable-LabLeaver.ps1):

```powershell
.\Disable-LabLeaver.ps1 -SamAccountName mhale -WhatIf
.\Disable-LabLeaver.ps1 -SamAccountName mhale
```

![Disabling Liam and moving him to Leavers](screenshots/p08-05-leaver-gui.png)

![The leaver script in VS Code](screenshots/p08-06-leaver-script.png)

![The script with -WhatIf, then for real](screenshots/p08-07-leaver-script-run.png)

Both show up in the Security log: **4725** (account disabled) and **4729** (removed from a group).

![Events 4725 and 4729](screenshots/p08-08-leaver-events.png)

[My notes on Part 8](NOTES.md#part-8-joiner-mover-and-leaver)

## 9. Tailscale between home and Azure

The VM at home and dc01 in Azure are on different networks. Tailscale connects them with no ports open.

1. On dc01, install Tailscale, turn on **Run unattended**, and in PowerShell as administrator:

   ```powershell
   tailscale set --accept-dns=false --advertise-routes=10.0.0.4/32
   ```

2. In the Tailscale admin console: approve the `10.0.0.4/32` route on dc01, and in **DNS** add nameserver `10.0.0.4`, restricted to `homelab.internal`.

   ![Split DNS: homelab.internal goes to 10.0.0.4](screenshots/p09-01-split-dns.png)

3. On the VM, install Tailscale (also with Run unattended) and check that it can find the domain:

   ```powershell
   Resolve-DnsName dc01.homelab.internal
   Test-NetConnection 10.0.0.4 -Port 389
   ```

   ![From the VM: DNS resolves dc01, and port 389 answers through Tailscale](screenshots/p09-02-vm-dns-tests.png)

[My notes on Part 9](NOTES.md#part-9-connect-home-and-azure-with-tailscale)

## 10. Join the domain and sign in

1. Take a snapshot of the VM first.

   ![Snapshots before the join](screenshots/p10-01-snapshot.png)

2. Settings → System → About → **Domain or workgroup** → Change → Domain `homelab.internal`, with the domain admin account.

   ![Welcome to the homelab.internal domain](screenshots/p10-02-join.png)

3. Restart, choose **Other user** and sign in as `HOMELAB\mtorres`. Windows asks her to change the temporary password.

   ![Maya's first sign-in](screenshots/p10-03-first-signin.png)

   ![whoami: homelab\mtorres](screenshots/p10-04-whoami.png)

Done: an employee at home signs in to her computer with her company account.

[My notes on Part 10](NOTES.md#part-10-join-the-windows-11-vm-and-sign-in-as-a-domain-user)

## Every session

- **Start:** `az vm start --resource-group rg-lab1 --name dc01`, connect by RDP, and check `net share`.
- **End:** `az vm deallocate --resource-group rg-lab1 --name dc01`. Shutting down from inside Windows doesn't stop the charges.
- **When you're done for good:** `az group delete --name rg-lab1` deletes everything.

**Next:** Lab 2 syncs these users to Microsoft Entra ID.
