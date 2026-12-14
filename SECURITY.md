# CW Native Beta — Security policy

## Distribution status

Native Beta v9.13.19 has been reported as detected by Microsoft Defender as Trojan:Win32/Wacatac.B!ml. This report is unresolved. Do not treat it as a confirmed false positive. Distribution and execution of the affected installer should remain paused pending investigation.

## Verification

Use official GitHub build artifacts and compare their SHA-256 against a separately obtained checksum from the corresponding build. Matching checksums establish byte identity, not absence of malware. Verify Authenticode signatures where available; current unsigned builds must not be described as signed or trusted.

## Reporting

Report the affected version, exact source URL, SHA-256, detection name, antivirus definition version, and build run. Do not include credentials, session tokens or private diagnostic data. Submit the exact affected file to Microsoft's official analysis portal: https://www.microsoft.com/en-us/wdsi/filesubmission

Never disable antivirus, restore quarantined files, or add exclusions to test a reported threat.

## Release security checklist

- Review source changes and dependencies, including provenance and pinned integrity hashes.
- Review privileged operations and remote code execution paths; prefer least privilege and verified local packages.
- Verify build artifact provenance, hashes, and signatures when available.
- Investigate unresolved detections before resuming distribution.
- Record security changes and test limitations in the Native Beta changelog.

Authenticode signing requires an independently obtained trusted signing certificate and protected signing infrastructure. This policy does not implement signing or certify any executable.
