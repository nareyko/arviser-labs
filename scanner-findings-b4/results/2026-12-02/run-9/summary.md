# Summary of run-9

Test commands: 51, mismatches, client differences or message problems: 0. Expected rows not run: none. Expected file: EXPECTED-run-7.md.

| Case | Env | Args | Expected | GNU | BusyBox | Match | First line (GNU) |
| --- | --- | --- | ---: | ---: | ---: | --- | --- |
| O1 | legacy | `ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:443 (SNI ngx-old). |
| O2 | legacy | `ngx-old:8443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8443 (SNI ngx-old). |
| O3 | legacy | `ngx-old:8444` | 1 | 1 | 1 | yes | FINDING: ngx-old:8444 (SNI ngx-old) chose a 3DES cipher suite: |
| O4 | legacy | `ngx-old:8445` | 1 | 1 | 1 | yes | FINDING: ngx-old:8445 (SNI ngx-old) chose a 3DES cipher suite: |
| O5 | legacy | `ngx-old:8445 fixed.example.test` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8445 (SNI fixed.example.test). |
| O6 | legacy | `ngx-old:8445 -` | 1 | 1 | 1 | yes | FINDING: ngx-old:8445 (SNI -) chose a 3DES cipher suite: |
| O7 | legacy | `ngx-old:8446` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8446 (SNI ngx-old). |
| O8 | legacy | `ngx-old:8446 legacy.example.test` | 1 | 1 | 1 | yes | FINDING: ngx-old:8446 (SNI legacy.example.test) chose a 3DES cipher suite: |
| O9 | legacy | `ngx-old:8447` | 1 | 1 | 1 | yes | FINDING: ngx-old:8447 (SNI ngx-old) chose a 3DES cipher suite: |
| O10 | legacy | `ngx-old:8448` | 1 | 1 | 1 | yes | FINDING: ngx-old:8448 (SNI ngx-old) chose a 3DES cipher suite: |
| O11 | legacy | `ngx-old:8449` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8449 (SNI ngx-old). |
| O12 | legacy | `ngx-old:8450` | 1 | 1 | 1 | yes | FINDING: ngx-old:8450 (SNI ngx-old) chose a 3DES cipher suite: |
| O13 | legacy | `ngx-old:8451` | 1 | 1 | 1 | yes | FINDING: ngx-old:8451 (SNI ngx-old) chose a 3DES cipher suite: |
| O15 | legacy | `ngx-old:8452` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8452 (SNI ngx-old). |
| O16 | legacy | `ngx-old:8453` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:8453 (SNI ngx-old). |
| V1 | legacy | `[fd42:91::10]:9008 ngx-old` | 1 | 1 | 1 | yes | FINDING: [fd42:91::10]:9008 (SNI ngx-old) chose a 3DES cipher suite: |
| V2 | legacy | `fd42:91::10:9008` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with fd42:91::10:9008 (SNI -). |
| O14 | legacy | `ngx-old:80` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:80 (SNI ngx-old). |
| N1 | legacy | `ngx-new:443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-new:443 (SNI ngx-new). |
| N2 | legacy | `ngx-new:8443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-new:8443 (SNI ngx-new). |
| N3 | legacy | `ngx-new:8444` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-new:8444 (SNI ngx-new). |
| A1 | legacy | `apache-old:443` | 1 | 1 | 1 | yes | FINDING: apache-old:443 (SNI apache-old) chose a 3DES cipher suite: |
| A2 | legacy | `apache-old:8443` | 1 | 1 | 1 | yes | FINDING: apache-old:8443 (SNI apache-old) chose a 3DES cipher suite: |
| A3 | legacy | `apache-old:8444` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-old:8444 (SNI apache-old). |
| A4 | legacy | `apache-old:8445` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-old:8445 (SNI apache-old). |
| A5 | legacy | `apache-old:8445 legacy.example.test` | 1 | 1 | 1 | yes | FINDING: apache-old:8445 (SNI legacy.example.test) chose a 3DES cipher suite: |
| A6 | legacy | `apache-old:8446` | 1 | 1 | 1 | yes | FINDING: apache-old:8446 (SNI apache-old) chose a 3DES cipher suite: |
| A7 | legacy | `apache-old:8446 fixed.example.test` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-old:8446 (SNI fixed.example.test). |
| A8 | legacy | `apache-old:8447` | 1 | 1 | 1 | yes | FINDING: apache-old:8447 (SNI apache-old) chose a 3DES cipher suite: |
| A9 | legacy | `apache-old:8448` | 1 | 1 | 1 | yes | FINDING: apache-old:8448 (SNI apache-old) chose a 3DES cipher suite: |
| A10 | legacy | `apache-old:8449` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-old:8449 (SNI apache-old). |
| B1 | legacy | `apache-new:443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-new:443 (SNI apache-new). |
| B2 | legacy | `apache-new:8443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-new:8443 (SNI apache-new). |
| B3 | legacy | `apache-new:8444` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with apache-new:8444 (SNI apache-new). |
| X1 | legacy | `hang:443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with hang:443 (SNI hang). |
| X2 | legacy | `hang:2222` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with hang:2222 (SNI hang). |
| X3 | legacy | `hang:9444` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with hang:9444 (SNI hang). |
| X4 | legacy | `nohost.invalid:443` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with nohost.invalid:443 (SNI nohost.invalid). |
| X5 | legacy | `ngx-old:9999` | 2 | 2 | 2 | yes | COULD NOT TELL: no 3DES handshake completed with ngx-old:9999 (SNI ngx-old). |
| X6 | legacy | `https://ngx-old/` | 2 | 2 | 2 | yes | COULD NOT TELL: give host:port, not a URL (https://ngx-old/) |
| X7 | legacy | `ngx-old` | 2 | 2 | 2 | yes | COULD NOT TELL: no numeric port in 'ngx-old' (give host:port) |
| X8 | legacy TIMEOUT_S=abc | `ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: TIMEOUT_S must be a whole number of seconds, 1 or more |
| X11 | legacy TIMEOUT_S=0 | `hang:443` | 2 | 2 | 2 | yes | COULD NOT TELL: TIMEOUT_S must be a whole number of seconds, 1 or more |
| X9 |  | `ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: this client (OpenSSL 3.5.9 29 Sep 2026 (Library: OpenSSL 3.5.9 29 Sep 2026 |
| X10 | OPENSSL=openssl-legacy | `ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: this client (OpenSSL 1.0.2-bad (1.0.2k-dev)) did not list any 3DES cipher  |
| T1 |  | `without openssl-legacy: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: openssl-legacy not found, nothing tested |
| T2 |  | `without timeout: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: timeout not found, nothing tested |
| T3 |  | `without grep: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: grep not found, nothing tested |
| T4 |  | `without sed: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: sed not found, nothing tested |
| T5 |  | `without head: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: head not found, nothing tested |
| T6 |  | `without tr: sh ngx-old:443` | 2 | 2 | 2 | yes | COULD NOT TELL: tr not found, nothing tested |

## testssl.sh 3.2.5

| Target | Triple DES Ciphers / IDEA | SWEET32 |
| --- | --- | --- |
| apache-new-443 | not offered | not vulnerable (OK) |
| apache-new-8443 | not offered | not vulnerable (OK) |
| apache-new-8444 | not offered | not vulnerable (OK) |
| apache-old-443 | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8443 | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8444 | not offered | not vulnerable (OK) |
| apache-old-8445-legacy | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8445 | not offered | not vulnerable (OK) |
| apache-old-8446-fixed | not offered | not vulnerable (OK) |
| apache-old-8446 | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8447 | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8448 | offered | VULNERABLE, uses 64 bit block ciphers |
| apache-old-8449 | not offered | not vulnerable (OK) |
| ngx-new-443 | not offered | not vulnerable (OK) |
| ngx-new-8443 | not offered | not vulnerable (OK) |
| ngx-new-8444 | not offered | not vulnerable (OK) |
| ngx-old-443 | not offered | not vulnerable (OK) |
| ngx-old-8443 | not offered | not vulnerable (OK) |
| ngx-old-8444 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8445-fixed | not offered | not vulnerable (OK) |
| ngx-old-8445 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8446-legacy | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8446 | not offered | not vulnerable (OK) |
| ngx-old-8447 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8448 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8449 | not offered | not vulnerable (OK) |
| ngx-old-8450 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8451 | offered | VULNERABLE, uses 64 bit block ciphers |
| ngx-old-8452 | not offered | not vulnerable (OK) |
| ngx-old-8453 | not offered | not vulnerable (OK) |

## nmap 7.98 ssl-enum-ciphers

| File | Port | 3DES suites listed | SWEET32 warning |
| --- | --- | --- | --- |
| apache-new | 443 (open) | 0 | no |
| apache-new | 8443 (open) | 0 | no |
| apache-new | 8444 (open) | 0 | no |
| apache-old-8445-legacy | 8445 (open) | 9 | yes |
| apache-old-8446-fixed | 8446 (open) | 0 | no |
| apache-old | 443 (open) | 9 | yes |
| apache-old | 8443 (open) | 9 | yes |
| apache-old | 8444 (open) | 0 | no |
| apache-old | 8445 (open) | 0 | no |
| apache-old | 8446 (open) | 9 | yes |
| apache-old | 8447 (open) | 3 | yes |
| apache-old | 8448 (open) | 9 | yes |
| apache-old | 8449 (open) | 0 | no |
| ngx-new | 443 (open) | 0 | no |
| ngx-new | 8443 (open) | 0 | no |
| ngx-new | 8444 (open) | 0 | no |
| ngx-old-8445-fixed | 8445 (open) | 0 | no |
| ngx-old-8446-legacy | 8446 (open) | 9 | yes |
| ngx-old | 443 (open) | 0 | no |
| ngx-old | 8443 (open) | 0 | no |
| ngx-old | 8444 (open) | 3 | yes |
| ngx-old | 8445 (open) | 9 | yes |
| ngx-old | 8446 (open) | 0 | no |
| ngx-old | 8447 (open) | 3 | yes |
| ngx-old | 8448 (open) | 3 | yes |
| ngx-old | 8449 (open) | 0 | no |
| ngx-old | 8450 (open) | 9 | yes |
| ngx-old | 8451 (open) | 9 | yes |
| ngx-old | 8452 (open) | 0 | no |
| ngx-old | 8453 (open) | 0 | no |
