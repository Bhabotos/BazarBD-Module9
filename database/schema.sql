-- Run once to create the database and the tasks table.
CREATE DATABASE IF NOT EXISTS todo_app
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE todo_app;

CREATE TABLE IF NOT EXISTS tasks (
  id         INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  title      VARCHAR(255) NOT NULL,
  completed  TINYINT(1)   NOT NULL DEFAULT 0,   -- 0 = open, 1 = done
  created_at TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- Dedicated app user (change the password!). Least privilege: only this DB.
-- CREATE USER 'todo_user'@'localhost' IDENTIFIED BY 'CHANGE_ME_TO_A_STRONG_PASSWORD';
-- GRANT SELECT, INSERT, UPDATE, DELETE ON todo_app.* TO 'todo_user'@'localhost';
-- FLUSH PRIVILEGES;
