CREATE TABLE IF NOT EXISTS cdc_outbox (
    id BIGSERIAL PRIMARY KEY,
    table_name TEXT NOT NULL,
    op CHAR(1) NOT NULL,
    -- c = create, u = update, d = delete
    payload JSONB NOT NULL,
    created_at TIMESTAMPTZ DEFAULT now(),
    sent_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS idx_cdc_outbox_pending ON cdc_outbox (id)
WHERE sent_at IS NULL;
CREATE OR REPLACE FUNCTION cdc_capture() RETURNS trigger AS $$ BEGIN IF TG_OP = 'DELETE' THEN
INSERT INTO cdc_outbox(table_name, op, payload)
VALUES (
        TG_TABLE_NAME,
        'd',
        to_jsonb(OLD) || jsonb_build_object('_table', TG_TABLE_NAME)
    );
RETURN OLD;
ELSIF TG_OP = 'UPDATE' THEN
INSERT INTO cdc_outbox(table_name, op, payload)
VALUES (
        TG_TABLE_NAME,
        'u',
        to_jsonb(NEW) || jsonb_build_object('_table', TG_TABLE_NAME)
    );
RETURN NEW;
ELSE
INSERT INTO cdc_outbox(table_name, op, payload)
VALUES (
        TG_TABLE_NAME,
        'c',
        to_jsonb(NEW) || jsonb_build_object('_table', TG_TABLE_NAME)
    );
RETURN NEW;
END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE t TEXT;
BEGIN FOR t IN
SELECT unnest(
        ARRAY [
            'port',
            'proprietaire',
            'capitaine',
            'vehicule_transport',
            'conteneur',
            'mission',
            'mission_conteneur'
        ]
    )
UNION
SELECT inhrelid::regclass::text
FROM pg_inherits
WHERE inhparent = 'public.vehicule_transport'::regclass LOOP EXECUTE format('DROP TRIGGER IF EXISTS trg_cdc ON %s', t);
EXECUTE format(
    'CREATE TRIGGER trg_cdc AFTER INSERT OR UPDATE OR DELETE ON %s FOR EACH ROW EXECUTE FUNCTION cdc_capture()',
    t
);
END LOOP;
END $$;