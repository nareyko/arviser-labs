# Summary of run-13

Test cases: 61 expected, mismatches or client differences: 0. Commands not in the expected file: 0. Expected file(s): EXPECTED-run-13.md.

| Case | Env | Args | Expected | GNU | BusyBox | Match |
| --- | --- | --- | ---: | ---: | ---: | --- |
| N1 |  | `http://ngx-xfo/` | 1 | 1 | 1 | yes |
| N2 |  | `http://ngx-xfo:8080/` | 2 | 2 | 2 | yes |
| N3 |  | `http://ngx-xfo:8081/` | 2 | 2 | 2 | yes |
| N4 |  | `http://ngx-xfo:8081/ http://ngx-xfo:8081/app/` | 1 | 1 | 1 | yes |
| N5 |  | `http://ngx-xfo:8082/ http://ngx-xfo:8082/app/` | 2 | 2 | 2 | yes |
| N6 |  | `http://ngx-xfo:8083/` | 1 | 1 | 1 | yes |
| N7 |  | `http://ngx-xfo:8084/` | 1 | 1 | 1 | yes |
| N8 |  | `http://ngx-xfo:8085/` | 1 | 1 | 1 | yes |
| N9 |  | `http://ngx-xfo:8086/` | 2 | 2 | 2 | yes |
| N10 |  | `http://ngx-xfo:8087/` | 2 | 2 | 2 | yes |
| N11 |  | `http://ngx-xfo:8088/` | 1 | 1 | 1 | yes |
| N12 |  | `http://ngx-xfo:8089/` | 1 | 1 | 1 | yes |
| N13 |  | `http://ngx-xfo:8090/` | 1 | 1 | 1 | yes |
| N14 |  | `http://ngx-xfo:8091/ http://ngx-xfo:8091/x/` | 2 | 2 | 2 | yes |
| N15 |  | `http://ngx-xfo:8092/` | 2 | 2 | 2 | yes |
| N16 |  | `http://ngx-xfo:8093/` | 2 | 2 | 2 | yes |
| N17 |  | `http://ngx-xfo:8094/` | 2 | 2 | 2 | yes |
| N18 |  | `http://ngx-xfo:8095/` | 1 | 1 | 1 | yes |
| N19 |  | `http://ngx-xfo:8096/` | 2 | 2 | 2 | yes |
| N20 |  | `http://ngx-xfo:8097/` | 2 | 2 | 2 | yes |
| N21 |  | `http://ngx-xfo:8097/ http://ngx-xfo:8097/home/` | 1 | 1 | 1 | yes |
| N22 |  | `http://ngx-xfo:8098/` | 2 | 2 | 2 | yes |
| N23 |  | `http://ngx-xfo:8098/ https://ngx-xfo:8444/` | 1 | 1 | 1 | yes |
| N24 |  | `http://ngx-xfo:8099/missing` | 2 | 2 | 2 | yes |
| N25 |  | `http://ngx-xfo:8099/` | 1 | 1 | 1 | yes |
| N26 |  | `http://ngx-xfo:8100/` | 2 | 2 | 2 | yes |
| N27 |  | `https://ngx-xfo:8443/` | 2 | 2 | 2 | yes |
| N28 |  | `http://ngx-xfo:8443/` | 2 | 2 | 2 | yes |
| N29 |  | `https://ngx-xfo/` | 2 | 2 | 2 | yes |
| N30 |  | `http://ngx-xfo/data.json` | 2 | 2 | 2 | yes |
| A1 |  | `http://apache-xfo-vuln/ http://apache-xfo-vuln/app/` | 1 | 1 | 1 | yes |
| A2 |  | `http://apache-xfo-hdr/` | 2 | 2 | 2 | yes |
| A3 |  | `http://apache-xfo-hdr/ http://apache-xfo-hdr/app/` | 2 | 2 | 2 | yes |
| A4 |  | `http://apache-xfo-hdr:8080/ http://apache-xfo-hdr:8080/app/` | 2 | 2 | 2 | yes |
| E1 |  | `http://app-xfo-vuln:3000/` | 1 | 1 | 1 | yes |
| E2 |  | `http://app-xfo-helmet:3000/` | 2 | 2 | 2 | yes |
| E3 |  | `http://app-xfo-xfo:3000/` | 2 | 2 | 2 | yes |
| E4 |  | `http://app-xfo-embed:3000/` | 2 | 2 | 2 | yes |
| E5 |  | `http://app-xfo-signin:3000/account` | 2 | 2 | 2 | yes |
| E6 |  | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 2 | 2 | 2 | yes |
| E7 | -e COOKIE=sid=lab | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 1 | 1 | 1 | yes |
| X1 |  | `http://hang:443/` | 2 | 2 | 2 | yes |
| X2 |  | `http://hang:9922/` | 2 | 2 | 2 | yes |
| X3 |  | `http://no-such-host/` | 2 | 2 | 2 | yes |
| X4 |  | `ftp://ngx-xfo/` | 2 | 2 | 2 | yes |
| X5 |  | `` | 2 | 2 | 2 | yes |
| A5 |  | `http://apache-xfo-hdr:8081/app/` | 2 | 2 | 2 | yes |
| A6 |  | `http://apache-xfo-hdr:8082/app/` | 2 | 2 | 2 | yes |
| N31 |  | `http://ngx-xfo:8101/` | 2 | 2 | 2 | yes |
| N32 |  | `http://ngx-xfo:8102/a http://ngx-xfo:8102/b` | 2 | 2 | 2 | yes |
| F1 |  | `http://hang:8085/` | 1 | 1 | 1 | yes |
| N33 |  | `http://ngx-xfo:8104/` | 2 | 2 | 2 | yes |
| N34 |  | `http://ngx-xfo:8105/` | 2 | 2 | 2 | yes |
| N35 |  | `http://ngx-xfo:8106/` | 1 | 1 | 1 | yes |
| N36 |  | `http://ngx-xfo:8107/` | 2 | 2 | 2 | yes |
| Q1 |  | `http://hang:8086/page` | 2 | 2 | 2 | yes |
| Q2 |  | `http://hang:8086/page http://hang:8086/page?lang=en` | 1 | 1 | 1 | yes |
| N37 |  | `http://ngx-xfo:8108/` | 2 | 2 | 2 | yes |
| N38 |  | `http://ngx-xfo:8109/` | 2 | 2 | 2 | yes |
| N39 |  | `http://ngx-xfo:8110/` | 1 | 1 | 1 | yes |
| X6 | -e COOKIE=sid | `http://app-xfo-signin:3000/account` | 2 | 2 | 2 | yes |

