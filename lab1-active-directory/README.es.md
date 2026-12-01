# Lab 1: Active Directory en Azure

[English](README.md) · **Español**

![Identity Lab 01: una VM de Windows 11 en casa inicia sesión en homelab.internal a través de Tailscale; altas, cambios y bajas en 28 cuentas del laboratorio](screenshots/00-cover.jpg)

## Unas 15 horas si lo haces tú mismo

Diez sesiones de 1.5 horas aproximadamente. Azure me cobró $11.79. Necesitas una Mac con Apple silicon, VMware Fusion Pro (gratis), una cuenta gratuita de Azure y Tailscale (gratis).

Monta desde cero el sistema de identidades de una empresa pequeña: un controlador de dominio en Azure, 28 cuentas de usuario administradas con PowerShell y una computadora con Windows 11 en casa que se une al dominio. Aquí va el paso a paso.

![Cómo funciona: la VM de Windows 11 en una MacBook inicia sesión en dc01 en Azure a través de Tailscale, el acceso de administrador a dc01 es por Escritorio remoto, y el dominio homelab.internal tiene Sales (14), IT (12) y Leavers (2 deshabilitadas)](screenshots/00-how-it-works.jpg)

Las capturas están en inglés, así que los nombres de menús y botones aparecen igual que en pantalla. ¿Quieres la versión larga, con lo que esperaba antes de cada comando, lo que salió mal y por qué elegí cada cosa? Está en [NOTES.md](NOTES.md) (en inglés).

