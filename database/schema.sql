DROP TABLE IF EXISTS survey_support_sources CASCADE;
DROP TABLE IF EXISTS survey_unmet_needs CASCADE;
DROP TABLE IF EXISTS survey_responses CASCADE;
DROP TABLE IF EXISTS access_log CASCADE;
DROP FUNCTION IF EXISTS forbid_log_changes();
DROP TABLE IF EXISTS data_requests CASCADE;
DROP SEQUENCE IF EXISTS req_seq;
DROP VIEW IF EXISTS safety_queue;
DROP TABLE IF EXISTS safety_events CASCADE;
DROP TABLE IF EXISTS messages CASCADE;
DROP TABLE IF EXISTS chat_sessions CASCADE;
DROP VIEW IF EXISTS organisations_to_verify;
DROP VIEW IF EXISTS kb_items_visible;
DROP TABLE IF EXISTS organisation_languages CASCADE;
DROP TABLE IF EXISTS organisations CASCADE;
DROP SEQUENCE IF EXISTS org_seq;
DROP TABLE IF EXISTS kb_items CASCADE;
DROP SEQUENCE IF EXISTS kb_seq;
DROP TABLE IF EXISTS staff CASCADE;
DROP TABLE IF EXISTS checkin_side_effects CASCADE;
DROP TABLE IF EXISTS health_checkins CASCADE;
DROP TABLE IF EXISTS health_profile_treatments CASCADE;
DROP TABLE IF EXISTS health_profiles CASCADE;
DROP TABLE IF EXISTS consents CASCADE;
DROP SEQUENCE IF EXISTS consent_seq;
DROP TABLE IF EXISTS identities CASCADE;
DROP TABLE IF EXISTS users CASCADE;
CREATE TABLE users (
  user_pid             UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  age_band             VARCHAR(10) NOT NULL
                       CHECK (age_band IN ('18-29','30-39','40-49','50-59','60+')),
  governorate          CHAR(5) NOT NULL
                       CHECK (governorate ~ '^TN-[0-9]{2}$'),
  preferred_language   VARCHAR(10) NOT NULL
                       CHECK (preferred_language IN ('Darija','French','MSA','Mixed')),
  access_channel       VARCHAR(10)
                       CHECK (access_channel IN ('App','Web','WhatsApp','Voice')),
  age_confirmed_18plus BOOLEAN NOT NULL CHECK (age_confirmed_18plus = TRUE),
  registration_date    DATE NOT NULL DEFAULT CURRENT_DATE,
  last_active_date     DATE,
  CHECK (last_active_date >= registration_date)
);

