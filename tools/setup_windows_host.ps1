param(
    [int]$Port = 7654,
    [string]$RuleName = "Thokocar UDP $Port"
)

$ErrorActionPreference = "Stop"
$existing = Get-NetFirewallRule -DisplayName $RuleName -ErrorAction SilentlyContinue
if (-not $existing) {
    New-NetFirewallRule -DisplayName $RuleName -Direction Inbound -Action Allow -Protocol UDP -LocalPort $Port -Profile Any | Out-Null
    Write-Host "Allowed UDP $Port through Windows Firewall."
} else {
    Write-Host "Firewall rule already exists: $RuleName"
}
Write-Host "Router action still required: forward UDP $Port to this PC's local IPv4 address."
Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Dhcp,Manual | Where-Object {$_.IPAddress -notlike '127.*'} | Select-Object IPAddress,InterfaceAlias