## Message checks

- self-redirect line in N31, loop line in N32, host-wildcard note in N33 and N34, on both clients; no output line uses pass, safe, fixed or protected

## Missing tools

| Removed | GNU exit | BusyBox exit | 2 (COULD NOT TELL) on both |
| --- | ---: | ---: | --- |
| curl | 2 | 2 | yes |
| awk | 2 | 2 | yes |
| grep | 2 | 2 | yes |
| sed | 2 | 2 | yes |
| tail | 2 | 2 | yes |
| mktemp | 2 | 2 | yes |

## ZAP baseline: alerts 10020 and 10055

| Target | Alerts (alertRef, URLs) |
| --- | --- |
| apache-xfo-hdr | 10020-2 (http://apache-xfo-hdr/app/) |
| app-xfo-vuln-3000 | 10055-13 (http://app-xfo-vuln:3000/robots.txt, http://app-xfo-vuln:3000/sitemap.xml); 10020-1 (http://app-xfo-vuln:3000/, http://app-xfo-vuln:3000/app/) |
| ngx-xfo-8080 | 10055-13 (http://ngx-xfo:8080/, http://ngx-xfo:8080/app/); 10055-4 (http://ngx-xfo:8080/, http://ngx-xfo:8080/app/); 10055-5 (http://ngx-xfo:8080/, http://ngx-xfo:8080/app/); 10055-6 (http://ngx-xfo:8080/, http://ngx-xfo:8080/app/) |
| ngx-xfo-8081 | 10055-13 (http://ngx-xfo:8081/); 10055-4 (http://ngx-xfo:8081/); 10055-5 (http://ngx-xfo:8081/); 10055-6 (http://ngx-xfo:8081/); 10020-1 (http://ngx-xfo:8081/app/) |
| ngx-xfo-8083 | 10055-13 (http://ngx-xfo:8083/, http://ngx-xfo:8083/app/); 10055-4 (http://ngx-xfo:8083/, http://ngx-xfo:8083/app/); 10055-5 (http://ngx-xfo:8083/, http://ngx-xfo:8083/app/); 10055-6 (http://ngx-xfo:8083/, http://ngx-xfo:8083/app/) |
| ngx-xfo-8084 | 10055-13 (http://ngx-xfo:8084/, http://ngx-xfo:8084/app/); 10020-1 (http://ngx-xfo:8084/, http://ngx-xfo:8084/app/) |
| ngx-xfo-8085 | 10020-4 (http://ngx-xfo:8085/, http://ngx-xfo:8085/app/) |
| ngx-xfo-8086 | 10055-13 (http://ngx-xfo:8086/robots.txt, http://ngx-xfo:8086/sitemap.xml); 10020-2 (http://ngx-xfo:8086/, http://ngx-xfo:8086/app/) |
| ngx-xfo-8088 | 10055-13 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10055-11 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10055-4 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10055-5 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10055-6 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10020-1 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10020-3 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/); 10055-3 (http://ngx-xfo:8088/, http://ngx-xfo:8088/app/) |
| ngx-xfo-8090 | 10055-13 (http://ngx-xfo:8090/, http://ngx-xfo:8090/app/); 10055-4 (http://ngx-xfo:8090/, http://ngx-xfo:8090/app/); 10055-5 (http://ngx-xfo:8090/, http://ngx-xfo:8090/app/); 10055-6 (http://ngx-xfo:8090/, http://ngx-xfo:8090/app/); 10055-3 (http://ngx-xfo:8090/, http://ngx-xfo:8090/app/) |
| ngx-xfo-8094 | none |
| ngx-xfo-8097 | 10020-1 (http://ngx-xfo:8097/, http://ngx-xfo:8097/home/) |
| ngx-xfo-8099 | 10020-1 (http://ngx-xfo:8099/) |
| ngx-xfo | 10020-1 (http://ngx-xfo/, http://ngx-xfo/app/) |

## nuclei http-missing-security-headers

| Target | x-frame-options matcher |
| --- | --- |
| app-xfo-helmet-3000 | no x-frame-options match |
| ngx-xfo-8080 | no x-frame-options match |
| ngx-xfo-8081 | no x-frame-options match |
| ngx-xfo-8083 | no x-frame-options match |
| ngx-xfo-8085 | no x-frame-options match |
| ngx-xfo-8088 | x-frame-options at http://ngx-xfo:8088 |
| ngx-xfo-8094 | no x-frame-options match |
| ngx-xfo-8097 | x-frame-options at http://ngx-xfo:8097/home/ |
| ngx-xfo-8098 | no x-frame-options match |
| ngx-xfo-8099 | x-frame-options at http://ngx-xfo:8099 |
| ngx-xfo | x-frame-options at http://ngx-xfo |
