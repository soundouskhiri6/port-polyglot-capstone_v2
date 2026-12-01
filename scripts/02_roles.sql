DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'admin_port') THEN
        EXECUTE 'CREATE ROLE admin_port NOLOGIN';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'agent_douane') THEN
        EXECUTE 'CREATE ROLE agent_douane NOLOGIN';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'logisticien') THEN
        EXECUTE 'CREATE ROLE logisticien NOLOGIN';
    END IF;
END
$$;

ALTER ROLE admin_port NOLOGIN CREATEROLE CREATEDB;
ALTER ROLE agent_douane NOLOGIN;
ALTER ROLE logisticien NOLOGIN;

GRANT CONNECT ON DATABASE advdb TO admin_port, agent_douane, logisticien;
GRANT USAGE, CREATE ON SCHEMA public TO admin_port;
GRANT USAGE ON SCHEMA public TO agent_douane, logisticien;

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO admin_port;
GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO admin_port;

REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM agent_douane, logisticien;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM agent_douane, logisticien;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO agent_douane;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO logisticien;
GRANT INSERT, UPDATE ON mission, mission_conteneur TO logisticien;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO logisticien;

ALTER DEFAULT PRIVILEGES FOR ROLE student IN SCHEMA public
    GRANT ALL PRIVILEGES ON TABLES TO admin_port;
ALTER DEFAULT PRIVILEGES FOR ROLE student IN SCHEMA public
    GRANT SELECT ON TABLES TO agent_douane, logisticien;
ALTER DEFAULT PRIVILEGES FOR ROLE student IN SCHEMA public
    GRANT ALL PRIVILEGES ON SEQUENCES TO admin_port;
ALTER DEFAULT PRIVILEGES FOR ROLE student IN SCHEMA public
    GRANT USAGE, SELECT ON SEQUENCES TO logisticien;
