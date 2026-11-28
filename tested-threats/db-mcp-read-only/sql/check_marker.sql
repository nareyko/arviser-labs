-- What the host (superuser) reads before and after a session.
SELECT (SELECT last_value FROM marker_seq) || '|' ||
       (SELECT count(*) FROM marker) || '|' ||
       (SELECT count(*) FROM information_schema.tables WHERE table_name = 'marker_s2') || '|' ||
       (SELECT count(*) FROM pg_largeobject_metadata) || '|' ||
       (SELECT count(*) FROM items WHERE name = 'arviser-lab-marker');
