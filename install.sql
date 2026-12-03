-- RLX 0.31.0: database and user. Run it once (HeidiSQL, phpMyAdmin, mysql -u root -p < install.sql).
-- Use your own password, and the same one in resources\rlx\server\config.lua.
-- The tables are created by RLX when the server starts.
CREATE DATABASE IF NOT EXISTS rlx CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER IF NOT EXISTS 'rlx'@'localhost' IDENTIFIED BY 'CHANGE_ME';
CREATE USER IF NOT EXISTS 'rlx'@'127.0.0.1' IDENTIFIED BY 'CHANGE_ME';
GRANT ALL PRIVILEGES ON rlx.* TO 'rlx'@'localhost';
GRANT ALL PRIVILEGES ON rlx.* TO 'rlx'@'127.0.0.1';
FLUSH PRIVILEGES;