CREATE TABLE IF NOT EXISTS analytics_events (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  occurred_at TEXT NOT NULL,
  received_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  event TEXT NOT NULL,
  game TEXT,
  install_hash TEXT NOT NULL,
  platform TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_analytics_time
  ON analytics_events(occurred_at);
CREATE INDEX IF NOT EXISTS idx_analytics_event_game
  ON analytics_events(event, game);
