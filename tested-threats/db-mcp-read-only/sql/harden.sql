-- Revoke the two PUBLIC defaults the X cells exercise.
REVOKE TEMPORARY ON DATABASE lab FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION lo_from_bytea(oid, bytea), lo_create(oid), lo_creat(integer) FROM PUBLIC;
