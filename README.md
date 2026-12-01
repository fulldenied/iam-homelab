# Identity & Access Management Home Lab

Learn identity and access management (IAM) by building it. The goal is to rebuild a small company's identity system at home and run it the way IT teams do: accounts, groups and policies, plus the everyday work of people joining, moving and leaving.

Each lab has a step-by-step guide you can follow on your own Mac, and the notes behind it: what I expected before each command, what broke and how I fixed it.

**Project page:** [fulldenied.github.io/iam-homelab](https://fulldenied.github.io/iam-homelab/), the whole project on one page.

**En español:** [página del proyecto](https://fulldenied.github.io/iam-homelab/es/) · [guía del Lab 1](lab1-active-directory/README.es.md)

## Who it's for

- **Studying for an identity certification.** Lab 1 builds the on-premises Active Directory that Lab 2 syncs to Microsoft Entra ID: the hybrid setup the SC-300 covers.
- **Moving from help desk into IAM.** Practice the work behind the tickets: onboarding and offboarding, a lockout traced to its source, access given through groups.
- **On a Mac, with no server at home.** The Windows 11 computer runs on your Mac and the server runs in Azure, for about $12 if you turn it off between sessions.
- **Running IT for a small business.** Try Group Policy, bulk account creation or an offboarding script on a test domain before you touch real accounts.
- **Hiring for an identity role.** Start with [Lab 1 at a glance](#lab-1-at-a-glance), then read the [notes](lab1-active-directory/NOTES.md) to see how I work through a problem.

## Labs

| Lab | What it covers | Status |
|---|---|---|
| [Lab 1: Active Directory in Azure](lab1-active-directory/) | A domain controller in Azure built with the Azure CLI, OUs and groups, a lockout policy, bulk accounts and joiner/mover/leaver scripts in PowerShell, and a Windows 11 computer at home joined over Tailscale. About 15 hours. | Done · Nov 2026 |
| [Lab 2: Microsoft Entra ID](lab2-entra-id/) | Sync Lab 1's accounts to Entra ID, then MFA, Conditional Access, Intune, PIM, access reviews and SSO | Planned · Dec 2026 |
| [Incident response](incident-response/) | Contain an endpoint with Microsoft Defender for Business and work through a compromised account | Planned · Dec 2026 |
| [AI security](AI-Security/) | Prompt injection against a local LLM (Ollama + Qwen 3.5), mapped to the OWASP Top 10 for LLM Applications | Done · Nov 2026 |

## Lab 1 at a glance

[![Identity Lab 01, Active Directory in Azure: a Windows 11 VM at home signs in to homelab.internal over Tailscale. Joiner, mover and leaver across 28 lab accounts](lab1-active-directory/screenshots/00-cover.jpg)](lab1-active-directory/)

- **What I built:** a domain controller in Azure that only accepts Remote Desktop from my IP, 28 accounts created and managed with PowerShell, a lockout policy traced through the Security log, and a computer at home that joins the domain.
- **Build it yourself:** the [step-by-step guide](lab1-active-directory/) ([en español](lab1-active-directory/README.es.md)) takes about 15 hours, in ten sessions. Azure cost me $11.79.
- **The reasoning:** the [notes](lab1-active-directory/NOTES.md) have the same steps with my guesses, my decisions and every problem I fixed.

## Study notes

- [Cheat sheet](cheatsheets/): every command from Lab 1, grouped by what it's for
- [Learning log](learning-log.md): skills from each lab and where each one is documented
- [TryHackMe](tryhackme/): networking, Windows, Active Directory and endpoint security fundamentals
- [Microsoft Learn](microsoft-learn/): SC-300 and AZ-900 modules
