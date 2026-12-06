/** Esquema do PostgreSQL. Criado na subida da API (idempotente). */
export const schema = `
CREATE TABLE IF NOT EXISTS app_config (
  key   text  PRIMARY KEY,
  value jsonb NOT NULL
);

CREATE TABLE IF NOT EXISTS topics (
  id       text PRIMARY KEY,
  position integer NOT NULL,
  category text NOT NULL,
  title    text NOT NULL,
  summary  text NOT NULL,
  body     jsonb NOT NULL
);
CREATE INDEX IF NOT EXISTS topics_position_idx ON topics (position);

CREATE TABLE IF NOT EXISTS questions (
  id           text PRIMARY KEY,
  topic_id     text NOT NULL REFERENCES topics (id) ON DELETE CASCADE,
  position     integer NOT NULL,
  statement    text NOT NULL,
  options      jsonb NOT NULL,
  answer_index integer NOT NULL,
  explanation  text NOT NULL
);
CREATE INDEX IF NOT EXISTS questions_topic_idx ON questions (topic_id, position);

CREATE TABLE IF NOT EXISTS users (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email               text NOT NULL UNIQUE,
  name                text NOT NULL,
  password_hash       text NOT NULL,
  avatar              text NOT NULL,
  class_code          text,
  created_at          timestamptz NOT NULL DEFAULT now(),
  privacy_version     text,
  privacy_accepted_at timestamptz,
  delete_at           timestamptz
);
CREATE INDEX IF NOT EXISTS users_class_idx ON users (class_code);

CREATE TABLE IF NOT EXISTS user_state (
  user_id uuid  PRIMARY KEY REFERENCES users (id) ON DELETE CASCADE,
  state   jsonb NOT NULL DEFAULT '{}'::jsonb
);

CREATE TABLE IF NOT EXISTS quiz_results (
  id          uuid PRIMARY KEY,
  user_id     uuid NOT NULL REFERENCES users (id) ON DELETE CASCADE,
  topic_id    text NOT NULL,
  topic_title text NOT NULL,
  score       integer NOT NULL,
  total       integer NOT NULL,
  answered_at timestamptz NOT NULL,
  xp          integer NOT NULL,
  crystals    jsonb
);
CREATE INDEX IF NOT EXISTS quiz_results_user_idx ON quiz_results (user_id, answered_at);
`;
