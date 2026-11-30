# Run 1: stopped during the pull of 1.6.0

The runner process was killed from outside at about 09:52Z (exit 144) while it pulled the 1.6.0 image. Cells for 1.2.0, 1.3.0 and 1.5.0 and all controls had finished; their raw files are kept as observed. No summary or hash list was written by the runner. Run 2 repeats the whole matrix with the same files and the same expectations.

Later on 2026-11-28: the container logs in logs/ are copies with some lines removed for publication; the first line of each says how many. The full logs are kept privately. SHA256SUMS was rewritten over the files as they are now.
