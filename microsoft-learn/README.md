# Microsoft Learn

Modules I completed for the SC-300 and to prepare for my Azure labs.

| Module | Path | Completed | Result |
|---|---|---|---|
| Implement initial configuration of Microsoft Entra ID | SC-300 · Implement an identity management solution | Nov 11, 2026 | Knowledge check passed on the first try |
| Create, configure, and manage identities | SC-300 · Implement an identity management solution | Nov 14, 2026 | Knowledge check: 90% |
| Describe the core architectural components of Azure | AZ-900 | Nov 14, 2026 | |
| Describe Azure compute and networking services | AZ-900 | Nov 16, 2026 | |

## Azure compute services (AZ-900)
*Nov 16, 2026*

- Azure is Microsoft's cloud platform for almost everything.
- Microsoft Entra ID validates sign-ins (authentication).
- This module covered virtual machines, containers and Kubernetes, and Azure Functions and App Service.
- **Virtual machines (VMs):** full control over the operating system.
- **Containers:** they work at the operating system level and share the host's OS. They scale easily, but you have less control over how they run underneath.
- **Azure Functions and App Service:** made specifically to run applications. They're flexible in how they handle incoming and outgoing traffic, but they're the least controllable and customizable.

## Active Directory vs Microsoft Entra ID
*Nov 16, 2026*

- Active Directory (AD DS) runs on-premises and does both jobs there: it stores users and authenticates them.
- Microsoft Entra ID is the cloud identity service that manages users for the cloud.
- Signing in to a domain-joined PC uses Kerberos, checked by Active Directory.
- Signing in to Outlook on the web goes through Microsoft Entra ID, using OpenID Connect and OAuth 2.0.
