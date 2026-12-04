CREATE TABLE IF NOT EXISTS frontier_gazette (
 article_key VARCHAR(96) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
 region VARCHAR(24) NOT NULL, category VARCHAR(24) NOT NULL,
 headline VARCHAR(160) NOT NULL, body TEXT NOT NULL,
 published BIGINT UNSIGNED NOT NULL, expires BIGINT UNSIGNED NOT NULL DEFAULT 0,
 KEY gazette_edition(region,published)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
