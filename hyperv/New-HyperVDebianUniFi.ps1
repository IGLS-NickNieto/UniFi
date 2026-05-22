[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$VMName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$SwitchName,

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$IsoPath,

    [string]$VmPath,

    [ValidateRange(40, 1024)]
    [int]$VhdSizeGB = 60,

    [ValidateRange(1, 32)]
    [int]$CpuCount = 2,

    [ValidateRange(2, 64)]
    [int]$MemoryStartupGB = 4,

    [string]$Hostname,

    [string]$DhcpReservedIp,

    [string]$RepoUrl,

    [string]$RepoRef,

    [ValidateNotNullOrEmpty()]
    [string]$GuestUser = 'unifiadmin',

    [Parameter(Mandatory = $true)]
    [ValidateNotNullOrEmpty()]
    [string]$SshPublicKeyPath,

    [switch]$AllowDockerGroup,

    [string]$ControllerHost,

    [ValidateRange(1025, 65535)]
    [int]$ProvisionPort = 8085
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$TemplateRoot = Join-Path $PSScriptRoot 'debian'

function Write-Info {
    param([string]$Message)
    Write-Host "[INFO] $Message" -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Message)
    Write-Host "[OK] $Message" -ForegroundColor Green
}

function Fail {
    param([string]$Message)
    throw $Message
}

function Assert-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        Fail 'Run this script from an elevated PowerShell session.'
    }
}

function Assert-HyperVCmdlets {
    foreach ($commandName in 'Get-VM', 'New-VM', 'Set-VMFirmware', 'Set-VMMemory', 'Set-VMProcessor', 'Get-VMSwitch') {
        if (-not (Get-Command -Name $commandName -ErrorAction SilentlyContinue)) {
            Fail "Missing Hyper-V cmdlet: $commandName"
        }
    }
}

function Get-HostPlatformInfo {
    $osKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $productName = (Get-ItemProperty -Path $osKey -Name ProductName -ErrorAction Stop).ProductName
    $editionId = (Get-ItemProperty -Path $osKey -Name EditionID -ErrorAction Stop).EditionID

    [pscustomobject]@{
        ProductName = [string]$productName
        EditionId = [string]$editionId
        IsServer = $productName -match 'Windows Server'
    }
}

function Assert-SupportedHostEdition {
    $platform = Get-HostPlatformInfo

    if ($platform.IsServer) {
        return $platform
    }

    $supportedClientEditions = @('Professional', 'ProfessionalWorkstation', 'Enterprise', 'Education')
    if ($supportedClientEditions -contains $platform.EditionId) {
        return $platform
    }

    Fail "Unsupported Windows edition for Hyper-V host automation: $($platform.ProductName). Use Windows 10/11 Pro, Enterprise, Education, or Windows Server with Hyper-V enabled."
}

function Assert-SupportedSwitch {
    param([string]$Name)

    try {
        $switch = Get-VMSwitch -Name $Name -ErrorAction Stop
    }
    catch {
        Fail "Hyper-V could not find a virtual switch named '$Name'. Run Get-VMSwitch in an elevated PowerShell session and pass the name of an External vSwitch, not the VM name."
    }

    if ($switch.SwitchType -ne 'External') {
        Fail "The UniFi VM requires a LAN-connected External vSwitch. '$Name' is '$($switch.SwitchType)'. On Windows Pro, create or choose an External switch instead of the Hyper-V Default Switch."
    }

    return $switch
}

function Get-RepoOriginUrl {
    if (-not [string]::IsNullOrWhiteSpace($script:RepoUrl)) {
        return $RepoUrl
    }

    $url = (& git -C $RepoRoot config --get remote.origin.url 2>$null)
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($url)) {
        Fail 'Unable to determine remote.origin.url. Pass -RepoUrl explicitly.'
    }

    return $url.Trim()
}

function Get-RepoDefaultRef {
    if (-not [string]::IsNullOrWhiteSpace($script:RepoRef)) {
        return $RepoRef
    }

    $originHead = (& git -C $RepoRoot symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>$null)
    if ($LASTEXITCODE -eq 0 -and -not [string]::IsNullOrWhiteSpace($originHead)) {
        return ($originHead.Trim() -replace '^origin/', '')
    }

    return ''
}