CREATE TABLE identities (
  identity_record_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_pid           UUID NOT NULL UNIQUE
                     REFERENCES users(user_pid) ON DELETE CASCADE,
  phone_number_enc   BYTEA NOT NULL,
  phone_hash         CHAR(64) NOT NULL UNIQUE,
  display_name_enc   BYTEA,
  created_at         TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE SEQUENCE consent_seq;

CREATE TABLE consents (
  consent_id      VARCHAR(8) PRIMARY KEY
                  DEFAULT 'CS-' || lpad(nextval('consent_seq')::text, 5, '0')
                  CHECK (consent_id ~ '^CS-[0-9]{5}$'),
  user_pid        UUID REFERENCES users(user_pid) ON DELETE SET NULL,
  consent_purpose VARCHAR(25) NOT NULL
                  CHECK (consent_purpose IN ('Service use','Health data',
                         'AI training reuse','Research interview','Survey',
                         'Usability test','Recording')),
  consent_version VARCHAR(10) NOT NULL
                  CHECK (consent_version ~ '^v[0-9]+\.[0-9]+$'),
  consent_status  VARCHAR(10) NOT NULL
                  CHECK (consent_status IN ('Given','Withdrawn','Expired')),
  given_at        TIMESTAMPTZ NOT NULL,
  withdrawn_at    TIMESTAMPTZ,
  capture_method  VARCHAR(20) NOT NULL
                  CHECK (capture_method IN ('In-app','Written form','Recorded verbal')),
  CHECK (withdrawn_at IS NULL OR withdrawn_at >= given_at),
  CHECK (consent_status <> 'Withdrawn' OR withdrawn_at IS NOT NULL)
);

CREATE TABLE health_profiles (
  user_pid                UUID PRIMARY KEY
                          REFERENCES users(user_pid) ON DELETE CASCADE,
  cancer_type             VARCHAR(25)
                          CHECK (cancer_type IN ('Breast','Cervical','Other','Prefer not to say')),
  care_phase              VARCHAR(30),   -- CHECK a ajouter (liste AT-007)
  diagnosis_period_band   VARCHAR(10)
                          CHECK (diagnosis_period_band IN ('<1 yr','1-2 yrs','3-5 yrs','>5 yrs')),
  diagnosis_year          SMALLINT
                          CHECK (diagnosis_year BETWEEN 1950 AND EXTRACT(YEAR FROM CURRENT_DATE)),
  facility_type           VARCHAR(20)
                          CHECK (facility_type IN ('Public hospital','Private clinic',
                                 'Abroad','Prefer not to say')),
  fertility_info_interest BOOLEAN,
  health_consent_version  VARCHAR(10) NOT NULL,
  updated_at              TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE health_profile_treatments (
  user_pid       UUID NOT NULL
                 REFERENCES health_profiles(user_pid) ON DELETE CASCADE,
  treatment_type VARCHAR(20) NOT NULL
                 CHECK (treatment_type IN ('Surgery','Reconstruction','Chemotherapy',
                        'Radiotherapy','Hormone therapy','Targeted therapy',
                        'Immunotherapy','Prefer not to say')),
  PRIMARY KEY (user_pid, treatment_type)
);

CREATE TABLE health_checkins (
  checkin_id   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_pid     UUID NOT NULL REFERENCES users(user_pid) ON DELETE CASCADE,
  checkin_date DATE NOT NULL
);

CREATE TABLE checkin_side_effects (
  checkin_id  UUID NOT NULL
              REFERENCES health_checkins(checkin_id) ON DELETE CASCADE,
  side_effect VARCHAR(25) NOT NULL,      -- CHECK a ajouter (liste AT-073)
  PRIMARY KEY (checkin_id, side_effect)
);

CREATE TABLE staff (
  staff_id      VARCHAR(10) PRIMARY KEY
                CHECK (staff_id ~ '^[A-Z]{2,3}-[0-9]{2,3}$'),
  login         VARCHAR(100) NOT NULL UNIQUE,
  password_hash VARCHAR(255) NOT NULL,
  role          VARCHAR(20) NOT NULL
                CHECK (role IN ('Data steward','Clinical reviewer',
                       'Safety reviewer','Content team','Admin')),
  mfa_enabled   BOOLEAN NOT NULL DEFAULT TRUE,
  active        BOOLEAN NOT NULL DEFAULT TRUE,
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE SEQUENCE kb_seq;

CREATE TABLE kb_items (
  content_id         VARCHAR(7) PRIMARY KEY
                     DEFAULT 'KB-' || lpad(nextval('kb_seq')::text, 4, '0')
                     CHECK (content_id ~ '^KB-[0-9]{4}$'),
  clinical_reviewer  VARCHAR(10) REFERENCES staff(staff_id) ON DELETE RESTRICT,
  superseded_by      VARCHAR(7) REFERENCES kb_items(content_id) ON DELETE SET NULL,
  title              VARCHAR(200) NOT NULL,
  topic              VARCHAR(50) NOT NULL,
  content_text       TEXT NOT NULL,
  language           VARCHAR(10) NOT NULL
                     CHECK (language IN ('Darija','French','MSA')),
  source_type        VARCHAR(25) NOT NULL,   -- CHECK a ajouter (liste AT-044)
  source_reference   TEXT NOT NULL,
  evidence_level     VARCHAR(20)
                     CHECK (evidence_level IN ('High','Moderate','Low','Expert opinion')),
  local_applicability VARCHAR(20)
                     CHECK (local_applicability IN ('Applies','Needs adaptation','Not applicable')),
  content_version    VARCHAR(10) NOT NULL
                     CHECK (content_version ~ '^v[0-9]+\.[0-9]+$'),
  approval_status    VARCHAR(20) NOT NULL DEFAULT 'Draft'
                     CHECK (approval_status IN ('Draft','Clinically approved','Retired')),
  review_date        DATE,
  expiry_date        DATE,
  is_fictional       BOOLEAN NOT NULL DEFAULT TRUE,
  CHECK (superseded_by IS NULL OR superseded_by <> content_id),
  CHECK (expiry_date IS NULL OR review_date IS NULL OR expiry_date > review_date),
  CHECK (approval_status <> 'Clinically approved'
         OR (clinical_reviewer IS NOT NULL
             AND review_date IS NOT NULL
             AND expiry_date IS NOT NULL))
);

CREATE VIEW kb_items_visible AS
SELECT * FROM kb_items
WHERE approval_status = 'Clinically approved'
  AND expiry_date >= CURRENT_DATE;
CREATE SEQUENCE org_seq;

CREATE TABLE organisations (
  org_id              VARCHAR(7) PRIMARY KEY
                      DEFAULT 'ORG-' || lpad(nextval('org_seq')::text, 3, '0')
                      CHECK (org_id ~ '^ORG-[0-9]{3}$'),
  org_name            VARCHAR(200) NOT NULL,
  service_type        VARCHAR(30) NOT NULL,  -- CHECK a ajouter (liste AT-032)
  governorate         CHAR(5) NOT NULL CHECK (governorate ~ '^TN-[0-9]{2}$'),
  contact_phone       VARCHAR(20),
  address             TEXT,
  cost                VARCHAR(20)
                      CHECK (cost IN ('Free','Covered by CNAM','Paid','Unknown')),
  verified_date       DATE NOT NULL,
  verification_method VARCHAR(25)
                      CHECK (verification_method IN ('Phone call','Site visit',
                             'Partner confirmation'))
);
CREATE TABLE organisation_languages (
  org_id   VARCHAR(7) NOT NULL
           REFERENCES organisations(org_id) ON DELETE CASCADE,
  language VARCHAR(10) NOT NULL CHECK (language IN ('Darija','French','MSA')),
  PRIMARY KEY (org_id, language)
);
CREATE VIEW organisations_to_verify AS
SELECT * FROM organisations
WHERE verified_date < CURRENT_DATE - INTERVAL '12 months';
-- ===== Bloc 4 : conversation et securite =====


CREATE TABLE chat_sessions (
  session_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_pid   UUID NOT NULL REFERENCES users(user_pid) ON DELETE CASCADE,
  channel    VARCHAR(10) NOT NULL
             CHECK (channel IN ('App','Web','WhatsApp','Voice')),
  started_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  ended_at   TIMESTAMPTZ,
  CHECK (ended_at IS NULL OR ended_at >= started_at)
);

CREATE TABLE messages (
  message_id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id          UUID NOT NULL
                      REFERENCES chat_sessions(session_id) ON DELETE CASCADE,
  content_id          VARCHAR(7)
                      REFERENCES kb_items(content_id) ON DELETE SET NULL,
  sender_role         VARCHAR(15) NOT NULL
                      CHECK (sender_role IN ('User','AI','Human reviewer')),
  message_timestamp   TIMESTAMPTZ NOT NULL DEFAULT now(),
  message_text        TEXT NOT NULL,
  detected_language   VARCHAR(10)
                      CHECK (detected_language IN ('Darija','French','MSA','Mixed')),
  topic_tag           VARCHAR(50),
  distress_flag       BOOLEAN NOT NULL DEFAULT FALSE,
  rephrase_flag       BOOLEAN NOT NULL DEFAULT FALSE,
  error_flag          BOOLEAN NOT NULL DEFAULT FALSE,
  response_latency_ms INTEGER CHECK (response_latency_ms >= 0),
  kb_version          VARCHAR(12) CHECK (kb_version ~ '^KB-[0-9]{8}$'),
  user_feedback       SMALLINT CHECK (user_feedback BETWEEN 1 AND 5),
  CHECK (user_feedback IS NULL OR sender_role = 'AI')
);

CREATE TABLE safety_events (
  event_id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_pid         UUID REFERENCES users(user_pid) ON DELETE SET NULL,
  session_id       UUID REFERENCES chat_sessions(session_id) ON DELETE SET NULL,
  reviewer_id      VARCHAR(10) REFERENCES staff(staff_id) ON DELETE RESTRICT,
  org_id           VARCHAR(7) REFERENCES organisations(org_id) ON DELETE SET NULL,
  trigger_type     VARCHAR(30) NOT NULL,   -- CHECK a ajouter (liste AT-022)
  severity         VARCHAR(10) NOT NULL
                   CHECK (severity IN ('Low','Medium','High','Critical')),
  action_taken     VARCHAR(20)
                   CHECK (action_taken IN ('Resource shared','Human contacted',
                          'Referral','None needed')),
  event_status     VARCHAR(12) NOT NULL DEFAULT 'Open'
                   CHECK (event_status IN ('Open','In progress','Resolved','Closed')),
  flagged_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
  resolved_at      TIMESTAMPTZ,
  referral_outcome VARCHAR(10)
                   CHECK (referral_outcome IN ('Contacted','Attended','Declined',
                          'Unknown','N/A')),
  CHECK (resolved_at IS NULL OR resolved_at >= flagged_at),
  CHECK (event_status NOT IN ('Resolved','Closed') OR resolved_at IS NOT NULL)
);

CREATE VIEW safety_queue AS
SELECT e.*,
       CASE severity WHEN 'Critical' THEN 1 WHEN 'High' THEN 2
                     WHEN 'Medium' THEN 3 ELSE 4 END AS severity_rank,
       (resolved_at - flagged_at) AS resolution_delay
FROM safety_events e;

CREATE INDEX idx_checkins_user    ON health_checkins(user_pid);
CREATE INDEX idx_sessions_user    ON chat_sessions(user_pid);
CREATE INDEX idx_messages_session ON messages(session_id, message_timestamp);
CREATE INDEX idx_events_status    ON safety_events(event_status, severity);


CREATE SEQUENCE req_seq;

CREATE TABLE data_requests (
  request_id     VARCHAR(7) PRIMARY KEY
                 DEFAULT 'REQ-' || lpad(nextval('req_seq')::text, 3, '0')
                 CHECK (request_id ~ '^REQ-[0-9]{3}$'),
  user_pid       UUID REFERENCES users(user_pid) ON DELETE SET NULL,
  handled_by     VARCHAR(10) REFERENCES staff(staff_id) ON DELETE RESTRICT,
  record_type    VARCHAR(25) NOT NULL
                 CHECK (record_type IN ('Access request','Rectification',
                        'Deletion request','Consent withdrawal','Incident / breach')),
  received_at    DATE NOT NULL DEFAULT CURRENT_DATE,
  closed_at      DATE,
  outcome        TEXT,
  inpdp_notified BOOLEAN NOT NULL DEFAULT FALSE,
  CHECK (closed_at IS NULL OR closed_at >= received_at),
  CHECK (NOT inpdp_notified OR record_type = 'Incident / breach')
);

CREATE TABLE access_log (
  log_id      UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  staff_id    VARCHAR(10) NOT NULL REFERENCES staff(staff_id) ON DELETE RESTRICT,
  table_name  VARCHAR(50) NOT NULL,
  record_ref  VARCHAR(50) NOT NULL,
  action      VARCHAR(10) NOT NULL
              CHECK (action IN ('Read','Export','Edit','Delete')),
  purpose     VARCHAR(20) NOT NULL
              CHECK (purpose IN ('Safety follow-up','Support','Analysis',
                     'Maintenance','Audit','Other')),
  accessed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE FUNCTION forbid_log_changes() RETURNS trigger AS $$
BEGIN
  RAISE EXCEPTION 'access_log est en ajout seul : modification et suppression interdites';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER access_log_append_only
  BEFORE UPDATE OR DELETE ON access_log
  FOR EACH ROW EXECUTE FUNCTION forbid_log_changes();

CREATE TRIGGER access_log_no_truncate
  BEFORE TRUNCATE ON access_log
  FOR EACH STATEMENT EXECUTE FUNCTION forbid_log_changes();

CREATE INDEX idx_access_log_time ON access_log(accessed_at);

CREATE TABLE survey_responses (
  response_id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_pid                  UUID NOT NULL REFERENCES users(user_pid) ON DELETE CASCADE,
  consent_id                VARCHAR(8) NOT NULL
                            REFERENCES consents(consent_id) ON DELETE RESTRICT,
  survey_wave               VARCHAR(5) NOT NULL CHECK (survey_wave ~ '^W[0-9]+$'),
  survey_date               DATE NOT NULL,
  time_since_diagnosis_band VARCHAR(10)
                            CHECK (time_since_diagnosis_band IN ('<1 yr','1-2 yrs','3-5 yrs','>5 yrs')),
  quality_of_life_score     NUMERIC(5,2),
  chifaa_satisfaction       SMALLINT CHECK (chifaa_satisfaction BETWEEN 1 AND 5),
  open_comments             TEXT
);
CREATE TABLE survey_unmet_needs (
  response_id UUID NOT NULL
              REFERENCES survey_responses(response_id) ON DELETE CASCADE,
  need        VARCHAR(15) NOT NULL
              CHECK (need IN ('Information','Emotional','Financial','Legal',
                     'Fertility','Practical','Other')),
  PRIMARY KEY (response_id, need)
);
CREATE TABLE survey_support_sources (
  response_id UUID NOT NULL
              REFERENCES survey_responses(response_id) ON DELETE CASCADE,
  source      VARCHAR(15) NOT NULL
              CHECK (source IN ('Family','Peers','Association','Clinician',
                     'Online','CHIFAA')),
  PRIMARY KEY (response_id, source)
);