# Native Beta — Release security checklist

Status: distribution on hold pending investigation of Trojan:Win32/Wacatac.B!ml.

- [ ] Compare the exact reported installer against the official CI artifact using SHA-256 obtained independently.
- [ ] Submit the reported installer to Microsoft for analysis and record the result.
- [ ] Review third-party dependencies and their provenance.
- [ ] Review elevated operations and identify unnecessary administrative privileges.
- [ ] Review remote-code execution paths and remove unsafe behavior before distribution.
- [ ] Establish trusted Authenticode signing and protected signing infrastructure.
- [ ] Record independent security review results and Windows test results.
- [ ] Resume distribution only after unresolved detections have been investigated.

Do not disable antivirus, add exclusions, or execute quarantined installers. A successful build or matching checksum does not establish that a binary is malware-free.

Microsoft submission portal: https://www.microsoft.com/en-us/wdsi/filesubmission