function Get-RepoEndpointInfo {
    param([string]$Url)

    $result = [ordered]@{
        Host = ''
        Port = 443
    }

    if ($Url -match '^https://([^/:]+)(?::(\d+))?/') {
        $result.Host = $Matches[1]
        if ($Matches[2]) {
            $result.Port = [int]$Matches[2]
        }
        return [pscustomobject]$result
    }

    if ($Url -match '^http://([^/:]+)(?::(\d+))?/') {
        $result.Host = $Matches[1]
        $result.Port = if ($Matches[2]) { [int]$Matches[2] } else { 80 }
        return [pscustomobject]$result
    }

    if ($Url -match '^ssh://(?:[^@/]+@)?([^/:]+)(?::(\d+))?/') {
        $result.Host = $Matches[1]
        $result.Port = if ($Matches[2]) { [int]$Matches[2] } else { 22 }
        return [pscustomobject]$result
    }

    if ($Url -match '^[^@]+@([^:]+):') {
        $result.Host = $Matches[1]
        $result.Port = 22
        return [pscustomobject]$result
    }

    Fail "Unable to infer repository host details from RepoUrl: $Url"
}

function Get-EnvValue {
    param(
        [string]$FilePath,
        [string]$Key
    )

    if (-not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return $null
    }

    foreach ($line in Get-Content -LiteralPath $FilePath) {
        if ($line -match '^\s*#') {
            continue
        }

        if ($line -match "^\s*$([regex]::Escape($Key))=(.*)$") {
            return $Matches[1].Trim()
        }
    }

    return $null
}

function Get-PreferredTimezone {
    $envPath = Join-Path $RepoRoot '.env'
    $tz = Get-EnvValue -FilePath $envPath -Key 'TZ'
    if ([string]::IsNullOrWhiteSpace($tz)) {
        return 'UTC'
    }

    return $tz
}

function Get-PreferredHostIPv4 {
    $route = Get-NetRoute -AddressFamily IPv4 -DestinationPrefix '0.0.0.0/0' |
        Sort-Object -Property RouteMetric, InterfaceMetric |
        Select-Object -First 1

    if (-not $route) {
        Fail 'Unable to determine the host IPv4 address used for outbound traffic.'
    }

    $address = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $route.InterfaceIndex |
        Where-Object {
            $_.IPAddress -notlike '169.254.*' -and
            $_.IPAddress -ne '127.0.0.1'
        } |
        Sort-Object -Property SkipAsSource |
        Select-Object -First 1

    if (-not $address) {
        Fail 'Unable to determine a LAN-reachable IPv4 address for the provisioning server.'
    }

    return $address.IPAddress
}

function Test-PortAvailable {
    param([int]$Port)

    $listener = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    return ($null -eq $listener)
}

function Render-Template {
    param(
        [string]$TemplatePath,
        [hashtable]$Tokens
    )

    $content = Get-Content -LiteralPath $TemplatePath -Raw
    foreach ($entry in $Tokens.GetEnumerator()) {
        $content = $content.Replace($entry.Key, [string]$entry.Value)
    }

    return $content
}

