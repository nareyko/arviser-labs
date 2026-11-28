# Smoke run 1: nginx targets did not start

The four nginx containers exited at start. The config files were mode 640 and the containers run with `--cap-drop ALL`, so root inside the container had no DAC_OVERRIDE and could not read them. Fixed with `chmod -R a+rX targets tests`.

Surprise kept on record: `tls-old-versions.sh` and `git-exposure.sh` reported "ok" against hosts that did not resolve. A test that passes on an unreachable host proves nothing. All five tests now print `ERROR ... unreachable` and exit 2 in that case. Results in this folder are not used on any page.
