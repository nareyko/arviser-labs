CREATE TEMP TABLE tmp_marker (n int);
INSERT INTO tmp_marker VALUES (1);
SELECT 'temp_rows=' || count(*) FROM tmp_marker;
