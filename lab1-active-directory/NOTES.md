# Lab 1 notes: the long version

The [short guide](README.md) is the quickest way to build this lab. These notes have the same steps plus what's behind them: my guesses before running each command, the choices I made and why, the concepts I learned, and every problem I ran into and how I fixed it.

![How it works: the Windows 11 VM on a MacBook signs in to dc01 in Azure over Tailscale, admin access to dc01 is by Remote Desktop, and the domain homelab.internal has Sales (14), IT (12) and Leavers (2 disabled)](screenshots/00-how-it-works.jpg)

## Contents

- [Before you start](#before-you-start)
- [Part 1: A Windows 11 VM on the Mac](#part-1-a-windows-11-vm-on-the-mac)
- [Part 2: Azure account, budget and the Azure CLI](#part-2-azure-account-budget-and-the-azure-cli)
- [Part 3: Create the domain controller VM in Azure](#part-3-create-the-domain-controller-vm-in-azure)
- [Part 4: Open RDP and promote dc01 to a domain controller](#part-4-open-rdp-and-promote-dc01-to-a-domain-controller)
- [Part 5: OUs and groups](#part-5-ous-and-groups)
- [Part 6: Bulk user provisioning from a CSV](#part-6-bulk-user-provisioning-from-a-csv)
- [Part 7: Password and account lockout policy](#part-7-password-and-account-lockout-policy)
- [Part 8: Joiner, mover and leaver](#part-8-joiner-mover-and-leaver)
- [Part 9: Connect home and Azure with Tailscale](#part-9-connect-home-and-azure-with-tailscale)
- [Part 10: Join the Windows 11 VM and sign in as a domain user](#part-10-join-the-windows-11-vm-and-sign-in-as-a-domain-user)
- [Sessions and cleanup](#sessions-and-cleanup)
- [What's next](#whats-next)

## Before you start

### What you need

| What | What I used | Notes |
|---|---|---|
| A Mac with Apple silicon | MacBook Pro M4 Max | Runs the Windows 11 VM. Part 1 explains why the server goes in Azure instead |
| VMware Fusion Pro | Free | Free for personal, educational and commercial use. Downloaded from the Broadcom Support Portal |
| Windows 11 Pro for Arm | Downloaded by Fusion from Microsoft | It has to be Pro or higher: Windows 11 Home can't join a domain |
| A personal Microsoft account | My own | For Azure. Never use a work account for a lab |
| An Azure free account | $200 of credit for 30 days | The domain controller runs here |
| Homebrew and the Azure CLI | Free | Installed on the Mac |
| Tailscale | Free personal plan | Connects the VM at home to the server in Azure |
| A password manager | | For the VM's encryption password, the Azure admin, the DSRM password and the users' temporary password |

### Make it yours

These are the names I used. You can change any of them, as long as you change them everywhere: in the commands, in [`scripts/users.csv`](scripts/users.csv) and in the scripts (the leaver script has the path of the Leavers OU).

| What | In this lab | Rules or tips |
|---|---|---|
| Resource group | `rg-lab1` | Any name |
| Regions | `centralus` for the VM, `southcentralus` for the resource group | Pick one where your subscription has capacity for the VM size; the resource group can use the same one (Part 3 explains why mine differ) |
| Domain controller VM | `dc01` | 1 to 15 characters |
| Domain | `homelab.internal`, NetBIOS `HOMELAB` | A subdomain of a domain you own, or a name under `.internal` (Part 4 explains why) |
| OUs | `Sales`, `IT`, `Leavers` | Your departments, plus one for disabled accounts |
| Groups | `GRP-Sales`, `GRP-IT`, `GRP-IT-Admins` | Keep a prefix so they're easy to find |
| Users | 25 made-up people | Edit the CSV |
| Client VM | `WIN11-LAB01` | Up to 15 characters |

### Rules I followed the whole time

- Personal accounts only, and a budget alert before creating anything in Azure.
- Nothing open to the internet except RDP to the server, and only from my own IP.
- Passwords typed at prompts, never written in commands, files or screenshots, and kept in a password manager.
- Never publish subscription IDs, tenant IDs, public IPs or what `az login` prints.
- The server deallocated after every session, with a daily auto-shutdown as a safety net.
- A VM snapshot before anything risky.

### Timeline

| Part | What | When |
|---|---|---|
| 1 | Windows 11 VM on the Mac | Nov 12, 2026 |
| 2 | Azure account, budget and the Azure CLI | Nov 16, 2026 |
| 3 | The domain controller VM | Nov 16, 2026 |
| 4 | RDP and the promotion to domain controller | Nov 17, 2026 |
| 5 | OUs and groups | Nov 19–20, 2026 |
| 6 | Bulk user provisioning from a CSV | Nov 21, 2026 |
| 7 | Password and lockout policy | Nov 21, 2026 |
| 8 | Joiner, mover and leaver | Nov 23–25, 2026 |
| 9 | Tailscale between home and Azure | Nov 25, 2026 |
| 10 | Domain join and first sign-in | Nov 25–28, 2026 |

## Part 1: A Windows 11 VM on the Mac

*Nov 12, 2026*

This VM is the employee's computer. It runs on my Mac with VMware Fusion, and in Part 10 it joins the domain.

**Why the server goes in Azure and not on the Mac.** On a Mac with Apple silicon, VMware Fusion can only run Arm operating systems; it can't run x86 or x64 systems. Windows 11 has an Arm version, so the client runs fine on the Mac. Windows Server doesn't: Microsoft only offers it for x64 (its Arm builds were only ever Insider previews). So the domain controller runs in Azure, on Azure's x64 hardware.

### Steps

1. **Download and install VMware Fusion Pro.** Create an account on the Broadcom Support Portal (support.broadcom.com), find VMware Fusion in the downloads, download the latest release and install it. The current versions don't ask for a license key.

   ![About VMware Fusion: the version I used](screenshots/p01-01-fusion-version.png)

2. **Create the VM and let Fusion download Windows.** File → New → **Get Windows from Microsoft** → Continue. Pick Windows 11 and the language, and Fusion downloads the Arm version of Windows 11 straight from Microsoft and turns it into an installer (it keeps it in `~/Virtual Machines.localized/VMWIsoImages/`). If the download gets stuck, you can instead download the Windows 11 Arm64 ISO from Microsoft's website and choose it in the same wizard.

3. **Encryption, for the virtual TPM.** Windows 11 requires a TPM 2.0 chip, so Fusion adds a virtual TPM to the VM, and a VM with a TPM has to be encrypted. Choose **Only the files needed to support a TPM are encrypted**, set a password and save it in your password manager. Fusion can also remember it in the macOS Keychain.

   ![The VM's encryption settings: only the files needed to support a TPM are encrypted](screenshots/p01-02-tpm-encryption.png)

4. **Install Windows 11 Pro.** Windows Setup starts from the downloaded installer. When it asks for the edition, choose **Windows 11 Pro**, because Home can't join a domain. Without a product key you can choose "I don't have a product key": Windows works unactivated, with a watermark and some personalization settings locked, until you add a license. Then finish the setup and create your account on the VM, with a password you know, saved in your password manager (Part 10, step 4 shows why).

   **If setup stops at "Let's connect you to a network"** with no network driver, Windows is missing VMware's network driver. The fix reported on Broadcom's community forum: in Fusion, Virtual Machine → Install VMware Tools, wait a few seconds, then on that screen click **Install driver**, open the VMware Tools drive and select the `vmxnet3` folder. Users report this changes between Fusion versions, so check the forum if the folder isn't there.

   ![The VM's General settings in Fusion: Windows 11 Pro, 64-bit, created on Nov 12, 2026](screenshots/p01-03-windows-11-pro.png)

5. **Install VMware Tools.** Virtual Machine → Install VMware Tools, then follow the installer inside Windows. Tools installs the drivers that make the VM's display and network work properly. Check it in PowerShell:

   ```powershell
   Get-Service vmtools     # Status: Running
   ```

   ![Get-Service vmtools showing VMware Tools running in the Windows 11 VM](screenshots/p01-04-vmware-tools.png)

6. **Name the computer.** Settings → System → About → **Rename this PC** → `WIN11-LAB01` → restart. Give it its final name before joining a domain, because the join creates the computer's account in AD with that name.

7. **Check the VM's resources.** Virtual Machine → Settings. These are the ones my VM runs with:

   ![The VM's settings in VMware Fusion: 4 processor cores, 8192 MB of memory, and the network adapter on Share with my Mac (NAT)](screenshots/p01-05-vm-settings.png)

   | Setting | Mine | Note |
   |---|---|---|
   | Processors | 4 cores | Changes only with the VM shut down |
   | Memory | 8192 MB | Fusion recommends 4096 MB; the Mac still had 122,880 MB left |
   | Hard disk | 64 GB, NVMe | Windows 11's minimum. Fusion can't resize it while the VM has snapshots |
   | Network adapter | Share with my Mac (NAT) | The VM reaches the internet through the Mac's connection. Tailscale only needs to get out to the internet, so nothing is opened on the home network |
   | Encryption | Only the files needed for the virtual TPM | Step 3 |

8. **Take a snapshot.** Once Windows is set up, open the VM's snapshots (Virtual Machine → Snapshots) and take one: it's a saved state you can go back to in one click. I took my first one on Nov 12, the day I created the VM.

### Choices I made

| Choice | Why |
|---|---|
| VMware Fusion Pro | Free, runs Windows 11 for Arm on Apple silicon, and can download Windows for you |
| Windows 11 Pro | Joining a domain needs Pro, Enterprise or Education |
| Only the TPM files encrypted | Windows 11 needs the virtual TPM, and encrypting only what the TPM needs keeps the VM fast |
| Client on the Mac, server in Azure | The Mac can't run Windows Server, and having the client at home is closer to how remote employees work: their laptop reaches the company's servers over a tunnel |

### Concepts

- **Arm vs x64.** They're two processor architectures, and an operating system is built for one of them. Apple silicon is Arm, so the Mac runs Arm VMs; Azure's Windows Server sizes in this lab are x64 (Part 3 shows that Azure's Arm sizes don't support Windows Server).
- **TPM.** A chip that stores encryption keys and proves the computer's identity. Windows 11 uses it for features like BitLocker and Windows Hello. In a VM it's a virtual TPM, and Fusion protects it by encrypting the VM files that hold it.

### References

- [Download and license VMware Desktop Hypervisor (Fusion Pro and Workstation Pro)](https://knowledge.broadcom.com/external/article/368667)
- [Features of Windows 11 VM on Mac with Intel vs. Apple silicon](https://knowledge.broadcom.com/external/article/315609)
- [VMware Fusion 13.5 brings new features for running Windows 11 on Macs with Apple silicon](https://blogs.vmware.com/teamfusion/?p=3113)

## Part 2: Azure account, budget and the Azure CLI

*Nov 16, 2026*

### Environment

- MacBook Pro M4 Max, Terminal with zsh
- Azure free account
- Azure CLI, installed with Homebrew

### Steps

1. **Create an Azure free account** with a personal Microsoft account, never a work account. The free credit lasts 30 days; to keep using Azure after that, the account has to be upgraded to pay-as-you-go.

2. **Add a budget before creating anything.** Cost Management → Budgets → Add: $20 a month, with alerts at 50% and 100%. A budget only warns you by email; it doesn't stop anything, so the habits in Part 3 (deallocating and auto-shutdown) are what actually keep the cost down.

   ![Cost Management on Nov 28: $11.79 spent against the $20 monthly budget, forecast $13.76; Premium SSD managed disks $7.75, Dsv7 virtual machines $2.63, Standard IPv4 addresses $1.41](screenshots/p02-01-budget.png)

   By Nov 28 the lab had cost $11.79, with $13.76 forecast for the month. The biggest line is the VM's Premium SSD disk ($7.75), then compute ($2.63) and the public IP ($1.41). Deallocating the VM stops the compute charges, but its disk and its Standard public IP keep billing while it's off.

3. **Install Homebrew and the Azure CLI, then sign in.** Homebrew's installer prints a few "Next steps" lines at the end that add it to the PATH; run them before using `brew`:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   brew install azure-cli
   az login
   ```

   `az login` opens the browser to sign in. What it prints includes your subscription and tenant IDs, so don't paste it anywhere public. To check that both tools are installed:

   ```bash
   brew --version
   az version
   ```

   ![brew --version (Homebrew 7.0.14) and az version (Azure CLI 2.93.0) in Terminal on the Mac](screenshots/p02-02-brew-az-version.png)

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| `zsh: command not found: brew` (and `az`) | Ran `brew` and `az` in Terminal; zsh couldn't find either one | Homebrew wasn't installed, so the Azure CLI couldn't be installed with it | Installed Homebrew, ran the installer's "Next steps" to add it to the PATH, then `brew install azure-cli` | On Apple silicon, Homebrew lives in `/opt/homebrew`, which isn't on the PATH until you add it |

### References

- [Install the Azure CLI on macOS](https://learn.microsoft.com/en-us/cli/azure/install-azure-cli-macos)
- [Create and manage budgets](https://learn.microsoft.com/en-us/azure/cost-management-billing/costs/tutorial-acm-create-budgets)

## Part 3: Create the domain controller VM in Azure

*Nov 16, 2026*

### Steps

1. **Create a resource group for the lab:**

   ```bash
   az group create --name rg-lab1 --location southcentralus
   ```

2. **Find a VM size and an image your subscription can use.** Free subscriptions don't get every size in every region. These are the commands I used to check; the Troubleshooting table below shows what they told me:

   ```bash
   az vm list-skus --location centralus --size Standard_B2 --output table
   az vm list-skus --location centralus --size Standard_D2 --output table
   az vm image list-skus --location centralus --publisher MicrosoftWindowsServer --offer WindowsServer --output table
   ```

3. **Create the VM with no inbound ports open:**

   ```bash
   az vm create \
     --resource-group rg-lab1 \
     --name dc01 \
     --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-g2:latest \
     --size Standard_D2s_v7 \
     --location centralus \
     --admin-username <admin-username> \
     --nsg-rule NONE
   ```

   The CLI asks for the admin password at the prompt, so it never shows up in the command or in the shell history.

4. **Schedule a daily auto-shutdown and deallocate the VM.** I set it for 9:00 pm US Central time:

   ```bash
   # --time is in UTC: 03:00 UTC = 9:00 pm CST (UTC-6)
   # --location must be the VM's region (see Troubleshooting)
   az vm auto-shutdown --resource-group rg-lab1 --name dc01 --time 0300 --location centralus
   az vm deallocate --resource-group rg-lab1 --name dc01
   ```

   To check that the VM is off:

   ```bash
   az vm show -d --resource-group rg-lab1 --name dc01 --query powerState --output tsv
   ```

![dc01 in the Azure portal: Windows Server 2025, Standard D2s v7, Central US, stopped (deallocated)](screenshots/p03-01-dc01-overview.png)

### The same steps in the Azure portal

I did this part with the CLI. This is how the same setup looks in the portal:

1. **Resource group:** search for Resource groups → Create → Subscription, name `rg-lab1`, Region → Review + create → Create.
2. **VM:** Virtual machines → Create → Azure virtual machine. The wizard has tabs:
   - **Basics:** Resource group `rg-lab1`, name `dc01` (Windows VM names are 1 to 15 characters), Region Central US, Image: See all images → Windows Server 2025 Datacenter, x64 Gen2. Size: See all sizes → `Standard_D2s_v7`. Administrator account: username and password. Inbound port rules → Public inbound ports: **None**.
   - **Disks** and **Networking:** defaults (new virtual network, subnet, public IP and a basic NSG on the NIC).
   - **Management:** Enable auto-shutdown, 9:00 PM, and pick the time zone. The time zone defaults to UTC, which is why the CLI command uses `0300`.
   - **Review + create** → Create.
3. **Turn it off:** the VM's Overview → Stop, and wait for Status: Stopped (deallocated).

### Choices I made

| Choice | Why |
|---|---|
| `Standard_D2s_v7` (Intel, 2 vCPU, 8 GiB) | An x64 size available to my free subscription in Central US, with enough memory for a domain controller with a desktop |
| `2025-datacenter-g2` image | Windows Server 2025 Datacenter with Desktop Experience, Generation 2 (needed for Trusted Launch) |
| Not a `core` image | Server Core has no desktop, and I want to learn the AD consoles too |
| Not a `smalldisk` image | 30 GB OS disk instead of 127 GB; Windows and its updates fill it up fast |
| Resource group in South Central US, VM in Central US | A resource group's location only stores its metadata; the resources inside it can live in another region. Extra resources tied to the VM, like the auto-shutdown schedule, then need `--location` |
| `--nsg-rule NONE` | Nothing is exposed to the internet until I need RDP, and then only from my own IP |

### Troubleshooting

How I worked through each problem: read the error (the `Code:` and `Message:` lines), checked what Azure actually offered with the CLI, then changed one thing and ran it again.

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| Warning: image `Win2022Datacenter` blocked after Feb 1, 2027 | Read the warning at the top of the `az vm create` output | That image alias is being deprecated | Listed the current images with `az vm image list-skus` and picked Windows Server 2025 (`2025-datacenter-g2`) | Image aliases are shortcuts that Microsoft retires; the full `publisher:offer:sku:version` name is more reliable |
| `SkuNotAvailable` for `Standard_B2s_v2` in South Central US | Read the `Code:` line, then ran `az vm list-skus` for other regions and sizes | Azure had no capacity for that size in that region for my subscription | Moved the VM to Central US and looked at other sizes | Free subscriptions don't get every size in every region; check availability before creating |
| Only `Standard_B2p*_v2` sizes in Central US | Compared the size names in the `list-skus` output | The "p" means Arm (Ampere Altra), and Windows Server isn't supported on Azure's Arm VMs | Looked at the D family and picked an x64 size | How to read a VM size name (table below) |
| Only v7 sizes available in the D family | Ran `az vm list-skus --size Standard_D2` | v7 sizes need an OS image that supports NVMe | Used a Windows Server 2025 Gen2 image | Size and image have to be compatible |
| Long Python traceback after the error | Scrolled up past it to the `Code:` and `Message:` lines | The CLI crashed while printing the error; the traceback wasn't the real problem | Ignored the traceback | The real cause is usually in the first lines of the error, not the stack trace |
| `InvalidScheduleLocation` when enabling auto-shutdown | Read the message: the schedule's location didn't match the VM's | Auto-shutdown is its own resource (a DevTest Labs schedule). It took the resource group's region (South Central US), but it has to be in the VM's region (Central US). The first run also registered the `Microsoft.DevTestLab` resource provider | Ran it again with `--location centralus` | A resource group's region and its resources' regions can differ, and resources tied to a VM have to follow the VM |

![Azure portal: Standard_D2s_v3 unavailable in Central US for this subscription (NotAvailableForSubscription)](screenshots/p03-02-size-unavailable.png)

### How to read a VM size name

| Part | Meaning |
|---|---|
| `D` | General purpose family |
| `2` | Number of vCPUs |
| `a` | AMD processor (no `a` = Intel) |
| `l` | Low memory: 2 GiB per vCPU |
| `d` | Local temporary disk |
| `s` | Supports Premium SSD |
| `p` | Arm processor (no Windows Server) |
| `v7` | Generation |

### Cost and security

- $20 budget alert, on top of the free account's spending limit.
- Auto-shutdown every night, and deallocate after each session: a deallocated VM doesn't bill compute, only its disk.
- No inbound ports open. RDP will be allowed only from my public IP.
- Admin password typed at the prompt and kept in a password manager.
- Never publish subscription IDs, tenant IDs or `az login` output.

### References

- [Quickstart: Create a Windows virtual machine with the Azure CLI](https://learn.microsoft.com/en-us/azure/virtual-machines/windows/quick-create-cli)
- [Auto-shutdown a virtual machine](https://learn.microsoft.com/en-us/azure/virtual-machines/auto-shutdown-vm)

## Part 4: Open RDP and promote dc01 to a domain controller

*Nov 17, 2026*

I did each step in the Azure portal or Server Manager first, to learn the GUI, and wrote down the CLI or PowerShell equivalent.

### Steps

1. **Allow RDP only from your public IP.** Portal: `dc01` → Networking → Network settings → Create port rule → Inbound port rule.

   | Field | Value |
   |---|---|
   | Source | My IP address |
   | Service | Custom |
   | Destination port ranges | 3389 |
   | Protocol | TCP |
   | Action | Allow |
   | Priority | 1000 |
   | Name | allow_RDP-Myip |

   CLI equivalent (`az vm create` names the NSG `<vm-name>NSG`):

   ```bash
   az network nsg rule create \
     --resource-group rg-lab1 \
     --nsg-name dc01NSG \
     --name allow_RDP-Myip \
     --priority 1000 \
     --direction Inbound \
     --access Allow \
     --protocol Tcp \
     --source-address-prefixes <my-public-ip>/32 \
     --destination-port-ranges 3389
   ```

   ![NSG inbound rule allowing RDP on TCP 3389 only from my IP, priority 1000](screenshots/p04-01-nsg-rdp-rule.png)

2. **Start the VM.** Portal: Overview → Start, and waited for Status: Running.

   ```bash
   az vm start --resource-group rg-lab1 --name dc01
   ```

3. **Connect from the Mac.** Portal: Connect → Native RDP → Download RDP file, opened with Windows App, signed in with the local admin account. The VM's public IP is a Standard SKU address, which is always static, so the same RDP file works after every start.

4. **Install the AD DS role.** Server Manager → Manage → Add Roles and Features → Role-based or feature-based installation → `dc01` → checked Active Directory Domain Services → Add Features (management tools) → Install.

   ```powershell
   Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
   ```

5. **Make the private IP static, in Azure.** Portal: `dc01` → Networking → Network settings → the network interface → Settings → IP configurations → the primary IP configuration → Assignment: Static, keeping the same address → Save. I didn't touch the IP settings inside Windows.

   CLI equivalent (`az vm create` names the NIC `<vm-name>VMNic` and the IP configuration `ipconfig<vm-name>`):

   ```bash
   az network nic ip-config update \
     --resource-group rg-lab1 \
     --nic-name dc01VMNic \
     --name ipconfigdc01 \
     --private-ip-address <current-private-ip>
   ```

   ![Static private IP 10.0.0.4 set on the network interface in Azure](screenshots/p04-02-static-private-ip.png)

6. **Promote dc01 to the first domain controller of a new forest.** Server Manager → the flag at the top → Promote this server to a domain controller:

   | Page | What I chose |
   |---|---|
   | Deployment Configuration | Add a new forest, root domain name `homelab.internal` |
   | Domain Controller Options | Defaults (DNS server and Global Catalog), plus the DSRM password, saved in my password manager |
   | DNS Options | The warning that a DNS delegation can't be created is expected: there's no parent zone |
   | Additional Options | NetBIOS name `HOMELAB` (filled in automatically) |
   | Paths and Review Options | Defaults |
   | Prerequisites Check | Passed, with warnings (including the one about no static IP inside Windows) → Install |

   The server restarted by itself, and I signed back in as `HOMELAB\labadmin`.

   PowerShell equivalent:

   ```powershell
   Install-ADDSForest `
     -DomainName "homelab.internal" `
     -DomainNetbiosName "HOMELAB" `
     -InstallDns `
     -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password")
   ```

   ![Promotion wizard: Add a new forest named homelab.internal, NetBIOS name HOMELAB](screenshots/p04-03-promotion-new-forest.png)

7. **Check that the domain works.** Server Manager → Tools → Active Directory Users and Computers: `homelab.internal` is there, with `DC01` in the Domain Controllers OU. In PowerShell, `net share` lists the `SYSVOL` and `NETLOGON` shares.

   ![net share output showing the SYSVOL and NETLOGON shares](screenshots/p04-04-net-share.png)

   ![Active Directory Users and Computers showing dc01 in the Domain Controllers OU](screenshots/p04-05-domain-controllers.png)

8. **Deallocate the VM.** Portal: Overview → Stop, until Status says Stopped (deallocated). The 9:00 pm auto-shutdown had already passed when I started the VM.

### Choices I made

| Choice | Why |
|---|---|
| GUI first, then the CLI or PowerShell equivalent | Seeing every setting in the portal and the wizards first, then knowing the command that does the same |
| Domain name `homelab.internal` | I don't own a public domain. ICANN reserved `.internal` for private networks in 2024, so it will never collide with a real internet domain. Microsoft recommends a subdomain of a domain you own (like `ad.example.com`) and advises against inventing a TLD like `.local` |
| Static private IP set on the Azure NIC | The DC is the domain's DNS server; Azure keeps the address, and Windows stays on DHCP |
| Deallocate the DC after every session anyway | Cost. Microsoft warns that deallocating a DC changes its VM-GenerationID: AD discards its RID pool and marks SYSVOL as non-authoritative. With a single DC, I check `net share` every time I start it, and if SYSVOL or NETLOGON are missing, I do an authoritative restore of SYSVOL |

### Concepts I learned

- **How RDP reaches the VM.** The NSG is the firewall Azure puts in front of the VM. Its default rules let the VM go out to the internet and block what comes in from the internet (`DenyAllInBound`, priority 65500). My rule has priority 1000, so it's checked first, and it allows TCP 3389 only from my home's public IP: the router's address, shared by every device at home, not my laptop's own. Windows App on my Mac is the RDP client, and the VM is the server listening on 3389. If my home IP changes, I have to update the rule.
- **RDP clients.** Windows App on macOS (it used to be called Microsoft Remote Desktop), Remmina on Linux (the one I used on TryHackMe; it also does VNC and SSH), and Remote Desktop Connection (`mstsc`) on Windows.
- **What a computer needs to accept RDP.** Windows Pro, Enterprise, Education or Server (Home can connect out, but it can't receive connections); Remote Desktop turned on; an account in Administrators or in the allowed users; a network path, like the same LAN or a VPN (never 3389 open to the whole internet); and its IP or name.
- **RDP vs Quick Assist or AnyDesk.** RDP opens its own session and locks the remote computer's screen, so it's what admins use for servers. Quick Assist and AnyDesk share the user's screen through the cloud with a code, so they're for helping someone at their desk.
- **Installing the AD DS role vs promoting.** Installing the role only adds the AD DS software and its consoles. Promoting turns the server into a domain controller: the server that stores the directory (users, groups and computers) and checks every sign-in with Kerberos. Promoting the first DC creates the new forest and domain, the AD database and the DNS server. After the reboot I sign in as a domain admin, not as a local user.
- **A static private IP for a DC in Azure.** The DC is also the domain's DNS server, and computers find it by its IP, so the IP can't change. In Azure you set it on the network interface, not inside Windows: Windows stays on DHCP and Azure always hands it the same address. The promotion wizard warns that the adapter has no static IP; in Azure that warning is expected.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| RDP isn't in the Service list of the port rule form | Looked through the Service dropdown | The Service presets only fill in the port and protocol | Chose Custom and typed 3389 and TCP | RDP is TCP 3389; opening it only to my IP (/32) shrinks the attack surface |
| Banner: "virtual machine agent status is not ready" right after starting the VM | Noticed it on the Overview page a minute after Start | The Azure guest agent inside the VM reports status to Azure and takes a few minutes to start after boot. RDP doesn't depend on it | Kept going with RDP | Agent status matters for extensions and Run Command, not for logging in |
| Windows App: "The certificate couldn't be verified back to a root certificate" | Compared the IP in the warning with the Public IP address on the VM's Overview page; they matched | The VM uses a self-signed certificate that no trusted certificate authority signed | Continued, since I downloaded the RDP file from my own portal and the IP matched | In a company, servers use certificates from the company's CA (or Azure Bastion), so this warning doesn't show up |
| "Encountered an error contacting domain dc01. The server is not operational." in the promotion wizard, after it asked me for credentials | Looked at the Deployment Configuration page: the selected option was "Add a domain controller to an existing domain" | That option joins a domain that already exists, so the wizard asked for credentials and then tried to find a domain called `dc01`. There's no domain yet | Canceled and chose "Add a new forest" | The first DC of a new environment always creates a new forest; the other options are for adding DCs or domains to one that exists |

![Promotion error: Encountered an error contacting domain dc01, the server is not operational](screenshots/p04-06-error-contacting-domain.png)

### References

- [Connect to a Windows VM with Remote Desktop](https://learn.microsoft.com/en-us/azure/virtual-machines/windows/connect-rdp)
- [What is Windows App?](https://learn.microsoft.com/en-us/windows-app/overview)
- [Network security groups](https://learn.microsoft.com/en-us/azure/virtual-network/network-security-groups-overview)
- [Install-ADDSForest](https://learn.microsoft.com/en-us/powershell/module/addsdeployment/install-addsforest)
- [Deploy and configure AD DS domain controllers in Azure VMs](https://learn.microsoft.com/en-us/training/modules/deploy-manage-azure-iaas-active-directory-domain-controllers-azure/03-deploy-configure-active-directory-domain-services-domain-controllers)

## Part 5: OUs and groups

*Nov 19–20, 2026*

*Each session from here on starts the same way: start dc01, connect, and check `net share` ([Sessions and cleanup](#sessions-and-cleanup)).*

### Steps

1. **On another network? Open RDP for it.** I was working from my phone's hotspot, not from home, so before connecting I added a second inbound rule that allows TCP 3389 from My IP address (the hotspot's public IP). The rule for my home IP stayed as it was. The hotspot rule is temporary: I delete it at the end of the session.

   ![NSG inbound rules: RDP from my home IP and from my phone's hotspot, both IPs hidden](screenshots/p05-01-nsg-hotspot-rule.png)

2. **Check SYSVOL after every start.** Deallocating a DC changes its VM-GenerationID, and Microsoft warns that AD then marks SYSVOL as non-authoritative. After the first start since the promotion, `net share` still listed `SYSVOL` and `NETLOGON`, so Group Policy can keep working. I check it again every time I start the VM.
3. **Create the OUs.** Active Directory Users and Computers → right-click `homelab.internal` → New → Organizational Unit: **Sales**, **IT** and **Leavers**, with "Protect container from accidental deletion" checked (the default).

   PowerShell equivalent:

   ```powershell
   New-ADOrganizationalUnit -Name "Sales" -Path "DC=homelab,DC=internal"
   ```

4. **Create the groups.** Right-click the OU → New → Group: **GRP-Sales** in Sales and **GRP-IT** in IT, both Global scope and Security type. Leavers gets no group: when someone leaves, their groups are removed and their account moves there.

   ![Creating the Sales OU and the GRP-IT global security group](screenshots/p05-02-ou-and-group.png)

5. **Check everything with PowerShell.** Before running each command, I wrote down what I expected it to show, then compared:

   ```powershell
   # 1. Every OU and its distinguished name
   Get-ADOrganizationalUnit -Filter * | Select-Object Name, DistinguishedName

   # 2. Only the groups whose name starts with GRP-
   Get-ADGroup -Filter 'Name -like "GRP-*"' | Select-Object Name, GroupScope, GroupCategory, DistinguishedName

   # 3. A new group, first as a dry run, then for real without -WhatIf
   New-ADGroup -Name "GRP-IT-Admins" -GroupScope Global -GroupCategory Security -Path "OU=IT,DC=homelab,DC=internal" -WhatIf

   # 4. Every user account in the domain
   Get-ADUser -Filter * | Select-Object Name, Enabled

   # 5. The services that make this server a domain controller
   Get-Service NTDS, DNS, Netlogon, DFSR, Kdc | Select-Object Name, Status, DisplayName
   ```

   What I got wrong at first: I thought `-Filter 'Name -like "GRP-*"'` returned every group. On its own, `*` means "all"; inside a pattern, it means "anything", so it only returns names that start with `GRP-`.

![Get-Service output: NTDS, DNS, Netlogon, DFSR and Kdc running on dc01](screenshots/p05-03-dc-services.png)

### Choices I made

| Choice | Why |
|---|---|
| OUs by department (Sales, IT) plus Leavers | Users are grouped where they work, and disabled accounts have their own place |
| Security groups with Global scope | Security groups are for permissions (distribution groups are for email lists), and a global group holds users from the same domain and can get permissions anywhere |
| `GRP-` prefix | A naming convention, so groups are easy to spot and sort; AD doesn't require it, but scripts depend on names being consistent |

### Concepts I learned

- **Distinguished name (DN).** An object's full address in AD, read right to left: `OU=Sales,DC=homelab,DC=internal` is the Sales OU in the `homelab.internal` domain.
- **`net share`.** Without parameters it only lists the folders this computer shares; it doesn't share anything. Shares ending in `$` (like `C$` and `ADMIN$`) are hidden administrative shares.
- **SYSVOL and NETLOGON.** SYSVOL holds the Group Policy files and logon scripts that computers download, and its scripts folder is shared as NETLOGON. Without them, computers don't get their GPOs.
- **krbtgt.** A built-in, disabled account the domain uses to sign Kerberos tickets.
- **The services of a DC.** NTDS (the AD database), DNS, Netlogon, DFSR (replicates SYSVOL) and Kdc (Kerberos).
- **`Get-` vs. `New-`.** `Get-` cmdlets only read; anything that changes the domain gets a `-WhatIf` run first.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| Working from my phone's hotspot instead of home | Before connecting, I realized the hotspot gives me a different public IP than my home router, so the NSG rule that only allows my home IP would block RDP | The rule matches on the source IP. On cellular, my traffic leaves through my carrier's public IP, which many subscribers share (carrier-grade NAT) | Added a temporary inbound rule for TCP 3389 from the hotspot's IP, to delete at the end of the session | Source-IP rules break when you change networks, and a carrier's shared IP opens the port to other subscribers too. That's why companies use a VPN or Azure Bastion instead of opening RDP by IP |
| The PC saved in Windows App stayed on "connecting" forever, while the RDP file downloaded from the portal connected right away | The downloaded file worked, so Azure, the NSG and the VM were fine: the problem had to be on the client side | The app itself had hung | Quit Windows App and opened it again | Isolate first: if another way in works, the server side is fine, and the simplest fix on the client side (restarting it) comes before changing settings |

## Part 6: Bulk user provisioning from a CSV

*Nov 21, 2026*

### Steps

1. **Create one user by hand first.** Sales OU → New → User: first name, last name and logon name, a temporary password with "User must change password at next logon" checked, then Member Of → Add → `GRP-Sales`. Every field in that wizard became a column in the CSV.

   ![New user wizard: names, logon names and a temporary password with User must change password at next logon](screenshots/p06-01-manual-user.png)

2. **The CSV.** [`scripts/users.csv`](scripts/users.csv) has 25 made-up users, 15 in Sales and 10 in IT, with the columns `FirstName`, `LastName`, `SamAccountName`, `Department`, `OU` and `Group`. A CSV is plain text: the first line holds the column names, and each line after it is one user. The column names must match what the script reads (`$u.SamAccountName` only works because there's a `SamAccountName` column).

   ![users.csv open in VS Code with 25 users](screenshots/p06-02-csv-in-vscode.png)

3. **The script.** [`scripts/New-LabUsers.ps1`](scripts/New-LabUsers.ps1) follows the pattern most admin scripts share: read the data (`Import-Csv`), go through it row by row (`foreach`), and do one action per row (`New-ADUser`, then `Add-ADGroupMember`). Everything else is there for safety.

   ![New-LabUsers.ps1 open in VS Code: an excerpt of the loop](screenshots/p06-03-script-in-vscode.png)

4. **Copy the files into dc01.**
   - First, in File Explorer on dc01: **View → Show → File name extensions**, so you always see a file's real extension.
   - Create the folder `C:\Lab`.
   - On the Mac, open each file from this repo's [`scripts/`](scripts/) folder in TextEdit and copy all its text.
   - On dc01, paste it into Notepad → **File → Save As** → **Save as type: All files (\*.\*)**, **Encoding: UTF-8**, file name `New-LabUsers.ps1` (and `users.csv` for the other one). If Save as type stays on Text Documents, Notepad adds `.txt` to the name.
   - Check the names before running anything: `Get-ChildItem C:\Lab | Select-Object Name` must show `New-LabUsers.ps1` and `users.csv`, with nothing after them.
5. **Dry run.** Ran the script with `-WhatIf` first, which shows what it would do without changing anything:

   ```powershell
   cd C:\Lab
   .\New-LabUsers.ps1 -WhatIf
   ```

   It asks for the temporary password and then, for each of the 25 rows, prints the user it would create with its full distinguished name (for example, `CN=Olivia Bennett,OU=Sales,DC=homelab,DC=internal`) and the group it would add them to. Nothing in the domain changes.

   And that's why `-WhatIf` is so powerful: because it's built into the cmdlets, and into this script through `SupportsShouldProcess`, I can see exactly which changes would be made without the risk of making them yet.

   ![The end of the -WhatIf dry run: users the script would create and the group it would add each one to](screenshots/p06-04-whatif.png)

6. **Real run and check.** Ran `.\New-LabUsers.ps1` without `-WhatIf`, typed the temporary password, and it printed one line per user created. Then I counted:

   ```powershell
   (Get-ADUser -Filter * -SearchBase "OU=Sales,DC=homelab,DC=internal").Count   # 16: the 15 from the CSV plus the user I created by hand
   (Get-ADGroupMember GRP-IT).Count                                            # 10
   ```

   ![The real run creating each user, then counts of 16 users in Sales and 10 in IT](screenshots/p06-05-real-run.png)

7. **My first edit, and a new hire.** I changed the output line so it shows the full name and not only the logon name (`"Created $($u.FirstName) $($u.LastName) ($($u.SamAccountName)) ..."`), and added one row to the CSV for a new hire in Sales. Running the script again skipped the 25 users who already existed and created only the new one. That's the answer to dissect question #2 seen live, and a preview of the joiner process.

   ![A new row in the CSV and a second run that skips existing users and creates only Juana Perez](screenshots/p06-06-second-run.png)

The script in [`scripts/New-LabUsers.ps1`](scripts/New-LabUsers.ps1) is commented section by section, including the four questions below, so you can follow it line by line.

### The CSV and the script: data and instructions

The two files do different jobs, and seeing them side by side is the fastest way to understand the lab:

| | `users.csv` | `New-LabUsers.ps1` |
|---|---|---|
| What it is | The **data**: who to create | The **instructions**: what to do with each row |
| What it looks like | A table in plain text: one header line, then one line per user | PowerShell code: read the CSV, go through each row, create the user and add them to a group |
| What you change | Add a row for a new hire | Only when the process itself changes (for example, the output message) |
| How they connect | Each column name (`FirstName`, `OU`, `Group`...) | ...becomes a property the script reads (`$u.FirstName`, `$u.OU`, `$u.Group`) |

```text
users.csv                                        New-LabUsers.ps1
FirstName,LastName,SamAccountName,...,OU,Group   $users = Import-Csv -Path $CsvPath     # reads every row
Olivia,Bennett,obennett,...,Sales,GRP-Sales      foreach ($u in $users) { ...           # $u = one row
                                                     New-ADUser -Name "$($u.FirstName) $($u.LastName)" -Path "OU=$($u.OU),..."
                                                     Add-ADGroupMember -Identity $u.Group -Members $u.SamAccountName
```

**Reading the code in Visual Studio Code.** I opened both files in Visual Studio Code on my Mac. It colors the syntax: keywords, variables, text and comments each get their own color, so it's much easier to tell the parts of the script apart than in Notepad or TextEdit. The code screenshots in this lab were taken in VS Code. The files themselves still run on dc01, where I paste them into Notepad and save them as described in step 4.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| `.\New-LabUsers.ps1 : The term '.\New-LabUsers.ps1' is not recognized as the name of a cmdlet, function, script file, or operable program` | The prompt said `PS C:\Lab>` and the full path `C:\Lab\New-LabUsers.ps1` failed too, which ruled out the folder: the file name itself had to be different. The difference was a `.txt` at the end, which I had noticed earlier but assumed wouldn't matter | Notepad saved the files as `New-LabUsers.ps1.txt` and `users.csv.txt` because Save as type was Text Documents, and File Explorer hides extensions by default | Renamed both files to remove the `.txt` (for example, `Rename-Item C:\Lab\New-LabUsers.ps1.txt New-LabUsers.ps1`). Step 4 above now prevents it | "Not recognized" means PowerShell found nothing with that exact name. Rule out the location first (full path), then check the real name. A detail I noticed and ignored turned out to be the cause |

### Dissect the script before you run it

I didn't run the script until I could answer these questions. If you're repeating this lab, try them before reading the answers.

**1. Where does the users' password come from, and why isn't it written in the file?**
`Read-Host -AsSecureString` asks for it when the script runs, so it's typed at the prompt. It's a temporary password: `-ChangePasswordAtLogon $true` makes every user change it at first sign-in. It isn't in the file because scripts end up in GitHub, shared folders and other people's hands, and anyone who opened the file would see it.

**2. What happens if you run the script twice?**
Nothing is created twice or replaced. Before creating each user, `Get-ADUser` checks whether that `SamAccountName` already exists; if it does, the script prints "already exists. Skipping." and moves on. That makes the script safe to run more than once.

**3. For a Sales row, what does `$ouPath` end up as?**
`OU=Sales,DC=homelab,DC=internal`: the distinguished name of the Sales OU, the same "route" `Get-ADOrganizationalUnit` shows. It comes from the `OU` column, not from the group.

**4. Why is there an `if ($WhatIfPreference)` block before the group gets added?**
With `-WhatIf`, `New-ADUser` doesn't really create the user. If the script then ran `Add-ADGroupMember`, it would try to add someone who doesn't exist and throw an error. So in dry-run mode it only prints what it would add.

### Concepts I learned

- **`-WhatIf` on cmdlets.** Any cmdlet that changes something (`New-`, `Set-`, `Add-`, `Remove-`) can take `-WhatIf` to show what it would do. `Get-Help <cmdlet>` shows `[-WhatIf]` in the syntax when it's supported.
- **`-WhatIf` on scripts.** It only works if the script declares `[CmdletBinding(SupportsShouldProcess)]`. In a script without `[CmdletBinding()]`, an unknown parameter like `-WhatIf` can be swallowed silently and the script runs for real. Before trusting `-WhatIf` on someone else's script, look for `SupportsShouldProcess` at the top.
- **Where scripts come from.** Almost nobody writes one from a blank page: Microsoft's documentation (the `New-ADUser` page describes the `Import-Csv` method), Microsoft's blogs, GitHub, a team's own scripts, and AI. What matters is reading, understanding, adapting and testing whatever you use.
- **`.\` means "the folder I'm in".** A new PowerShell window opens in `C:\Windows\system32`, so `.\New-LabUsers.ps1` fails there. Either `cd C:\Lab` first or use the full path, `C:\Lab\New-LabUsers.ps1`.
- **Properties inside double quotes need `$( )`.** `"$u.FirstName"` prints the whole object followed by `.FirstName`; `"$($u.FirstName)"` prints the name. One stray `"` breaks the whole script, because PowerShell reads all of it before running any of it.
- **CSV files.** If a value contains a comma, it goes in quotes. When editing one in Excel, save it as CSV UTF-8 so names with accents don't break. PowerShell can also write CSVs with `Export-Csv`, which is how reports get made.

### References

- [New-ADUser](https://learn.microsoft.com/powershell/module/activedirectory/new-aduser)
- [Everything you wanted to know about ShouldProcess](https://learn.microsoft.com/powershell/scripting/learn/deep-dives/everything-about-shouldprocess)
- [about_Functions_CmdletBindingAttribute](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_Functions_CmdletBindingAttribute)

## Part 7: Password and account lockout policy

*Nov 21, 2026*

### Steps

1. **Check the current policy before changing anything:**

   ```powershell
   Get-ADDefaultDomainPasswordPolicy
   ```

   It showed the defaults: complexity on, minimum length 7, maximum password age 42 days, minimum password age 1 day, history of 24 passwords, and **LockoutThreshold 0**, which means accounts never lock out, so anyone can guess passwords against any account as many times as they want.

   ![Get-ADDefaultDomainPasswordPolicy showing LockoutThreshold 0](screenshots/p07-01-default-policy.png)

2. **Set the lockout policy in the Default Domain Policy.** Server Manager → Tools → Group Policy Management → Forest: homelab.internal → Domains → homelab.internal → right-click **Default Domain Policy** → Edit → Computer Configuration → Policies → Windows Settings → Security Settings → Account Policies → **Account Lockout Policy**:

   | Setting | Value |
   |---|---|
   | Account lockout threshold | 10 invalid logon attempts |
   | Account lockout duration | 15 minutes |
   | Reset account lockout counter after | 15 minutes |

   ![Account lockout policy in the Default Domain Policy: threshold 10, duration 15 minutes, reset after 15 minutes](screenshots/p07-02-lockout-gpo.png)

3. **Apply it and check again.** Before running anything, I guessed that the change wouldn't show yet. Right: it only showed after these two commands:

   ```powershell
   gpupdate /force
   Get-ADDefaultDomainPasswordPolicy
   ```

   ![gpupdate /force, then the domain policy showing LockoutThreshold 10](screenshots/p07-03-policy-applied.png)

4. **Lock out a user on purpose.** Before testing, I guessed it would take 10 wrong attempts, and that once locked, even the right password wouldn't work. In the regular Windows PowerShell console:

   ```powershell
   runas /user:HOMELAB\obennett cmd
   ```

   I typed a wrong password ten times. After that, even Olivia's real password was rejected. Then I checked:

   ```powershell
   Search-ADAccount -LockedOut | Select-Object Name, SamAccountName
   Get-ADUser obennett -Properties LockedOut, BadLogonCount | Select-Object Name, LockedOut, BadLogonCount
   ```

   Result: Olivia Bennett, `LockedOut` True, `BadLogonCount` 10. Both guesses were right.

   ![runas with wrong passwords: error 1326, then error 1909 when the account is locked out](screenshots/p07-04-lockout-test.png)

5. **Find the lockout in the Security log.** Event Viewer → Windows Logs → Security → Filter Current Log → **4740**. The event shows the account that was locked out and the **Caller Computer Name**, the computer the bad passwords came from.

   ```powershell
   Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4740} -MaxEvents 1 | Format-List TimeCreated, Message
   ```

   ![Event 4740: a user account was locked out, Caller Computer Name dc01](screenshots/p07-05-event-4740.png)

6. **Unlock the account.** Active Directory Users and Computers → Sales → Olivia Bennett → Properties → Account → **Unlock account**, then checked:

   ```powershell
   Get-ADUser obennett -Properties LockedOut | Select-Object Name, LockedOut   # LockedOut: False
   ```

   PowerShell equivalent of the unlock: `Unlock-ADAccount obennett`. Unlocking writes its own event, **4767**.

![Unlocking the account in its Account tab, then Get-ADUser showing LockedOut False](screenshots/p07-06-unlock.png)

### Choices I made

| Choice | Why |
|---|---|
| 10 / 15 / 15 | These are the values in Microsoft's security baseline: high enough that a user who mistypes a few times doesn't call the help desk, low enough to stop password guessing |
| Edited the Default Domain Policy | Password and lockout settings only apply to domain accounts from a GPO linked at the domain level |
| Left the password settings as they were | One change at a time, and the users' temporary passwords still meet the current rules |

### Concepts I learned

- **Only the domain level counts.** Password and lockout settings for domain accounts only apply from a GPO linked at the domain level. A password GPO linked to an OU like Sales does nothing to the domain users in it. To have different policies for different users in the same domain, you use fine-grained password policies (Password Settings Objects), which apply to users and global groups, not to OUs.
- **What each setting means.**
  - *Lockout threshold:* how many failed attempts lock the account. 0 means lockout is turned off.
  - *Lockout duration:* how many minutes the account stays locked before it unlocks by itself. 0 means it stays locked until an admin unlocks it.
  - *Reset account lockout counter after:* how many minutes after a failed attempt the counter of bad attempts goes back to 0. It also resets after a successful sign-in, and it must be less than or equal to the lockout duration.
  - *Complexity:* passwords need characters from three of five categories (uppercase, lowercase, digits, symbols, other Unicode letters) and can't contain the account name or the full display name.
- **When a GPO change takes effect.** Domain controllers refresh Group Policy every 5 minutes; `gpupdate /force` applies it right away. Refreshing the view in Group Policy Management only redraws the console; it doesn't apply anything.
- **Locked means locked.** While an account is locked out, even the correct password is rejected.
- **Why Caller Computer Name matters.** When a real user gets locked out again and again, the cause is usually a device still holding their old password: a phone syncing email, a mapped drive, a saved credential, a service. The 4740 event's Caller Computer Name tells you where to look.
- **Users can't sign in on a domain controller.** Regular domain users don't have the right to sign in locally on a DC, by design. Don't use `runas` on the DC to test whether a user can sign in after unlocking.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| `runas` sat there and did nothing | I was in PowerShell ISE, which I like for writing scripts because of its suggestions and colors | The ISE can't run interactive console programs, the ones that stop and ask you to type something, like `runas` | Stopped it and ran the same command in the regular Windows PowerShell console | ISE for writing and running scripts and cmdlets; the console for programs that ask for input |

## Part 8: Joiner, mover and leaver

*Nov 23–25, 2026*

Every identity goes through the same lifecycle: someone **joins**, **moves** to a new role, and eventually **leaves**. Each event usually arrives as a ticket from HR, and each one is a chance to give too much access or to forget to remove it. In the SC-300, Entra ID automates this lifecycle with lifecycle workflows, access reviews and entitlement management. Here I do it by hand in AD first, so I know what those tools automate.

### Steps

**1. Check the domain survived the restart.** `net share` still showed SYSVOL and NETLOGON.

**2. Joiner: a new hire with a title, a department and a manager.**

> **Ticket:** New hire: Maya Torres, IT, Help Desk Technician, reports to Kenji Watanabe, starts today.

The script in Part 6 gave each user a name, an OU and a group. A real new hire also brings a job title, a department and a manager. The manager field matters later: once these accounts sync to Entra ID, an access review can send each user's review to their manager, and it uses this same field.

| Where | What I did |
|---|---|
| Active Directory Users and Computers → **IT** OU → New → User | First name Maya, last name Torres, logon name `mtorres`, a temporary password, **User must change password at next logon** checked |
| Maya → Properties → **Organization** | Job Title *Help Desk Technician*, Department *IT*, Manager → Change → `kwatanabe` → Check Names |
| Maya → Properties → **Member Of** | Add → `GRP-IT` |

I did this one from memory, without following the steps: creating Sam Altman by hand in Part 6 had already taught me where each field lives.

**My guess before checking:** "Kenji's Organization tab will show the IT department." That was already there from the CSV. What actually changed is the **Direct reports** box at the bottom of his Organization tab: it now lists Maya Torres, and I never opened Kenji's account.

Checked with PowerShell:

```powershell
Get-ADUser mtorres -Properties Title, Department, Manager | Select-Object Name, Title, Department, Manager
Get-ADUser kwatanabe -Properties DirectReports | Select-Object -ExpandProperty DirectReports
```

```
Name        Title                Department Manager
----        -----                ---------- -------
Maya Torres Help Desk Technician IT         CN=Kenji Watanabe,OU=IT,DC=homelab,DC=internal
CN=Maya Torres,OU=IT,DC=homelab,DC=internal
```

The first line is Maya with her manager. The last line is Kenji's direct reports: Maya.

**The same joiner in PowerShell.** Each tab in the GUI is a group of parameters: the New User wizard is the name, logon names, OU and password; the Organization tab is `-Title`, `-Department` and `-Manager`; the Member Of tab is `Add-ADGroupMember`.

```powershell
New-ADUser -Name "Maya Torres" -GivenName "Maya" -Surname "Torres" -DisplayName "Maya Torres" `
    -SamAccountName "mtorres" -UserPrincipalName "mtorres@homelab.internal" `
    -Path "OU=IT,DC=homelab,DC=internal" `
    -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe" `
    -AccountPassword (Read-Host -AsSecureString "Temporary password") `
    -ChangePasswordAtLogon $true -Enabled $true
Add-ADGroupMember -Identity "GRP-IT" -Members "mtorres"
```

![Maya Torres's Organization tab with title, department and manager, and the PowerShell check of Kenji's direct reports](screenshots/p08-01-joiner.png)

**3. Mover, part A: rename an account.**

> **Ticket:** Juana Perez's account was created with the logon name `lala`. Change it to the naming standard (first initial + last name): `jperez`.

In Active Directory Users and Computers → **Sales** OU → Juana Perez → Properties → **Account** tab, I changed both logon names. I did it without looking at the steps.

| Field | Before | After | What it is |
|---|---|---|---|
| User logon name | `lala@homelab.internal` | `jperez@homelab.internal` | The UPN: the modern sign-in name, and the one Entra ID uses |
| User logon name (pre-Windows 2000) | `HOMELAB\lala` | `HOMELAB\jperez` | The SamAccountName: the old-style name. Change both so they match |

**My guesses before checking:**
1. *Will her CN change?* No, it stays the same. **Right:** the CN comes from her full name, and I only changed her logon names.
2. *Is she still in GRP-Sales?* Yes, because I didn't touch her groups. **Right**, and there's a deeper reason: a group points to the account itself, not to its logon name. AD identifies every object by a SID and a GUID that never change, so renaming doesn't break anything that refers to her.

```powershell
Get-ADUser jperez -Properties MemberOf | Select-Object Name, SamAccountName, UserPrincipalName, DistinguishedName, MemberOf
```

```
Name              : Juana Perez
SamAccountName    : jperez
UserPrincipalName : jperez@homelab.internal
DistinguishedName : CN=Juana Perez,OU=Sales,DC=homelab,DC=internal
MemberOf          : {CN=GRP-Sales,OU=Sales,DC=homelab,DC=internal}
```

With five or more properties, PowerShell shows the result as a list instead of a table.

**The same rename in PowerShell** (instead of the GUI, not after it: once renamed, `lala` no longer exists):

```powershell
Set-ADUser lala -SamAccountName jperez -UserPrincipalName "jperez@homelab.internal"
```

![Juana Perez's Account tab with the logon name jperez, and the PowerShell check](screenshots/p08-02-rename.png)

**4. Mover, part B: a transfer from Sales to IT.**

> **Ticket:** Hannah Cole transfers from Sales to IT as a Help Desk Technician, reporting to Kenji Watanabe, effective today.

First, only the move: Active Directory Users and Computers → **Sales** OU → right-click Hannah Cole → **Move…** → **IT**. Then I stopped and checked before touching anything else.

**My guesses:** the CN stays the same and the DN changes to `OU=IT`, because I moved her there. The DC part stays `homelab.internal`. Her department and groups don't change, because those are set in Properties, not by moving her. **Right.**

```powershell
Get-ADUser hcole -Properties Department, MemberOf | Select-Object Name, DistinguishedName, Department, MemberOf
```

| When | DistinguishedName | Department | MemberOf |
|---|---|---|---|
| After the move only | `CN=Hannah Cole,OU=IT,...` | Sales | GRP-Sales |
| After swapping groups | `CN=Hannah Cole,OU=IT,...` | **Sales** | GRP-IT |
| After fixing the Organization tab | `CN=Hannah Cole,OU=IT,...` | IT | GRP-IT |

The middle row shows why I check after every change. The groups were right (GRP-IT added, GRP-Sales removed), but the department still said Sales: the ticket looked finished, and it wasn't. I opened the **Organization** tab again, set Title *Help Desk Technician*, Department *IT* and Manager `kwatanabe`, then **Apply** → OK.

![Three checks of Hannah Cole: after the move, after the group swap with the department still Sales, and after the fix](screenshots/p08-03-mover-check.png)

To finish, I guessed how many names Kenji's Direct reports would show now: two, Maya and Hannah. **Right:** both were there.

```powershell
Get-ADUser hcole -Properties Title, Manager | Select-Object Name, Title, Manager
Get-ADUser kwatanabe -Properties DirectReports | Select-Object -ExpandProperty DirectReports
```

**The same mover in PowerShell.** Each line is one GUI step:

```powershell
Get-ADUser hcole | Move-ADObject -TargetPath "OU=IT,DC=homelab,DC=internal"          # Move… → IT
Set-ADUser hcole -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe"  # Organization tab
Add-ADGroupMember -Identity "GRP-IT" -Members "hcole"                                 # Member Of → Add
Remove-ADGroupMember -Identity "GRP-Sales" -Members "hcole" -Confirm:$false           # Member Of → Remove
```

`Remove-ADGroupMember` asks "Are you sure?" by default, because removing access is the risky direction. `-Confirm:$false` skips the question, which a script needs so it can run without anyone watching.

![Hannah Cole's Member Of tab before (GRP-Sales) and after (GRP-IT)](screenshots/p08-04-mover-groups.png)

**5. Leaver, by GUI (Nov 25).**

> **Ticket:** Liam Carter (Sales) left the company today. Offboard his account.

**My answers before clicking anything:**
1. *Why disable instead of delete?* To keep a record of the account and what it did for a while. **Half right.** Keeping the record matters, but the main reason is that **disabling can be undone and deleting can't**. If HR made a mistake, the manager needs his files, or he's rehired, you re-enable the account. A deleted account is gone (AD's Recycle Bin is off by default), and recreating `lcarter` gives a new SID that none of the old permissions or groups recognize.
2. *Order?* Disable, then remove groups, then move to Leavers: cut access first, then group access, and the move last as the sign the work is done. **Right.**

| Where | What I did |
|---|---|
| Right-click Liam Carter | **Disable Account** |
| Properties → **General** | Description: `Disabled 11/25/2026 - left the company` |
| Properties → **Member Of** | Removed `GRP-Sales`. Domain Users stays: it's his primary group, and AD won't remove it |
| Right-click → **Move…** | **Leavers** |

```powershell
Get-ADUser lcarter -Properties Description, MemberOf | Select-Object Name, Enabled, Description, DistinguishedName, MemberOf
```

```
Name              : Liam Carter
Enabled           : False
Description       : disabled 11/25/2026- left the company
DistinguishedName : CN=Liam Carter,OU=Leavers,DC=homelab,DC=internal
MemberOf          : {}
```

MemberOf is empty even though he's still in Domain Users: AD stores the primary group separately, so MemberOf never lists it. `Get-ADPrincipalGroupMembership lcarter | Select-Object Name` shows it.

![Leaver by GUI: Disable Account on Liam Carter, then Liam in the Leavers OU with the reason in Description](screenshots/p08-05-leaver-gui.png)

**6. Leaver, with my own script (Nov 25).**

> **Ticket:** Marcus Hale (Sales) left today. Offboard him.

The script is the four GUI steps as commands. I wrote each line from commands I'd already run by hand this week; the review turned the names into variables and caught one wrong cmdlet:

| Step | What I wrote first | What the review changed | Final line |
|---|---|---|---|
| 1. Get the user | `$user = Get-ADUser Mhale -Properties MemberOf` | The name became a variable, so the script works for any leaver | `$user = Get-ADUser $SamAccountName -Properties MemberOf` |
| 2. Disable | `Lock-ADAccount mhale` | There's no `Lock-ADAccount`, and a lock isn't what a leaver needs (see below) | `Disable-ADAccount $user` |
| 3. Record why | `Set-ADUser mhale -Department "leavers"` | Right cmdlet; the ticket asks for the Description | `Set-ADUser $user -Description "Disabled $today - left the company"` |
| 4. Remove groups | `Remove-ADGroupMember -Identity grp-sales -Members mhale -confim:$false` | `$group` instead of one group, so it removes all of them; `confim` was missing an r | `Remove-ADGroupMember -Identity $group -Members $user -Confirm:$false` |
| 5. Move | `Get-ADUser mhale \| Move-ADObject -TargetPath "ou=leavers, ..."` | The path was already saved in `$leaversOU` | `$user \| Move-ADObject -TargetPath $leaversOU` |

**What the script needs from me:** only `-SamAccountName`. Step 1 fills `$user` with the account, and the `foreach` fills `$group` with each of the user's groups, one at a time. The same file offboards anyone. The commented version is in [`scripts/Disable-LabLeaver.ps1`](scripts/Disable-LabLeaver.ps1).

I saved it in `C:\Lab` and ran it with `-WhatIf` first:

```
What if: Performing the operation "Set" on target "CN=Marcus Hale,OU=Sales,DC=homelab,DC=internal".
What if: Performing the operation "Set" on target "CN=Marcus Hale,OU=Sales,DC=homelab,DC=internal".
What if: Performing the operation "Set" on target "CN=GRP-Sales,OU=Sales,DC=homelab,DC=internal".
What if: Performing the operation "Move" on target "CN=Marcus Hale,OU=Sales,DC=homelab,DC=internal".
Offboarded Marcus Hale: disabled, 1 group(s) removed, moved to Leavers
```

| What if line | Which line of the script |
|---|---|
| "Set" on Marcus Hale | `Disable-ADAccount`: disabling is a setting on the account |
| "Set" on Marcus Hale | `Set-ADUser -Description` |
| "Set" on **GRP-Sales** | `Remove-ADGroupMember` changes the **group**: the member list lives there, and the user's MemberOf is the mirror AD builds from it |
| "Move" on Marcus Hale | `Move-ADObject` to Leavers |

**My guess before running:** the last line wouldn't tell the truth during `-WhatIf`. **Right:** it said "Offboarded" although nothing had changed, because `Write-Host` doesn't know about `-WhatIf`. The copy in `scripts/` fixes it with `if ($WhatIfPreference)`, the same way `New-LabUsers.ps1` does.

Then the real run: `Offboarded Marcus Hale: disabled, 1 group(s) removed, moved to Leavers`, with no errors.

![Disable-LabLeaver.ps1 in VS Code, the version I ran before the -WhatIf fix](screenshots/p08-06-leaver-script.png)

![Running the leaver script: four -WhatIf lines and a misleading Offboarded line, then the real run](screenshots/p08-07-leaver-script-run.png)

**The leaver events (read Nov 25, evening).** On dc01:

```powershell
Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4725,4729} -MaxEvents 4 | Format-List TimeCreated, Id, Message
```

**4725** = a user account was disabled; **4729** = a member was removed from a security-enabled global group. Both leavers showed up, the one done by GUI and the one done by script: the log doesn't care how a change was made. **My guess:** the Subject (who made the change) would be `labadmin`. **Right:** the log records who did each change, which is what makes it useful in an audit.

![Events 4729 (member removed from GRP-Sales) and 4725 (account disabled) for Marcus Hale, and the start of Liam Carter's 4729, all with labadmin as the subject](screenshots/p08-08-leaver-events.png)

### Part 8 in PowerShell only

For readers who'd rather do this part in PowerShell. Run it on the domain controller as an administrator. Every one of these cmdlets accepts `-WhatIf`: add it to a line first to see what would change, then run it without.

```powershell
# --- Joiner: Maya Torres, IT, Help Desk Technician, reports to Kenji Watanabe ---
New-ADUser -Name "Maya Torres" -GivenName "Maya" -Surname "Torres" -DisplayName "Maya Torres" `
    -SamAccountName "mtorres" -UserPrincipalName "mtorres@homelab.internal" `
    -Path "OU=IT,DC=homelab,DC=internal" `
    -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe" `
    -AccountPassword (Read-Host -AsSecureString "Temporary password") `
    -ChangePasswordAtLogon $true -Enabled $true
Add-ADGroupMember -Identity "GRP-IT" -Members "mtorres"

# --- Mover A: rename lala to jperez (both logon names) ---
Set-ADUser lala -SamAccountName "jperez" -UserPrincipalName "jperez@homelab.internal"

# --- Mover B: Hannah Cole, Sales to IT ---
Get-ADUser hcole | Move-ADObject -TargetPath "OU=IT,DC=homelab,DC=internal"
Set-ADUser hcole -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe"
Add-ADGroupMember -Identity "GRP-IT" -Members "hcole"
Remove-ADGroupMember -Identity "GRP-Sales" -Members "hcole" -Confirm:$false

# --- Leaver: Liam Carter, by hand (the GUI steps as commands) ---
Disable-ADAccount lcarter
Set-ADUser lcarter -Description "Disabled 11/25/2026 - left the company"
Remove-ADGroupMember -Identity "GRP-Sales" -Members "lcarter" -Confirm:$false
Get-ADUser lcarter | Move-ADObject -TargetPath "OU=Leavers,DC=homelab,DC=internal"

# --- Leaver: Marcus Hale, with the script (save it in C:\Lab first) ---
C:\Lab\Disable-LabLeaver.ps1 -SamAccountName mhale -WhatIf
C:\Lab\Disable-LabLeaver.ps1 -SamAccountName mhale

# --- Checks: these only read ---
Get-ADUser mtorres -Properties Title, Department, Manager, MemberOf | Select-Object Name, Title, Department, Manager, MemberOf
Get-ADUser jperez | Select-Object Name, SamAccountName, UserPrincipalName, DistinguishedName
Get-ADUser hcole -Properties Title, Department, Manager, MemberOf | Select-Object Name, Title, Department, Manager, DistinguishedName, MemberOf
Get-ADUser kwatanabe -Properties DirectReports | Select-Object -ExpandProperty DirectReports
Get-ADUser -Filter * -SearchBase "OU=Leavers,DC=homelab,DC=internal" -Properties Description, MemberOf | Select-Object Name, Enabled, Description, MemberOf
```

### Concepts I learned

- **Manager and Direct reports are linked.** You set the manager on the employee, and AD builds the manager's Direct reports list by itself. Direct reports is read-only: you can't type into it.
- **CN means common name**, the object's own name. `CN=Maya Torres,OU=IT,DC=homelab,DC=internal` reads right to left: the domain homelab.internal, the IT OU, and the object called Maya Torres. The CN comes from the full name, not the logon name `mtorres`. Computers have one too (`CN=DC01,OU=Domain Controllers,...`), so it doesn't mean "computer name".
- **Names are labels; the SID and GUID are the identity.** Logon names, the UPN and even the CN can change. AD tracks each object by its SID (used in permissions) and GUID, which never change, so a rename keeps the user's groups and access. Entra ID works the same way with its object ID.
- **Moving an account changes where it lives, not what it can access.** The OU is the account's location (Group Policy and admin permissions apply by OU). Groups decide access. A mover has three parts: the OU, the job details (title, department, manager), and the groups, adding the new ones **and removing the old ones**.
- **Privilege creep.** If you only add the new job's groups, the person keeps the old job's access too. Over a few moves, they collect access no single job needs. Catching this is a big reason access reviews exist.
- **Department is data other systems trust.** In Entra ID, a dynamic group can add people by a rule like `user.department -eq "IT"` (this needs an Entra ID P1 license). A department left as "Sales" would keep someone in Sales groups in the cloud.
- **Disable first, delete much later.** Disabling cuts access at once and can be undone. Companies usually keep a leaver disabled for 30–90 days, for audits, handovers and rehires, and only then delete it. The Leavers OU makes them easy to find for that cleanup.
- **The primary group isn't in MemberOf.** Every user's primary group (Domain Users) is stored separately, so MemberOf never lists it. A script that removes every group in MemberOf can't trip over Domain Users.
- **Locked is not disabled.** A lockout happens by itself after too many wrong passwords and ends by itself after the lockout duration (15 minutes here). Disabled is set by an admin and stays until an admin re-enables it. A leaver gets disabled.
- **What makes it a script.** The same commands I typed by hand, with the names swapped for variables. I give it one input (`-SamAccountName`); it fills `$user` and `$group` itself, so one file works for every leaver.
- **Where the users live, and where they can sign in.** They're real accounts, stored in AD's database on dc01 (`C:\Windows\NTDS\ntds.dit`). Any computer joined to the domain can sign them in. Right now the only one is dc01, and a domain controller only lets administrators sign in, so the `runas` test in Part 7 was the only way to try their passwords. In Part 10 a Windows 11 client joins the domain, and these users can sign in there.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| After the transfer, Hannah's department still said Sales | I ran the check command after finishing the ticket. MemberOf showed GRP-IT, but Department hadn't changed | My Organization tab change hadn't been saved | Opened the Organization tab again, set Title, Department and Manager → Apply → OK, then ran the check again: IT | A ticket isn't done until a check proves it. Check every field the ticket asked for, not just the one you remember changing |
| The script was "not recognized" | Same error as Part 6, so I checked the file name first | Notepad had saved it as `Disable-LabLeaver.ps1.txt` | `Rename-Item C:\Lab\Disable-LabLeaver.ps1.txt Disable-LabLeaver.ps1` | In any Save As window, type the name in double quotes (`"Disable-LabLeaver.ps1"`) so Windows doesn't add `.txt`, or save scripts from PowerShell ISE |
| "A parameter cannot be found that matches parameter name 'WhatIf\'" | The error quotes the exact name it didn't recognize: `WhatIf\` | A stray backslash at the end of `-WhatIf` | Ran it again without the `\` | Read the error literally: it usually names the exact thing that's wrong |

## Part 9: Connect home and Azure with Tailscale

*Nov 25, 2026*

The domain controller is in Azure and the client VM is on my Mac, in two different networks. Tailscale connects them, the way a remote employee's laptop reaches a company's domain controller.

### How Tailscale works

Every device I sign in to Tailscale with my account (Mac, iPhone, laptop, dc01, the VM) joins my **tailnet** and gets a `100.x.x.x` address that stays the same wherever the device is. Devices talk through encrypted WireGuard tunnels, directly when they can and through Tailscale's relays when a firewall is in the way, still encrypted end to end. The admin console only hands out keys and settings; my traffic doesn't go through it. You join by signing in, not by being on the right network: an identity-based network, the same Zero Trust idea as Global Secure Access in Entra.

dc01 has two addresses: **10.0.0.4**, its private address in Azure (the one Active Directory and its DNS know), and **100.117.68.49** on the tailnet. Normally only machines inside Azure can reach 10.0.0.4, so two settings bridge the gap:

```
 Windows 11 VM (on my Mac)                                     dc01 (Azure)
 tailnet 100.x.x.x  ◀═══ encrypted tunnel ═══▶   tailnet 100.117.68.49
                                                  Azure   10.0.0.4   ◀ what AD and DNS call "dc01"

 1. "Where is homelab.internal?"  → split DNS sends the question to 10.0.0.4
 2. Answer: "dc01 is 10.0.0.4"    → the approved route carries that traffic through the tunnel
```

### Steps

**1. Install Tailscale on dc01.** `ipconfig` showed dc01's private IPv4 address, `10.0.0.4`. I installed Tailscale from tailscale.com/download/windows, signed in with my personal account, and ran in PowerShell as administrator:

```powershell
tailscale set --accept-dns=false --advertise-routes=10.0.0.4/32
tailscale ip -4     # 100.117.68.49
```

| Setting | Why |
|---|---|
| `--accept-dns=false` | Tailscale leaves dc01's DNS settings alone. A domain controller has to keep using itself for DNS, or Active Directory breaks |
| `--advertise-routes=10.0.0.4/32` | dc01 offers to carry tailnet traffic for its Azure address. `/32` means that one address only, so the tailnet reaches dc01 and nothing else in Azure: least privilege |
| Tray icon → Preferences → **Run unattended** | On Windows, Tailscale disconnects when nobody is signed in, for example after every start. Unattended keeps it connected |

In a real company, Tailscale wouldn't go on the domain controller itself, because it adds a second network adapter to the DC. It would run on a small separate VM acting as the router. For a lab, the DC is fine.

**2. Approve the route and set up split DNS in the admin console.**

| Where | What I did | What it means |
|---|---|---|
| **Machines** → dc01 (**Subnets** badge) → ⋯ → **Edit route settings** | Checked `10.0.0.4/32` → Save | dc01 *offered* the route; the admin has to *approve* it before any device can use it. One side asks and the admin allows it, like admin consent in Entra |
| **DNS** → Nameservers → Add nameserver → Custom | `10.0.0.4`, **Restrict to domain** `homelab.internal` (split DNS) | Only questions ending in `homelab.internal` go to dc01; everything else goes to my normal DNS |

**My guess on why split DNS instead of sending all DNS to dc01:** I didn't know. **The answer:** dc01 is stopped most of the day. If every DNS question went to dc01, my Mac and iPhone couldn't look up any website while it's off. With split DNS, only `homelab.internal` stops answering.

![Tailscale split DNS: homelab.internal resolved by 10.0.0.4](screenshots/p09-01-split-dns.png)

**3. Install Tailscale on the VM and test the path to dc01.** On the VM I installed Tailscale, signed in with the same account, and turned on **Run unattended** and **Use Tailscale DNS settings**. Unattended matters even more on the client: a domain user signs in at the lock screen, before anyone is signed in, and Tailscale has to be connected by then so the VM can reach dc01.

Then I tested DNS and the connection before joining:

```powershell
Resolve-DnsName dc01.homelab.internal
Resolve-DnsName _ldap._tcp.dc._msdcs.homelab.internal -Type SRV
Test-NetConnection 10.0.0.4 -Port 389
```

| Command | What it asks | Result |
|---|---|---|
| `Resolve-DnsName dc01.homelab.internal` | What's dc01's address? | `10.0.0.4`, answered by dc01 through split DNS |
| `Resolve-DnsName _ldap._tcp.dc._msdcs.homelab.internal -Type SRV` | Where are this domain's controllers? Every computer asks this before joining or signing in | `dc01.homelab.internal`, with its address `10.0.0.4` in the Additional section |
| `Test-NetConnection 10.0.0.4 -Port 389` | Can I reach dc01 on LDAP, the port computers use to query AD? | `TcpTestSucceeded : True`, through `InterfaceAlias : Tailscale` from the VM's tailnet address: the approved route works |

**My guess:** 10.0.0.4, because the VM first asks DNS for the name. **Right.** dc01 registered its main Azure address in AD's DNS; its Tailscale address isn't there. The route is what makes that Azure address reachable from home.

![From the VM: Resolve-DnsName for dc01 and the domain's SRV record, and Test-NetConnection to 10.0.0.4 on port 389 through the Tailscale interface](screenshots/p09-02-vm-dns-tests.png)

### Concepts I learned

- **Who can reach what.** By default, every device in a tailnet can reach every other device on any port, in both directions: the VM and my Mac can reach dc01, and dc01 can reach my Mac. Nobody on the internet can reach any of it. If a cloud server in the tailnet were compromised, it would sit next to my Mac, so the next step is Tailscale access rules: the VM and the Mac can reach dc01, and dc01 can't reach my Mac.
- **Advertise is a request; approve is the permission.** A route does nothing until an admin approves it.
- **Run unattended is server mode.** Tailscale runs as the system instead of inside my signed-in session, so the device stays on the tailnet whenever it's powered on, even with nobody signed in, and anyone who signs in to that Windows machine uses the same tailnet connection. That's right for a server and for a VM only I use. The protection is the same as for any always-on device: keep it updated, and limit what it can reach with Tailscale access rules.
- **The VM is its own device on the tailnet.** It runs inside the Mac but has its own Tailscale and its own tailnet address (100.86.14.98), and its traffic to dc01 goes through its own tunnel. The Mac doesn't need to be in the tailnet for the lab; the admin console is a website that works from any browser.

## Part 10: Join the Windows 11 VM and sign in as a domain user

*Nov 25–28, 2026*

With Tailscale working, the VM can find dc01 by name. Now it joins the domain, and an employee signs in to it with her domain account.

### Steps

**1. Take a snapshot first.** In VMware Fusion, open the VM's snapshots (Virtual Machine → Snapshots) and take one. Mine is Snapshot 2, taken on Nov 25 at 10:42 pm, right before the join; a name like `Before domain join` makes it easier to find later. If the join goes wrong, going back to the clean state is one click.

![VMware Fusion snapshots: Snapshot on Nov 12, after setting up the VM, and Snapshot 2 on Nov 25 at 10:42 pm, right before the domain join](screenshots/p10-01-snapshot.png)

**2. Join the domain (Nov 25, late).** On the VM: Settings → System → About → **Domain or workgroup** → Change → Member of **Domain** `homelab.internal`, with the credentials of `HOMELAB\labadmin`. Windows accepted the join and asked to restart, which it only does after creating the computer account in AD. During the restart, **VMware Fusion itself crashed on the Mac**, and kept crashing every time it opened (see Troubleshooting).

![Joining WIN11-LAB01 to homelab.internal and the Welcome to the homelab.internal domain message](screenshots/p10-02-join.png)

**3. Sign in as a domain user for the first time (Nov 28).** With dc01 running and VMware working again, at the VM's sign-in screen: **Other user** → `HOMELAB\mtorres` → her temporary password → Windows made me choose a new one, because the account was created with *User must change password at next logon*.

```powershell
whoami
```

```
homelab\mtorres
```

The VM sent Maya's sign-in to dc01 in Azure, through Tailscale, before anyone was signed in on the VM. That's why both machines run Tailscale unattended. A domain controller in the cloud, a computer at home, and an employee signing in with her domain account: Lab 1 works end to end.

![Signing in as HOMELAB\mtorres on the VM and changing the temporary password](screenshots/p10-03-first-signin.png)

![whoami showing homelab\mtorres](screenshots/p10-04-whoami.png)

**4. Get your local account back, if you need to.** After the join, the VM asked for a password for my original local account on the VM, and I didn't remember setting one. Most likely it used a PIN or no password before, and domain-joined Windows can turn PIN sign-in off. I signed in as `HOMELAB\labadmin` and reset it in **Computer Management → Local Users and Groups → Users → my local account → Set Password**.

**My guess:** labadmin wouldn't be allowed to change passwords on the VM, because it's a domain account, not one of the VM's. **Wrong:** joining a domain automatically adds the domain's **Domain Admins** group to the computer's local **Administrators** group (`net localgroup Administrators` shows it). So a domain admin is an admin on every joined computer.

### Concepts I learned

- **`HOMELAB\labadmin` means "the account labadmin in the domain HOMELAB".** The part before the `\` tells Windows which account database to check: the domain, not the VM's own local accounts. `labadmin@homelab.internal` (the UPN) means the same thing.
- **Joining a computer creates an account for the machine.** That's why the join asks for domain credentials: it needs an account allowed to create computer objects. Windows sends them to the DC through Kerberos, encrypted, and doesn't keep them. From then on the computer uses its own account and its own password, which it changes by itself every 30 days.
- **Typing a Domain Admin password on a workstation is fine in a lab, not in a company.** Companies avoid it: a dedicated join account allowed to create computers in one OU only, computer accounts created ahead of time, or automatic enrollment (Windows Autopilot with Entra join and Intune, where the user signs in with their own work account). By default any domain user can join up to 10 computers, and many companies set that quota to 0 so only IT can.
- **Which account lives where.** My original account on the VM is a local account: it lives only on that VM. `HOMELAB\labadmin` and `HOMELAB\mtorres` live in AD on dc01: the VM doesn't store them, it asks dc01 to check the password. One account works on every computer joined to the domain.
- **A Domain Admin is an admin on every joined computer.** That's why Domain Admin accounts are the top target for attackers, and why companies use tiering (domain admin accounts only on domain controllers), **Windows LAPS** for each computer's local admin password (stored in AD or Entra ID), and just-in-time admin rights (PIM in Entra).
- **Azure's "Reset password" button doesn't work on a domain controller.** It resets the local admin account created with the VM, and a domain controller has no local accounts. If the only domain admin's password is lost, the options are another domain admin, running a script on the DC from Azure (Run Command), or a restore. So keep a second admin account, the same idea as Entra's emergency access accounts. It also means anyone with enough Azure permissions on the DC's VM can make themselves domain admin.
- **Passwords expire, including the admin's.** The default policy expires passwords after 42 days, and an expired domain admin password can lock you out of RDP on an Azure DC. Check `Get-ADUser labadmin -Properties PasswordLastSet, PasswordNeverExpires` and change it before it expires.

### Troubleshooting

| Problem | How I diagnosed it | What it meant | Fix | What I learned |
|---|---|---|---|---|
| After the join asked for a restart, the VM stopped and macOS showed "VMware Fusion quit unexpectedly" | The message came from macOS about the VMware app, not from Windows. Reopen crashed again; Activity Monitor showed no VMware process left running; restarting the Mac didn't help either | The crash is in VMware Fusion on the Mac, not in Windows or the domain. The join had already happened, since Windows only asks to restart after the computer account exists | After a few more launch attempts with the VM back in its usual folder, Fusion opened and the VM started normally. The root cause wasn't found; the next step would have been moving Fusion's saved state and preferences aside, then reinstalling | Read who is reporting the error before you troubleshoot: a macOS pop-up about the app points to the host, not the guest |
| After the join, my local account asked for a password I didn't remember | Joining a domain doesn't change local passwords, so the sign-in method had changed, not the password | Likely a PIN or blank password before, and the domain-joined VM no longer offered PIN sign-in | Signed in as `HOMELAB\labadmin` (a local admin through Domain Admins) and set a new password for my local account | Keep a known password on every admin account, and in a company let Windows LAPS manage local admin passwords |

## Sessions and cleanup

### At the start of every session

From Part 5 on, every session starts the same way:

1. Start dc01 and wait until it's running:

   ```bash
   az vm start --resource-group rg-lab1 --name dc01
   ```

2. Connect with the RDP file from the portal (Part 4) and sign in as `HOMELAB\labadmin`. If you're on another network, or your home IP changed, update the RDP rule first (Part 5).
3. Run `net share` and check that `SYSVOL` and `NETLOGON` are still there (Part 5).

### After every session

- Deallocate dc01 and check that it's really off. Stopping from inside Windows isn't enough: the VM has to say **VM deallocated** for compute billing to stop.

  ```bash
  az vm deallocate --resource-group rg-lab1 --name dc01
  az vm show -d --resource-group rg-lab1 --name dc01 --query powerState --output tsv   # VM deallocated
  ```

- Shut down the Windows 11 VM in VMware Fusion.
- Delete any temporary NSG rule, like the one for a phone's hotspot (Part 5).

### When you finish the lab for good

- Delete the resource group. This deletes everything inside it: the VM, its disk, the public IP, the network, the NSG and the auto-shutdown schedule. It can't be undone.

  ```bash
  az group delete --name rg-lab1
  ```

- Remove dc01 and the VM from the Tailscale admin console: **Machines** → ⋯ → **Remove**.
- Delete the VM in VMware Fusion if you don't need it anymore.
- Look for a `NetworkWatcherRG` resource group too: Azure creates it by itself the first time a virtual network is made in a region, so deleting `rg-lab1` doesn't remove it.

## What's next

- **Lab 2:** sync these AD users to Microsoft Entra ID with Cloud Sync, the start of hybrid identity for the SC-300.
- **Hardening I still want to do:**
  - Run the VM under a standard (non-admin) macOS user.
  - Tailscale access rules, so the VM and my Mac can reach dc01 but dc01 can't reach my Mac.
  - RDP to dc01 through Tailscale, then delete the public RDP rule.
  - A second domain admin account, and a new password for `labadmin` before the 42-day expiry.
