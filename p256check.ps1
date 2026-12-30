<#
.SYNOPSIS
  Zeigt pro Zertifikat der Kette den Schluesseltyp und meldet CA-Zertifikate mit ECDSA P-256.
.DESCRIPTION
  Betroffen ab 15.3.2027 (Chrome, Edge) bzw. 23.2.2027 (Windows, nur Roots):
  ein CA-Zertifikat der Kette mit P-256 (secp256r1, nistP256).
  Die Kette wird vom Windows-Zertifikatsspeicher gebaut, also wie beim Client. Der Root ist damit dabei.
.EXAMPLE
  .\p256check.ps1 -Server www.beispiel.ch
  .\p256check.ps1 -Datei kette.pem
#>
param(
  [Alias("Host")][string]$Server,
  [int]$Port = 443,
  [string]$Datei
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
$chain = [System.Security.Cryptography.X509Certificates.X509Chain]::new()
$chain.ChainPolicy.RevocationMode = 'NoCheck'

if ($Datei) {
  if ($PSVersionTable.PSVersion.Major -lt 7) { Write-Error '-Datei braucht PowerShell 7. Mit -Server funktioniert auch Windows PowerShell 5.1.' }
  $col = [System.Security.Cryptography.X509Certificates.X509Certificate2Collection]::new()
  $col.ImportFromPemFile($Datei)
  if ($col.Count -eq 0) { Write-Error 'Keine Zertifikate in der Datei.' }
  $leaf = $col[0]
  foreach ($c in $col) { [void]$chain.ChainPolicy.ExtraStore.Add($c) }
  $chain.ChainPolicy.VerificationFlags = 'AllowUnknownCertificateAuthority'
}
elseif ($Server) {
  $tcp = [System.Net.Sockets.TcpClient]::new($Server, $Port)
  $ssl = [System.Net.Security.SslStream]::new($tcp.GetStream(), $false, { $true })
  $ssl.AuthenticateAsClient($Server)
  $leaf = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($ssl.RemoteCertificate)
  $ssl.Dispose(); $tcp.Dispose()
}
else { Write-Error 'Aufruf: .\p256check.ps1 -Server name [-Port 443]   oder   -Datei kette.pem' }

[void]$chain.Build($leaf)
$bad = $false
'{0,-26} {1,-7} {2,-10} {3}' -f 'ZERTIFIKAT', 'ROLLE', 'SCHLUESSEL', 'URTEIL'
foreach ($e in $chain.ChainElements) {
  $c = $e.Certificate
  $cn = $c.GetNameInfo('SimpleName', $false)
  $bc = $c.Extensions | Where-Object { $_ -is [System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension] }
  $isCa = [bool]($bc -and $bc.CertificateAuthority)
  $alg = $c.PublicKey.Oid.Value
  if ($alg -eq '1.2.840.10045.2.1') {
    $ec = [System.Security.Cryptography.X509Certificates.ECDsaCertificateExtensions]::GetECDsaPublicKey($c)
    $o = $ec.ExportParameters($false).Curve.Oid
    $id = if ($o.Value) { $o.Value } else { $o.FriendlyName }
    switch ($id) {
      { $_ -in '1.2.840.10045.3.1.7', 'nistP256', 'ECDSA_P256' } { $key = 'P-256' }
      { $_ -in '1.3.132.0.34', 'nistP384', 'ECDSA_P384' }        { $key = 'P-384' }
      { $_ -in '1.3.132.0.35', 'nistP521', 'ECDSA_P521' }        { $key = 'P-521' }
      default                                                    { $key = 'EC-andere' }
    }
  }
  elseif ($alg -eq '1.2.840.113549.1.1.1') { $key = 'RSA-' + $c.PublicKey.Key.KeySize }
  else { $key = $c.PublicKey.Oid.FriendlyName }
  $role = if ($isCa) { 'CA' } else { 'Server' }
  if ($isCa -and $key -eq 'P-256') { $v = 'BETROFFEN'; $bad = $true } else { $v = 'ok' }
  '{0,-26} {1,-7} {2,-10} {3}' -f $cn.Substring(0, [Math]::Min(26, $cn.Length)), $role, $key, $v
}
''
if ($bad) { 'Ergebnis: CA mit P-256 in der Kette. Ersatzkette bei der CA anfragen.' }
else { 'Ergebnis: kein P-256 in den CA-Zertifikaten der Kette.' }