function Write-Utf8NoBomFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Content
    )

    $directory = Split-Path -Parent $Path
    if (-not [string]::IsNullOrWhiteSpace($directory) -and -not (Test-Path -LiteralPath $directory)) {
        $null = New-Item -ItemType Directory -Path $directory -Force
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function New-ProvisioningWorkspace {
    param([string]$Name)

    $workspace = Join-Path ([System.IO.Path]::GetTempPath()) ("unifi-hyperv-{0}" -f $Name)
    if (Test-Path -LiteralPath $workspace) {
        Remove-Item -LiteralPath $workspace -Recurse -Force
    }

    $null = New-Item -ItemType Directory -Path $workspace
    return $workspace
}

function New-ProvisioningServerScript {
    param([string]$ScriptPath)

    $scriptContent = @'
param(
    [Parameter(Mandatory = $true)]
    [int]$Port,

    [Parameter(Mandatory = $true)]
    [string]$Root
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://+:$Port/")
$listener.Start()

function Send-TextResponse {
    param(
        [System.Net.HttpListenerResponse]$Response,
        [int]$StatusCode,
        [string]$Message
    )

    $bytes = [System.Text.Encoding]::UTF8.GetBytes($Message)
    $Response.StatusCode = $StatusCode
    $Response.ContentType = 'text/plain; charset=utf-8'
    $Response.ContentLength64 = $bytes.Length
    $Response.OutputStream.Write($bytes, 0, $bytes.Length)
}

try {
    $rootPath = [System.IO.Path]::GetFullPath($Root)

    while ($listener.IsListening) {
        $context = $listener.GetContext()
        try {
            $relativePath = $context.Request.Url.AbsolutePath.TrimStart('/')
            if ([string]::IsNullOrWhiteSpace($relativePath)) {
                Send-TextResponse -Response $context.Response -StatusCode 404 -Message 'Not Found'
                continue
            }

            $candidatePath = Join-Path $rootPath $relativePath
            $filePath = [System.IO.Path]::GetFullPath($candidatePath)
            if (-not $filePath.StartsWith($rootPath, [System.StringComparison]::OrdinalIgnoreCase)) {
                Send-TextResponse -Response $context.Response -StatusCode 403 -Message 'Forbidden'
                continue
            }

            if (-not (Test-Path -LiteralPath $filePath -PathType Leaf)) {
                Send-TextResponse -Response $context.Response -StatusCode 404 -Message 'Not Found'
                continue
            }

            $bytes = [System.IO.File]::ReadAllBytes($filePath)
            $contentType = switch ([System.IO.Path]::GetExtension($filePath).ToLowerInvariant()) {
                '.cfg' { 'text/plain; charset=utf-8' }
                '.service' { 'text/plain; charset=utf-8' }
                '.sh' { 'text/plain; charset=utf-8' }
                '.txt' { 'text/plain; charset=utf-8' }
                default { 'application/octet-stream' }
            }

            $context.Response.StatusCode = 200
            $context.Response.ContentType = $contentType
            $context.Response.ContentLength64 = $bytes.Length
            $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        }
        catch {
            if ($context -and $context.Response) {
                Send-TextResponse -Response $context.Response -StatusCode 500 -Message $_.Exception.Message
            }
        }
        finally {
            if ($context -and $context.Response) {
                $context.Response.OutputStream.Close()
                $context.Response.Close()
            }
        }
    }
}
finally {
    $listener.Stop()
    $listener.Close()
}
'@

    Write-Utf8NoBomFile -Path $ScriptPath -Content $scriptContent
}

function Start-ProvisioningServer {
    param(
        [string]$Workspace,
        [int]$Port
    )

    $serverScriptPath = Join-Path $Workspace 'serve-provisioning.ps1'
    New-ProvisioningServerScript -ScriptPath $serverScriptPath

    $process = Start-Process -FilePath 'powershell.exe' -ArgumentList @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', $serverScriptPath,
        '-Port', $Port,
        '-Root', $Workspace
    ) -PassThru -WindowStyle Hidden

    Start-Sleep -Seconds 1
    if ($process.HasExited) {
        Fail "Provisioning HTTP server failed to start on port $Port."
    }

    return $process
}

function Ensure-ProvisioningFirewallRule {
    param(
        [string]$RuleName,
        [int]$Port
    )

    $existing = Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue
    if (-not $existing) {
        New-NetFirewallRule -DisplayName $RuleName -Direction Inbound -Action Allow -Protocol TCP -LocalPort $Port | Out-Null
    }
}

function New-ProvisioningFiles {
    param(
        [string]$Workspace,
        [hashtable]$Tokens,
        [string]$AuthorizedKeysContent
    )

    $files = @{
        'preseed.cfg' = 'preseed.cfg.tpl'
        'unifi-firstboot.sh' = 'firstboot-unifi.sh.tpl'
        'unifi-firstboot.service' = 'unifi-firstboot.service.tpl'
    }

    foreach ($outputFile in $files.Keys) {
        $templatePath = Join-Path $TemplateRoot $files[$outputFile]
        $rendered = Render-Template -TemplatePath $templatePath -Tokens $Tokens
        $outputPath = Join-Path $Workspace $outputFile
        Write-Utf8NoBomFile -Path $outputPath -Content $rendered
    }

    Write-Utf8NoBomFile -Path (Join-Path $Workspace 'authorized_keys') -Content $AuthorizedKeysContent.Trim()
}

function New-HyperVVm {
    param(
        [string]$Name,
        [string]$Switch,
        [string]$VirtualMachinePath,
        [string]$Iso,
        [int]$Cpu,
        [int]$MemoryGB,
        [int]$DiskGB
    )

    if (Get-VM -Name $Name -ErrorAction SilentlyContinue) {
        Fail "A VM named '$Name' already exists."
    }

    $null = Assert-SupportedSwitch -Name $Switch

    $vmDirectory = Join-Path $VirtualMachinePath $Name
    $vhdPath = Join-Path $vmDirectory ("{0}.vhdx" -f $Name)
    $memoryBytes = $MemoryGB * 1GB
    $diskBytes = $DiskGB * 1GB
    $null = New-Item -ItemType Directory -Path $vmDirectory -Force

    Write-Info "Creating Generation 2 VM '$Name'..."
    New-VM -Name $Name -Generation 2 -Path $VirtualMachinePath -SwitchName $Switch -MemoryStartupBytes $memoryBytes -NewVHDPath $vhdPath -NewVHDSizeBytes $diskBytes | Out-Null
    Set-VMMemory -VMName $Name -DynamicMemoryEnabled $false -StartupBytes $memoryBytes | Out-Null
    Set-VMProcessor -VMName $Name -Count $Cpu | Out-Null
    try {
        Set-VM -Name $Name -AutomaticCheckpointsEnabled $false | Out-Null
    }
    catch {
        Write-Info 'Automatic checkpoints could not be disabled on this host version. Continuing.'
    }

    Add-VMDvdDrive -VMName $Name -Path $Iso | Out-Null
    $dvdDrive = Get-VMDvdDrive -VMName $Name
    Set-VMFirmware -VMName $Name -EnableSecureBoot On -SecureBootTemplate 'MicrosoftUEFICertificateAuthority' -FirstBootDevice $dvdDrive | Out-Null

    Start-VM -Name $Name | Out-Null
    Start-Sleep -Seconds 2

    $hardDisk = Get-VMHardDiskDrive -VMName $Name | Select-Object -First 1
    if ($hardDisk) {
        Set-VMFirmware -VMName $Name -FirstBootDevice $hardDisk | Out-Null
    }
}

Assert-Administrator
$hostPlatform = Assert-SupportedHostEdition
Assert-HyperVCmdlets

$resolvedIsoPath = (Resolve-Path -LiteralPath $IsoPath).Path
$resolvedKeyPath = (Resolve-Path -LiteralPath $SshPublicKeyPath).Path
if (-not (Test-Path -LiteralPath $resolvedIsoPath -PathType Leaf)) {
    Fail "ISO file not found: $IsoPath"
}

if (-not (Test-Path -LiteralPath $resolvedKeyPath -PathType Leaf)) {
    Fail "SSH public key file not found: $SshPublicKeyPath"
}

$authorizedKeysContent = Get-Content -LiteralPath $resolvedKeyPath -Raw
if ([string]::IsNullOrWhiteSpace($authorizedKeysContent)) {
    Fail 'SSH public key file is empty.'
}

if ([string]::IsNullOrWhiteSpace($VmPath)) {
    $VmPath = (Get-VMHost).VirtualMachinePath
}

if (-not (Test-PortAvailable -Port $ProvisionPort)) {
    Fail "Provisioning port $ProvisionPort is already in use."
}

if ([string]::IsNullOrWhiteSpace($Hostname)) {
    $Hostname = $VMName.ToLowerInvariant()
}

$repoOriginUrl = Get-RepoOriginUrl
$repoDefaultRef = Get-RepoDefaultRef
$repoEndpoint = Get-RepoEndpointInfo -Url $repoOriginUrl
$hostIp = Get-PreferredHostIPv4
$provisionBaseUrl = "http://{0}:{1}" -f $hostIp, $ProvisionPort
$workspace = New-ProvisioningWorkspace -Name $VMName
$firewallRuleName = "UniFi Hyper-V Provisioning $VMName"
$resolvedControllerHost = if (-not [string]::IsNullOrWhiteSpace($ControllerHost)) { $ControllerHost } elseif (-not [string]::IsNullOrWhiteSpace($DhcpReservedIp)) { $DhcpReservedIp } else { '' }
$timezone = Get-PreferredTimezone

$tokens = @{
    '__HOSTNAME__' = $Hostname
    '__GUEST_USER__' = $GuestUser
    '__TIMEZONE__' = $timezone
    '__PROVISION_BASE_URL__' = $provisionBaseUrl
    '__REPO_URL__' = $repoOriginUrl
    '__REPO_REF__' = $repoDefaultRef
    '__REPO_HOST__' = $repoEndpoint.Host
    '__REPO_PORT__' = $repoEndpoint.Port
    '__CONTROLLER_HOST__' = $resolvedControllerHost
    '__ALLOW_DOCKER_GROUP__' = if ($AllowDockerGroup.IsPresent) { '1' } else { '0' }
}

Write-Info "Generating provisioning files in $workspace..."
New-ProvisioningFiles -Workspace $workspace -Tokens $tokens -AuthorizedKeysContent $authorizedKeysContent
Ensure-ProvisioningFirewallRule -RuleName $firewallRuleName -Port $ProvisionPort
$serverProcess = Start-ProvisioningServer -Workspace $workspace -Port $ProvisionPort
Write-Ok "Provisioning HTTP server started (PID $($serverProcess.Id))."

New-HyperVVm -Name $VMName -Switch $SwitchName -VirtualMachinePath $VmPath -Iso $resolvedIsoPath -Cpu $CpuCount -MemoryGB $MemoryStartupGB -DiskGB $VhdSizeGB

$bootLine = "auto=true priority=critical url={0}/preseed.cfg" -f $provisionBaseUrl
$dvdFallback = "Set-VMFirmware -VMName '{0}' -EnableSecureBoot Off -FirstBootDevice (Get-VMDvdDrive -VMName '{0}')" -f $VMName

Write-Host ''
Write-Ok "VM '$VMName' created and started."
Write-Host ''
Write-Host ("Host platform: {0}" -f $hostPlatform.ProductName)
Write-Host ("vSwitch: {0} (External)" -f $SwitchName)
Write-Host ''
Write-Host 'Debian installer manual step:'
Write-Host $bootLine -ForegroundColor Yellow
Write-Host ''
Write-Host 'Provisioning details:'
Write-Host ("  Host provisioning URL: {0}/preseed.cfg" -f $provisionBaseUrl)
Write-Host ("  Workspace: {0}" -f $workspace)
Write-Host ("  HTTP server PID: {0}" -f $serverProcess.Id)
if (-not [string]::IsNullOrWhiteSpace($DhcpReservedIp)) {
    Write-Host ("  Reserved DHCP IP: {0}" -f $DhcpReservedIp)
}
if (-not [string]::IsNullOrWhiteSpace($resolvedControllerHost)) {
    Write-Host ("  CONTROLLER_HOST seed: {0}" -f $resolvedControllerHost)
}
Write-Host ''
Write-Host 'If Debian does not boot with Secure Boot enabled, run:'
Write-Host $dvdFallback -ForegroundColor Yellow
Write-Host ''
Write-Host 'After first-boot automation finishes, you can stop the temporary provisioning server with:'
Write-Host ("  Stop-Process -Id {0}" -f $serverProcess.Id)
Write-Host ("  Remove-NetFirewallRule -DisplayName '{0}'" -f $firewallRuleName)
