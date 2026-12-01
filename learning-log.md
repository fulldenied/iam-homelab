# Learning log

What I've learned and the skills I've built on the way to the SC-300 (Microsoft Identity and Access Administrator). Newest first. Each entry links to the lab or notes where the work is documented.

## Skills so far

| Skill | Evidence |
|---|---|
| Running Windows 11 for Arm on a Mac with VMware Fusion: virtual TPM, NAT networking, snapshots | [Lab 1, Part 1](lab1-active-directory/NOTES.md#part-1-a-windows-11-vm-on-the-mac) |
| Deploying Windows Server in Azure from the CLI and the portal | [Lab 1, Part 3](lab1-active-directory/NOTES.md#part-3-create-the-domain-controller-vm-in-azure) |
| Locking down remote access with NSG rules (RDP only from one IP) | [Lab 1, Parts 4 and 5](lab1-active-directory/NOTES.md#part-4-open-rdp-and-promote-dc01-to-a-domain-controller) |
| Building an Active Directory forest: AD DS role, promotion, DNS | [Lab 1, Part 4](lab1-active-directory/NOTES.md#part-4-open-rdp-and-promote-dc01-to-a-domain-controller) |
| Designing OUs and security groups with a naming convention | [Lab 1, Part 5](lab1-active-directory/NOTES.md#part-5-ous-and-groups) |
| Reading, dissecting, editing and safely running a PowerShell script | [Lab 1, Part 6](lab1-active-directory/NOTES.md#part-6-bulk-user-provisioning-from-a-csv) |
| Bulk user provisioning from a CSV | [Lab 1, Part 6](lab1-active-directory/NOTES.md#part-6-bulk-user-provisioning-from-a-csv) |
| Password and account lockout policy with Group Policy | [Lab 1, Part 7](lab1-active-directory/NOTES.md#part-7-password-and-account-lockout-policy) |
| Investigating an account lockout: event 4740, Caller Computer Name, unlock | [Lab 1, Part 7](lab1-active-directory/NOTES.md#part-7-password-and-account-lockout-policy) |
| Onboarding a new hire from an HR ticket: title, department, manager, groups | [Lab 1, Part 8](lab1-active-directory/NOTES.md#part-8-joiner-mover-and-leaver) |
| Moving a user between departments without leaving old access behind (mover) | [Lab 1, Part 8](lab1-active-directory/NOTES.md#part-8-joiner-mover-and-leaver) |
| Offboarding a leaver by GUI and with my own script (disable, groups, Leavers OU) | [Lab 1, Part 8](lab1-active-directory/NOTES.md#part-8-joiner-mover-and-leaver) |
| Connecting a client to a cloud domain controller over Tailscale (route, split DNS, unattended mode) | [Lab 1, Part 9](lab1-active-directory/NOTES.md#part-9-connect-home-and-azure-with-tailscale) |
| Joining a Windows 11 computer to a domain and signing in as a domain user | [Lab 1, Part 10](lab1-active-directory/NOTES.md#part-10-join-the-windows-11-vm-and-sign-in-as-a-domain-user) |
| Troubleshooting by isolating the cause (client vs. server, location vs. file name) | Troubleshooting tables in [Lab 1](lab1-active-directory/README.md) |
| Cost control in Azure: budgets, auto-shutdown, deallocation | [Lab 1, Parts 2 and 3](lab1-active-directory/NOTES.md#part-2-azure-account-budget-and-the-azure-cli) |

## Log

### Nov 25–28, 2026 · Lab 1, Part 7 (client over Tailscale) · Lab 1 done
- Connected a Windows 11 VM on my Mac to the domain controller in Azure with Tailscale: dc01 advertises only its own address (/32), I approved the route, and split DNS sends `homelab.internal` questions to dc01.
- Tested DNS (the SRV record every computer uses to find a domain controller) and LDAP before joining, then joined the domain.
- Signed in on the VM as a domain user for the first time: `whoami` → `homelab\mtorres`.
- Learned which account lives where (local vs domain), that a Domain Admin becomes an admin on every joined computer, and why Windows LAPS and a second admin account matter.
- Troubleshot a VMware Fusion crash by first reading who reported the error (the Mac app, not Windows) and testing the app without the VM.

### Nov 25, 2026 · Lab 1, Part 6 (leaver)
- Offboarded a leaver by GUI: disable, record why, remove groups, move to Leavers. Got the order and the reason right. Learned the main reason to disable instead of delete: disabling can be undone, and a recreated account gets a new SID that old permissions don't recognize.
- Turned commands I'd already run by hand into my first script of my own, `Disable-LabLeaver.ps1`, and ran it with `-WhatIf` before the real run.
- Learned that locked and disabled are different: a lockout ends by itself after 15 minutes, a disable stays until an admin re-enables it.
- Learned what makes it a script: I give it one input (`-SamAccountName`) and it fills `$user` and `$group` itself, so the same file offboards anyone.
- Predicted that the script's last line would lie during `-WhatIf`, and it did.
- Hit the `.ps1.txt` problem again; learned to put the file name in quotes in Save As.

### Nov 23, 2026 · Lab 1, Part 6 (joiner and mover)
- Created a new hire from an HR-style ticket, with title, department, manager and group, from memory without following the steps.
- Guessed that Kenji's Organization tab would show his department. The real change was the Direct reports box: setting Maya's manager filled Kenji's list without touching his account. Manager and Direct reports are linked.
- Learned that CN means common name, the object's own name, not computer name.
- Learned where AD accounts live (the database on the DC) and why I can't sign in as them yet: no domain-joined client, and a DC only lets admins sign in.
- Renamed `lala` to `jperez` (UPN and SamAccountName) from memory. Guessed right that her CN wouldn't change and she'd stay in GRP-Sales: AD tracks objects by SID and GUID, not by their names.
- Transferred Hannah Cole from Sales to IT. Guessed right that moving her would change only her OU, not her department or groups. My check caught that the department hadn't saved; fixed it and checked again.
- Learned the three parts of a mover (OU, job details, groups) and why removing the old groups matters: privilege creep.

### Nov 21, 2026 · Lab 1, Parts 4 and 5
- Created a user by hand first, so every field in the New User wizard became a CSV column I understood.
- Read and dissected the bulk-provisioning script before running it: where the password comes from, what happens on a second run, what the OU path becomes, and why the `-WhatIf` branch exists.
- Ran it with `-WhatIf`, then for real: 25 users in their OUs and groups. Made my first edit to the script (full names in the output) and added a new hire; the second run skipped the 25 existing users and created only the new one.
- Learned that `-WhatIf` only works in a script that declares `SupportsShouldProcess`, and that properties inside double quotes need `$( )`.
- Fixed a "not recognized" error by ruling out the folder first (full path), then finding the real cause: Notepad had saved the file as `.ps1.txt`.
- Learned that password and lockout policy for domain users only applies from a GPO linked at the domain level. Set lockout to 10 / 15 / 15 (Microsoft's baseline), locked out a user on purpose, found event 4740 and unlocked her.
- Learned that PowerShell ISE can't run interactive programs like `runas`.

### Nov 20, 2026 · Lab 1, Part 3
- Created the OUs Sales, IT and Leavers and the groups GRP-Sales and GRP-IT by GUI, with English names and a `GRP-` naming convention.
- Learned the difference between security and distribution groups, and why global scope is the standard for grouping users.
- Ran my first five AD PowerShell commands, guessing each result first: OUs and distinguished names, groups, a new group with `-WhatIf`, users (including krbtgt), and the services that make a DC.
- Fixed a Windows App connection that hung by isolating it to the client side and restarting the app.

### Nov 19, 2026 · Review and remote access
- Answered 5 questions about Tuesday's lab without notes: 2 right, 1 half right, 2 to review (installing the AD DS role vs. promoting, and the "existing domain" error).
- Realized before connecting that my phone's hotspot has a different public IP than home, so the NSG would block RDP, and added a temporary rule. Learned about carrier-grade NAT.

### Nov 17, 2026 · Lab 1, Part 2
- Opened RDP only for my home IP and learned how NSG rule priority works (lower numbers first, processing stops at the first match).
- Learned what RDP is, how Windows App and Remmina compare, and how RDP differs from tools like Quick Assist.
- Installed the AD DS role, set a static private IP in Azure (not inside Windows), and promoted dc01 to the first domain controller of `homelab.internal`.
- Diagnosed the "Encountered an error contacting domain dc01" error: the wizard had "existing domain" selected instead of "new forest".

### Nov 16, 2026 · Lab 1, Part 1
- Created an Azure account with a budget alert, installed Homebrew and the Azure CLI, and created the dc01 VM.
- Worked through `SkuNotAvailable`, Arm-only sizes and NVMe requirements by checking what my subscription could actually use with `az vm list-skus`.
- Learned how to read a VM size name and why the auto-shutdown schedule needs the VM's region.
- Finished the AZ-900 module on Azure compute and networking services.

### Earlier (Oct 28 – Nov 14, 2026)
- TryHackMe: Pre Security networking, Windows Command Line, Windows PowerShell, Active Directory Basics, Windows Fundamentals 2 and 3, Intro to Endpoint Security and Core Windows Processes. Notes in [tryhackme/](tryhackme/README.md).
- Microsoft Learn: SC-300 modules 1 (initial configuration of Microsoft Entra ID) and 2 (create, configure and manage identities, 90%), and AZ-900 module 1. Notes in [microsoft-learn/](microsoft-learn/README.md).
- AI security: prompt injection lab against a local model with Ollama, following the OWASP Top 10 for LLM applications.
