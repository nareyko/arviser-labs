# Summary of run-7

Test commands: 66 per client. Exit codes identical on GNU and BusyBox: yes.

| File | Command | GNU exit | BusyBox exit | First line (GNU) |
| --- | --- | ---: | ---: | --- |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:443` | 0 | 0 | ok   ngx-cert:443 name ngx-cert: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after Dec 28 11: |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:8443` | 1 | 1 | FAIL ngx-cert:8443 name ngx-cert: 21 (unable to verify the first certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:9443` | 1 | 1 | FAIL ngx-cert:9443 name ngx-cert: 18 (self-signed certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:10443` | 1 | 1 | FAIL ngx-cert:10443 name ngx-cert: 10 (certificate has expired) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:11443` | 1 | 1 | FAIL ngx-cert:11443 name ngx-cert: 62 (hostname mismatch) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:12443` | 1 | 1 | FAIL ngx-cert:12443 name ngx-cert: 20 (unable to get local issuer certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:13443` | 1 | 1 | FAIL ngx-cert:13443 name ngx-cert: 9 (certificate is not yet valid) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:14443` | 0 | 0 | ok   ngx-cert:14443 name ngx-cert: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after Dec 28 1 |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:15443` | 1 | 1 | FAIL ngx-cert:15443 name ngx-cert: 21 (unable to verify the first certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:16443` | 1 | 1 | FAIL ngx-cert:16443 name ngx-cert: 19 (self-signed certificate in certificate chain) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh alias-cert:14443` | 1 | 1 | FAIL alias-cert:14443 name alias-cert: 62 (hostname mismatch) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh 10.213.47.10:443` | 1 | 1 | FAIL 10.213.47.10:443 name 10.213.47.10: 64 (IP address mismatch) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh apache-cert:443` | 0 | 0 | ok   apache-cert:443 name apache-cert: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after Dec  |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh apache-cert:8443` | 1 | 1 | FAIL apache-cert:8443 name apache-cert: 21 (unable to verify the first certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh apache-cert:9443` | 0 | 0 | ok   apache-cert:9443 name apache-cert: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after Dec |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh app-cert:8443` | 1 | 1 | FAIL app-cert:8443 name app-cert: 21 (unable to verify the first certificate) |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh app-cert-full:8443` | 0 | 0 | ok   app-cert-full:8443 name app-cert-full: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh ngx-cert:80` | 2 | 2 | ERROR ngx-cert:80: no certificate received (not a TLS port, or the handshake failed), nothing tested |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh hang:443` | 2 | 2 | ERROR hang:443: no answer within 10 s, nothing tested |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh hang:9922` | 2 | 2 | ERROR hang:9922: no certificate received (not a TLS port, or the handshake failed), nothing tested |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh no-such-host:443` | 2 | 2 | ERROR no-such-host:443: no TCP connection, nothing tested |
| cert | `-e CAFILE=/c/trust-root.pem /t/cert-trust.sh [::1]:443` | 2 | 2 | ERROR [::1]:443: IPv6 addresses are not supported by this test, use a host name; nothing tested |
| cert | `-e CAFILE=/c/no-such-file.pem /t/cert-trust.sh ngx-cert:443` | 2 | 2 | ERROR CAFILE /c/no-such-file.pem not readable, nothing tested |
| cert | `-e CAFILE=/c/trust-root-and-intermediate.pem /t/cert-trust.sh ngx-cert:8443` | 1 | 1 | FAIL ngx-cert:8443 name ngx-cert: the server did not send "O=Lab Trust, Inc., CN=Lab Intermediate A"; this cli |
| cert | `-e CAFILE=/c/trust-root-and-intermediate.pem /t/cert-trust.sh ngx-cert:443` | 0 | 0 | ok   ngx-cert:443 name ngx-cert: chain verified, 2 certificate(s) sent, leaf CN=ngx-cert, not after Dec 28 11: |
| cert | `/t/cert-trust.sh ngx-cert:443` | 1 | 1 | FAIL ngx-cert:443 name ngx-cert: 20 (unable to get local issuer certificate) |
| tools | `-e CAFILE=/c/trust-root.pem -c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = timeout ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/cert-trust.sh ngx-cert:8443` | 2 | 2 | ERROR timeout not found, nothing tested |
| tools | `-e CAFILE=/c/trust-root.pem -c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = openssl ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/cert-trust.sh ngx-cert:8443` | 2 | 2 | ERROR openssl not found, nothing tested |
| tools | `-e CAFILE=/c/trust-root.pem -c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = sort ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/cert-trust.sh ngx-cert:443` | 2 | 2 | ERROR sort not found, nothing tested |
| tools | `-c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = curl ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/version-disclosure.sh http://ngx-ver/` | 2 | 2 | ERROR curl not found, nothing tested |
| tools | `-c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = awk ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/version-disclosure.sh http://ngx-ver/` | 2 | 2 | ERROR awk not found, nothing tested |
| tools | `-c mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ $x = mktemp ] && continue; y=$(command -v $x) && ln -sf $y /tmp/p/$x; done; PATH=/tmp/p /bin/sh /t/version-disclosure.sh http://ngx-ver/` | 2 | 2 | ERROR mktemp not found, nothing tested |
| version | `/t/version-disclosure.sh http://ngx-ver/` | 1 | 1 | FAIL page http://ngx-ver/ (200): Server header with a version: nginx/1.30.8 |
| version | `/t/version-disclosure.sh http://ngx-ver:8080/` | 0 | 0 | ok   page http://ngx-ver:8080/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8081/` | 1 | 1 | FAIL page http://ngx-ver:8081/ (200): X-Powered-By: Express |
| version | `/t/version-disclosure.sh http://ngx-ver:8082/` | 0 | 0 | ok   page http://ngx-ver:8082/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8083/` | 1 | 1 | ok   page http://ngx-ver:8083/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8084/ http://ngx-ver:8084/api/data` | 1 | 1 | ok   page http://ngx-ver:8084/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8084/` | 0 | 0 | ok   page http://ngx-ver:8084/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8085/` | 1 | 1 | FAIL page http://ngx-ver:8085/ (404): Server header with a version: nginx/1.30.8 |
| version | `/t/version-disclosure.sh http://ngx-ver:8086/` | 0 | 0 | ok   page http://ngx-ver:8086/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8087/` | 1 | 1 | FAIL page http://ngx-ver:8087/ (200): X-Powered-By: PHP/8.4.1 |
| version | `/t/version-disclosure.sh https://ngx-ver:8443/` | 1 | 1 | FAIL page https://ngx-ver:8443/ (200): Server header with a version: nginx/1.30.8 |
| version | `/t/version-disclosure.sh https://ngx-ver/` | 2 | 2 | ERROR page https://ngx-ver/: no HTTP answer, nothing tested |
| version | `/t/version-disclosure.sh http://hang:443/` | 2 | 2 | ERROR page http://hang:443/: no HTTP answer, nothing tested |
| version | `/t/version-disclosure.sh http://hang:9922/` | 2 | 2 | ERROR page http://hang:9922/: no HTTP answer, nothing tested |
| version | `/t/version-disclosure.sh http://no-such-host/` | 2 | 2 | ERROR page http://no-such-host/: no HTTP answer, nothing tested |
| version | `/t/version-disclosure.sh ftp://ngx-ver/` | 2 | 2 | ERROR ftp://ngx-ver/ is not an http:// or https:// URL, nothing tested |
| version | `/t/version-disclosure.sh http://apache-ver-vuln/ http://apache-ver-vuln/app/ http://apache-ver-vuln/py/` | 1 | 1 | FAIL page http://apache-ver-vuln/ (200): Server header with a version: Apache/2.4.71 (Unix) |
| version | `/t/version-disclosure.sh http://apache-ver-fixed/ http://apache-ver-fixed/app/` | 0 | 0 | ok   page http://apache-ver-fixed/ (200): Server: Apache (product name only) |
| version | `/t/version-disclosure.sh http://apache-ver-fixed/py/` | 1 | 1 | FAIL page http://apache-ver-fixed/py/ (200): Server header with a version: gunicorn/23.0.0 |
| version | `/t/version-disclosure.sh http://apache-ver-fixed:8080/py/` | 0 | 0 | ok   page http://apache-ver-fixed:8080/py/ (200): Server: Apache (product name only) |
| version | `/t/version-disclosure.sh http://app-ver-vuln:3000/ http://app-ver-vuln:3000/api/data` | 1 | 1 | FAIL page http://app-ver-vuln:3000/ (200): X-Powered-By: Express |
| version | `/t/version-disclosure.sh http://app-ver-disable:3000/ http://app-ver-disable:3000/api/data` | 0 | 0 | ok   page http://app-ver-disable:3000/ (200) |
| version | `/t/version-disclosure.sh http://app-ver-helmet:3000/ http://app-ver-helmet:3000/api/data` | 0 | 0 | ok   page http://app-ver-helmet:3000/ (200) |
| version | `/t/version-disclosure.sh http://app-ver-pyish:3000/ http://app-ver-pyish:3000/api/data` | 1 | 1 | FAIL page http://app-ver-pyish:3000/ (200): Server header with a version: gunicorn/23.0.0 |
| version | `/t/version-disclosure.sh http://ngx-ver:8444/` | 2 | 2 | ERROR page http://ngx-ver:8444/: the URL itself was rejected (400), check scheme and port; nothing tested |
| version | `/t/version-disclosure.sh http://ngx-ver:8443/` | 2 | 2 | ERROR page http://ngx-ver:8443/: the URL itself was rejected (400), check scheme and port; nothing tested |
| version | `/t/version-disclosure.sh http://ngx-ver:8088/` | 2 | 2 | ERROR page http://ngx-ver:8088/: redirects (301) to https://ngx-ver:8443/; that URL is not listed, so the page |
| version | `/t/version-disclosure.sh http://ngx-ver:8088/ https://ngx-ver:8443/` | 1 | 1 | info http://ngx-ver:8088/ redirects (301) to https://ngx-ver:8443/, which is listed and checked on its own |
| version | `/t/version-disclosure.sh http://ngx-ver:8088/ https://ngx-ver:8444/` | 2 | 2 | ERROR page http://ngx-ver:8088/: redirects (301) to https://ngx-ver:8443/; that URL is not listed, so the page |
| version | `/t/version-disclosure.sh http://ngx-ver:8089/ http://ngx-ver:8089/api/data` | 1 | 1 | ok   page http://ngx-ver:8089/ (200): Server: nginx (product name only) |
| version | `/t/version-disclosure.sh http://ngx-ver:8090/` | 2 | 2 | ERROR page http://ngx-ver:8090/: redirects (301) to http://ngx-ver:80/; that URL is not listed, so the page be |
| version | `/t/version-disclosure.sh http://ngx-ver:8090/ http://ngx-ver:80/` | 1 | 1 | info http://ngx-ver:8090/ redirects (301) to http://ngx-ver:80/, which is listed and checked on its own |
| version | `/t/version-disclosure.sh http://ngx-ver:8091/` | 2 | 2 | ERROR page http://ngx-ver:8091/: redirects (301) to http://ngx-ver:8091/app/; that URL is not listed, so the p |
| version | `/t/version-disclosure.sh http://ngx-ver:8091/ http://ngx-ver:8091/app/` | 1 | 1 | info http://ngx-ver:8091/ redirects (301) to http://ngx-ver:8091/app/, which is listed and checked on its own |