**Contenido:** [1. VM de Windows 11](#1-una-vm-de-windows-11-en-la-mac) · [2. Azure y la CLI](#2-cuenta-de-azure-presupuesto-y-la-cli) · [3. El servidor](#3-la-vm-del-controlador-de-dominio) · [4. Promoverlo](#4-rdp-y-promoción-a-controlador-de-dominio) · [5. OUs y grupos](#5-ous-y-grupos) · [6. 25 usuarios desde un CSV](#6-25-usuarios-desde-un-csv) · [7. Política de bloqueo](#7-política-de-bloqueo) · [8. Altas, cambios y bajas](#8-altas-cambios-y-bajas) · [9. Tailscale](#9-tailscale-entre-casa-y-azure) · [10. Unirse y entrar](#10-unirse-al-dominio-e-iniciar-sesión) · [Cada sesión](#cada-sesión)

## 1. Una VM de Windows 11 en la Mac

Esta VM es la computadora del empleado. El servidor va en Azure porque una Mac con Apple silicon solo corre sistemas Arm, y Windows Server solo existe para x64.

1. Descarga **VMware Fusion Pro** desde el Broadcom Support Portal e instálalo. No necesita licencia.

   ![About VMware Fusion: Professional 26H1u1](screenshots/p01-01-fusion-version.png)

2. **File → New → Get Windows from Microsoft** → Windows 11. Fusion descarga la versión Arm por ti.
3. Cuando pregunte por el cifrado, elige **Only the files needed to support a TPM**. Guarda esa contraseña en tu gestor de contraseñas.

   ![Cifrado: solo se cifran los archivos que necesita el TPM virtual](screenshots/p01-02-tpm-encryption.png)

4. Instala **Windows 11 Pro**. La edición Home no se puede unir a un dominio. Si la instalación se queda en "Let's connect you to a network", ve a Virtual Machine → Install VMware Tools, y luego **Install driver** → la unidad de Tools → `vmxnet3`.

   ![Configuración General de la VM: Windows 11 Pro, 64 bits, creada el 12 de noviembre de 2026](screenshots/p01-03-windows-11-pro.png)

5. Instala **VMware Tools** (Virtual Machine → Install VMware Tools) y comprueba que esté corriendo:

   ```powershell
   Get-Service vmtools
   ```

   ![Get-Service vmtools: Running](screenshots/p01-04-vmware-tools.png)

6. Cambia el nombre del equipo a `WIN11-LAB01` (Settings → System → About) y reinicia. La mía tiene 4 núcleos, 8 GB de memoria, un disco de 64 GB y red NAT.

   ![Configuración de la VM: 4 núcleos, 8192 MB de memoria, red en Share with my Mac](screenshots/p01-05-vm-settings.png)

7. Toma una instantánea (Virtual Machine → Snapshots).

[Mis notas de la Parte 1 (en inglés)](NOTES.md#part-1-a-windows-11-vm-on-the-mac)

## 2. Cuenta de Azure, presupuesto y la CLI

1. Crea una cuenta gratuita de Azure con una cuenta de Microsoft **personal**.
2. Antes de crear nada: **Cost Management → Budgets → Add**, $20 al mes con alertas.

   ![Costo hasta ahora: $11.79 de un presupuesto de $20. Casi todo es el disco, que se cobra aunque la VM esté apagada](screenshots/p02-01-budget.png)

3. Instala Homebrew y la CLI de Azure, y luego inicia sesión:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   brew install azure-cli
   az login
   ```

   ![brew --version y az version en la Mac](screenshots/p02-02-brew-az-version.png)

[Mis notas de la Parte 2 (en inglés)](NOTES.md#part-2-azure-account-budget-and-the-azure-cli)

## 3. La VM del controlador de dominio

Crea el grupo de recursos y la VM, sin puertos abiertos a internet. La CLI te pide la contraseña del administrador.

```bash
az group create --name rg-lab1 --location centralus
az vm create --resource-group rg-lab1 --name dc01 \
  --image MicrosoftWindowsServer:WindowsServer:2025-datacenter-g2:latest \
  --size Standard_D2s_v7 --location centralus \
  --admin-username <admin-username> --nsg-rule NONE
```

Si un tamaño no está disponible en una suscripción gratuita, `az vm list-skus --location centralus --size Standard_D2 --output table` te muestra cuáles sí.

Luego, un apagado automático cada noche (la hora va en UTC: 0300 = 9:00 pm, hora del centro de EE. UU.), y apágala:

```bash
az vm auto-shutdown --resource-group rg-lab1 --name dc01 --time 0300 --location centralus
az vm deallocate --resource-group rg-lab1 --name dc01
```

![dc01 en el portal: Windows Server 2025, Standard D2s v7, Central US, detenida (deallocated)](screenshots/p03-01-dc01-overview.png)

[Mis notas de la Parte 3 (en inglés)](NOTES.md#part-3-create-the-domain-controller-vm-in-azure)

## 4. RDP y promoción a controlador de dominio

1. Permite RDP (puerto 3389) **solo desde tu propia IP**: `dc01` → Networking → Create port rule → Inbound.

   ![Regla del NSG: RDP por TCP 3389 solo desde mi IP](screenshots/p04-01-nsg-rdp-rule.png)

2. Enciende la VM, descarga el archivo RDP (Connect → Native RDP) y ábrelo con Windows App.
3. En PowerShell, dentro de dc01, instala el rol:

   ```powershell
   Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
   ```

4. En Azure, pon la IP privada de dc01 en **Static**: un controlador de dominio no puede cambiar de dirección.

   ![IP privada estática 10.0.0.4 en la interfaz de red](screenshots/p04-02-static-private-ip.png)

5. Promuévelo a primer controlador de dominio de un bosque nuevo:

   ```powershell
   Install-ADDSForest -DomainName "homelab.internal" -DomainNetbiosName "HOMELAB" -InstallDns `
     -SafeModeAdministratorPassword (Read-Host -AsSecureString "DSRM password")
   ```

   ![Asistente de promoción: bosque nuevo homelab.internal, nombre NetBIOS HOMELAB](screenshots/p04-03-promotion-new-forest.png)

6. Después del reinicio, `net share` debe mostrar **SYSVOL** y **NETLOGON**, y dc01 aparece en Domain Controllers.

   ![net share con SYSVOL y NETLOGON](screenshots/p04-04-net-share.png)

   ![dc01 en la OU Domain Controllers](screenshots/p04-05-domain-controllers.png)

[Mis notas de la Parte 4 (en inglés)](NOTES.md#part-4-open-rdp-and-promote-dc01-to-a-domain-controller)

## 5. OUs y grupos

Tres OUs (**Sales**, **IT**, **Leavers**) y sus grupos (**GRP-Sales**, **GRP-IT**, **GRP-IT-Admins**), de tipo Global y Security. Si estás en otra red, primero agrega una regla de RDP para esa IP.

![Reglas del NSG: RDP desde casa y desde el hotspot de mi teléfono](screenshots/p05-01-nsg-hotspot-rule.png)

![Creando la OU Sales y el grupo de seguridad GRP-IT](screenshots/p05-02-ou-and-group.png)

Lo mismo en PowerShell, y una comprobación:

```powershell
New-ADOrganizationalUnit -Name "Sales" -Path "DC=homelab,DC=internal"
New-ADGroup -Name "GRP-IT-Admins" -GroupScope Global -GroupCategory Security -Path "OU=IT,DC=homelab,DC=internal"
Get-ADOrganizationalUnit -Filter * | Select-Object Name, DistinguishedName
Get-Service NTDS, DNS, Netlogon, DFSR, Kdc | Select-Object Name, Status, DisplayName
```

![Los servicios que hacen de dc01 un controlador de dominio, todos corriendo](screenshots/p05-03-dc-services.png)

[Mis notas de la Parte 5 (en inglés)](NOTES.md#part-5-ous-and-groups)

## 6. 25 usuarios desde un CSV

Primero un usuario a mano, con una contraseña temporal que debe cambiar la primera vez que inicie sesión.

![Asistente de usuario nuevo: contraseña temporal, debe cambiarla en el próximo inicio de sesión](screenshots/p06-01-manual-user.png)

Luego el resto desde [`users.csv`](scripts/users.csv) con [`New-LabUsers.ps1`](scripts/New-LabUsers.ps1): lee cada fila, se salta los usuarios que ya existen, crea el usuario y lo agrega a su grupo.

![users.csv con 25 usuarios](screenshots/p06-02-csv-in-vscode.png)

![El ciclo del script](screenshots/p06-03-script-in-vscode.png)

Copia los dos archivos a `C:\Lab` en dc01 (en el Bloc de notas, guarda como **All files** para que no agregue `.txt`). Córrelo primero con `-WhatIf`: muestra lo que haría sin cambiar nada.

```powershell
cd C:\Lab
.\New-LabUsers.ps1 -WhatIf
.\New-LabUsers.ps1
```

![La prueba con -WhatIf](screenshots/p06-04-whatif.png)

![La corrida real, y luego 16 usuarios en Sales y 10 en IT](screenshots/p06-05-real-run.png)

Un empleado nuevo es solo una fila nueva: córrelo otra vez y solo crea esa.

![Una segunda corrida que se salta los usuarios existentes y crea solo a Juana Perez](screenshots/p06-06-second-run.png)

[Mis notas de la Parte 6 (en inglés)](NOTES.md#part-6-bulk-user-provisioning-from-a-csv)

## 7. Política de bloqueo

Group Policy Management → **Default Domain Policy** → Account Lockout Policy: **10** intentos, **15** minutos bloqueada, el contador se reinicia a los **15** minutos.

![Antes: LockoutThreshold 0](screenshots/p07-01-default-policy.png)

![La política de bloqueo en la Default Domain Policy](screenshots/p07-02-lockout-gpo.png)

```powershell
gpupdate /force
Get-ADDefaultDomainPasswordPolicy
```

![Después: LockoutThreshold 10](screenshots/p07-03-policy-applied.png)

Para probarla, equivócate a propósito con la contraseña de un usuario usando `runas /user:HOMELAB\obennett cmd` hasta que se bloquee.

![Error 1326 con una contraseña incorrecta, y luego 1909 cuando la cuenta se bloquea](screenshots/p07-04-lockout-test.png)

Event Viewer → Security → el evento **4740** muestra quién quedó bloqueado y desde qué computadora. Desbloquea la cuenta en su pestaña **Account**.

![Evento 4740: cuenta bloqueada](screenshots/p07-05-event-4740.png)

![Desbloqueada: LockedOut False](screenshots/p07-06-unlock.png)

[Mis notas de la Parte 7 (en inglés)](NOTES.md#part-7-password-and-account-lockout-policy)

## 8. Altas, cambios y bajas

En IAM se les dice joiner, mover y leaver.

**Alta (joiner).** Maya Torres entra a IT como Help Desk Technician y le reporta a Kenji Watanabe.

```powershell
New-ADUser -Name "Maya Torres" -GivenName "Maya" -Surname "Torres" -SamAccountName "mtorres" `
  -UserPrincipalName "mtorres@homelab.internal" -Path "OU=IT,DC=homelab,DC=internal" `
  -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe" `
  -AccountPassword (Read-Host -AsSecureString "Temporary password") -ChangePasswordAtLogon $true -Enabled $true
Add-ADGroupMember -Identity "GRP-IT" -Members "mtorres"
```

![La pestaña Organization de Maya, y los reportes directos de Kenji](screenshots/p08-01-joiner.png)

**Cambio A (mover): un cambio de nombre.** El nombre de inicio de sesión de Juana Perez pasa de `lala` a `jperez`.

```powershell
Set-ADUser lala -SamAccountName jperez -UserPrincipalName "jperez@homelab.internal"
```

![La pestaña Account de Juana con jperez](screenshots/p08-02-rename.png)

**Cambio B (mover): de Sales a IT.** Mover a Hannah Cole a la OU de IT no cambia sus grupos ni su departamento: hay que cambiar cada cosa.

```powershell
Get-ADUser hcole | Move-ADObject -TargetPath "OU=IT,DC=homelab,DC=internal"
Set-ADUser hcole -Title "Help Desk Technician" -Department "IT" -Manager "kwatanabe"
Add-ADGroupMember -Identity "GRP-IT" -Members "hcole"
Remove-ADGroupMember -Identity "GRP-Sales" -Members "hcole" -Confirm:$false
```

![Comprobaciones después de cada paso: el departamento seguía en Sales después de cambiar los grupos](screenshots/p08-03-mover-check.png)

![Member Of antes (GRP-Sales) y después (GRP-IT)](screenshots/p08-04-mover-groups.png)

**Baja (leaver).** Deshabilita la cuenta, quítale sus grupos y muévela a Leavers. No la borres: la cuenta y su historial se conservan. Liam Carter a mano, y Marcus Hale con mi script [`Disable-LabLeaver.ps1`](scripts/Disable-LabLeaver.ps1):

```powershell
.\Disable-LabLeaver.ps1 -SamAccountName mhale -WhatIf
.\Disable-LabLeaver.ps1 -SamAccountName mhale
```

![Deshabilitando a Liam y moviéndolo a Leavers](screenshots/p08-05-leaver-gui.png)

![El script de bajas en VS Code](screenshots/p08-06-leaver-script.png)

![El script con -WhatIf, y luego de verdad](screenshots/p08-07-leaver-script-run.png)

Las dos bajas aparecen en el registro de seguridad: **4725** (cuenta deshabilitada) y **4729** (quitada de un grupo).

![Eventos 4725 y 4729](screenshots/p08-08-leaver-events.png)

[Mis notas de la Parte 8 (en inglés)](NOTES.md#part-8-joiner-mover-and-leaver)

## 9. Tailscale entre casa y Azure

La VM de casa y dc01 en Azure están en redes distintas. Tailscale las conecta sin abrir puertos.

1. En dc01, instala Tailscale, activa **Run unattended** y, en PowerShell como administrador:

   ```powershell
   tailscale set --accept-dns=false --advertise-routes=10.0.0.4/32
   ```

2. En la consola de administración de Tailscale: aprueba la ruta `10.0.0.4/32` de dc01 y, en **DNS**, agrega el servidor de nombres `10.0.0.4` restringido a `homelab.internal`.

   ![Split DNS: homelab.internal va a 10.0.0.4](screenshots/p09-01-split-dns.png)

3. En la VM, instala Tailscale (también con Run unattended) y comprueba que encuentre el dominio:

   ```powershell
   Resolve-DnsName dc01.homelab.internal
   Test-NetConnection 10.0.0.4 -Port 389
   ```

   ![Desde la VM: el DNS resuelve dc01 y el puerto 389 responde a través de Tailscale](screenshots/p09-02-vm-dns-tests.png)

[Mis notas de la Parte 9 (en inglés)](NOTES.md#part-9-connect-home-and-azure-with-tailscale)

## 10. Unirse al dominio e iniciar sesión

1. Primero toma una instantánea de la VM.

   ![Instantáneas antes de unirla al dominio](screenshots/p10-01-snapshot.png)

2. Settings → System → About → **Domain or workgroup** → Change → Domain `homelab.internal`, con la cuenta de administrador del dominio.

   ![Welcome to the homelab.internal domain](screenshots/p10-02-join.png)

3. Reinicia, elige **Other user** e inicia sesión como `HOMELAB\mtorres`. Windows le pide cambiar la contraseña temporal.

   ![El primer inicio de sesión de Maya](screenshots/p10-03-first-signin.png)

   ![whoami: homelab\mtorres](screenshots/p10-04-whoami.png)

Listo: una empleada en casa entra a su computadora con su cuenta de la empresa.

[Mis notas de la Parte 10 (en inglés)](NOTES.md#part-10-join-the-windows-11-vm-and-sign-in-as-a-domain-user)

## Cada sesión

- **Al empezar:** `az vm start --resource-group rg-lab1 --name dc01`, conéctate por RDP y revisa `net share`.
- **Al terminar:** `az vm deallocate --resource-group rg-lab1 --name dc01`. Apagarla desde Windows no detiene los cobros.
- **Cuando termines del todo:** `az group delete --name rg-lab1` borra todo.

**Siguiente:** el Lab 2 sincroniza estos usuarios con Microsoft Entra ID.
