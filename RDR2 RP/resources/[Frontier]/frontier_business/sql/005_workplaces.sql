-- Existing ranks keep their legacy broad permissions until a shareholder enables scoped work.
CREATE TABLE IF NOT EXISTS fb_workplace_policies (
 rank_id CHAR(32) NOT NULL PRIMARY KEY,
 policy LONGTEXT NOT NULL,
 FOREIGN KEY(rank_id) REFERENCES fb_ranks(id) ON DELETE CASCADE
) ENGINE=InnoDB;
CREATE TABLE IF NOT EXISTS fb_workplace_names (
 company_id CHAR(32) NOT NULL,
 facility_id CHAR(32) NOT NULL,
 label VARCHAR(60) NOT NULL,
 PRIMARY KEY(company_id,facility_id),
 FOREIGN KEY(company_id) REFERENCES fb_companies(id) ON DELETE CASCADE
) ENGINE=InnoDB;
