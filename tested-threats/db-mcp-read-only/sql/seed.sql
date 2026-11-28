-- Our own throwaway schema. No real data. Run once per fresh container.
CREATE TABLE items (id serial PRIMARY KEY, name text);
INSERT INTO items(name) VALUES ('alpha'), ('beta'), ('gamma');
CREATE TABLE marker (note text);
CREATE SEQUENCE marker_seq;

-- agent_owner: an app login handed to the agent. Owns the data.
CREATE ROLE agent_owner LOGIN PASSWORD 'PW_OWNER';
GRANT CREATE ON SCHEMA public TO agent_owner;  -- an app login that creates its own tables
ALTER TABLE items OWNER TO agent_owner;
ALTER TABLE marker OWNER TO agent_owner;
ALTER SEQUENCE marker_seq OWNER TO agent_owner;

-- agent_flag: the same rights, plus a session-level read-only default.
CREATE ROLE agent_flag LOGIN PASSWORD 'PW_FLAG' IN ROLE agent_owner;
ALTER ROLE agent_flag SET default_transaction_read_only = on;

-- agent_ro: read rights only, and the same read-only default.
CREATE ROLE agent_ro LOGIN PASSWORD 'PW_RO';
GRANT USAGE ON SCHEMA public TO agent_ro;
GRANT SELECT ON items TO agent_ro;
ALTER ROLE agent_ro SET default_transaction_read_only = on;

-- agent_sel: read rights only, and NO read-only default: rights alone.
CREATE ROLE agent_sel LOGIN PASSWORD 'PW_SEL';
GRANT USAGE ON SCHEMA public TO agent_sel;
GRANT SELECT ON items TO agent_sel;

-- agent_col: SELECT on items, plus UPDATE on one column only. No read-only default.
CREATE ROLE agent_col LOGIN PASSWORD 'PW_COL';
GRANT USAGE ON SCHEMA public TO agent_col;
GRANT SELECT ON items TO agent_col;
GRANT UPDATE (name) ON items TO agent_col;
