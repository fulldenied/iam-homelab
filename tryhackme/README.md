# TryHackMe

Rooms I completed while preparing for the SC-300, with what I learned in my own words.

| Room | Completed | Notes |
|---|---|---|
| Pre Security: Networking (5 rooms, What is Networking? to Extending Your Network) | Oct 28, 2026 | |
| Windows Command Line | Oct 29, 2026 | [Notes](#windows-command-line) |
| Windows PowerShell | Oct 31, 2026 | [Notes](#windows-powershell) |
| Active Directory Basics | Nov 4, 2026 | [Notes](#active-directory-basics) |
| Windows Fundamentals 2 and 3 | Nov 9, 2026 | |
| Intro to Endpoint Security | Nov 10, 2026 | |
| Core Windows Processes | Nov 11, 2026 | |

## Windows Command Line
*Oct 29, 2026*

- **Network connections:** `netstat` shows active connections, the ports in use, and their state, and which application owns each one.
- **Navigating the file system:** move through folders with `cd` and list their contents with `dir`. `cd` with no arguments shows the current directory (where I am).
- **Connectivity:** `ping` sends ICMP packets to check if a host is reachable.
- **Processes:** `tasklist` lists running processes and `taskkill` ends one.
- **Environment variables:** `set` shows the system's environment variables.
- **Permissions:** `whoami /groups` shows the groups my account belongs to, including whether I have administrator rights.
- **Getting help:** adding `/?` to any command (for example, `netstat /?`) shows how to use it and its options. This is the most useful one.

## Windows PowerShell
*Oct 31, 2026*

- **How PowerShell works:** I understand the logic behind how commands are built, so I don't need to memorize them.
- **Finding the commands I need:** I can look up commands and how to use them on my own (`Get-Command`, `Get-Help`, `-Examples`).
- **Objects and properties:** PowerShell is object-oriented. Commands return objects, and each object has properties I can work with.
- **Why it matters:** once you have practice, PowerShell is very efficient for doing tasks and automating them with reusable scripts.

## Active Directory Basics
*Nov 4, 2026 · notes cover tasks 6–8*

### Group Policy Objects (GPOs)
- GPOs are linked to OUs and apply their settings to the users and computers inside that OU.
- This makes it easier to manage settings consistently for each OU.
- `gpupdate /force` applies GPO changes on a machine right away.

### Kerberos
- Kerberos is the current default authentication protocol in Windows domains.
- It is ticket-based: when a user logs in, they receive a TGT (Ticket Granting Ticket).
- The TGT is used to request tickets for each service, so credentials don't have to be sent again.

### Trees and forests
- A tree is a group of domains that share the same namespace (e.g., one company with a domain for each country or location).
- A forest is a group of trees with different namespaces.

### Trusts
- A trust relationship lets users from one domain access certain resources in another domain.
- One-way trust: if Domain A trusts Domain B, users in B can access resources in A.
- Two-way trust: users in both domains can access resources in the other.
