CREATE DATABASE social_network;
USE social_network;

CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FULLTEXT(content),
    CONSTRAINT fk_posts_users
        FOREIGN KEY (user_id)
        REFERENCES users(user_id)
);

CREATE TABLE comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comments_users
        FOREIGN KEY (user_id)
        REFERENCES users(user_id),
    CONSTRAINT fk_comments_posts
        FOREIGN KEY (post_id)
        REFERENCES posts(post_id)
);

CREATE TABLE likes (
    like_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, post_id),
    CONSTRAINT fk_likes_users
        FOREIGN KEY (user_id)
        REFERENCES users(user_id),
    CONSTRAINT fk_likes_posts
        FOREIGN KEY (post_id)
        REFERENCES posts(post_id)
);

CREATE TABLE friends (
    friend_relation_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_friends_user
        FOREIGN KEY (user_id)
        REFERENCES users(user_id),
    CONSTRAINT fk_friends_friend
        FOREIGN KEY (friend_id)
        REFERENCES users(user_id)
);

CREATE TABLE post_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    post_content TEXT,
    deleted_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users(username, password, email)
VALUES
('anminh', '123456', 'anminh@gmail.com'),
('ngocanh', '123456', 'ngocanh@gmail.com'),
('hoanglong', '123456', 'hoanglong@gmail.com');

INSERT INTO posts(user_id, content)
VALUES
(1, 'Xin chao moi nguoi'),
(2, 'Hom nay troi dep'),
(3, 'Dang hoc MySQL trigger');

INSERT INTO comments(user_id, post_id, content)
VALUES
(2, 1, 'Bai viet hay'),
(3, 1, 'Toi dong y'),
(1, 2, 'Chinh xac');

INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(user_id, friend_id)
VALUES
(1, 2),
(2, 3);

CREATE VIEW view_user_info AS
SELECT 
    user_id,
    username,
    email,
    created_at
FROM users;

DELIMITER $$

CREATE PROCEDURE sp_add_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    DECLARE v_count INT;

    SELECT COUNT(*) INTO v_count
    FROM users
    WHERE username = p_username
       OR email = p_email;

    IF v_count > 0 THEN
        SELECT 'Username hoặc Email đã tồn tại' AS message;
    ELSE
        INSERT INTO users(username, password, email)
        VALUES(p_username, p_password, p_email);

        SELECT 'Đăng ký tài khoản thành công' AS message;
    END IF;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_like_insert
AFTER INSERT ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_like_delete
AFTER DELETE ON likes
FOR EACH ROW
BEGIN
    UPDATE posts
    SET like_count =
        CASE
            WHEN like_count > 0 THEN like_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN
    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0 THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;
END $$

DELIMITER ;

DELIMITER $$

CREATE PROCEDURE sp_user_activity_report()
BEGIN
    SELECT
        u.user_id,
        u.username,
        COUNT(DISTINCT p.post_id) AS total_posts,
        COUNT(DISTINCT l.like_id) AS total_likes,
        COUNT(DISTINCT c.comment_id) AS total_comments
    FROM users u
    LEFT JOIN posts p
        ON u.user_id = p.user_id
    LEFT JOIN likes l
        ON u.user_id = l.user_id
    LEFT JOIN comments c
        ON u.user_id = c.user_id
    GROUP BY u.user_id, u.username;
END $$

DELIMITER ;

DELIMITER $$

CREATE PROCEDURE sp_delete_user(
    IN p_user_id INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'Xóa thất bại - rollback toàn bộ dữ liệu' AS message;
    END;

    START TRANSACTION;

    DELETE FROM likes
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    DELETE FROM comments
    WHERE user_id = p_user_id
       OR post_id IN (
            SELECT post_id
            FROM posts
            WHERE user_id = p_user_id
       );

    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    DELETE FROM posts
    WHERE user_id = p_user_id;

    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;

    SELECT 'Xóa user thành công' AS message;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN
    DECLARE v_count INT;

    IF NEW.user_id = NEW.friend_id THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Không thể tự kết bạn với chính mình';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM friends
    WHERE user_id = NEW.user_id
      AND friend_id = NEW.friend_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Quan hệ bạn bè đã tồn tại';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM friends
    WHERE user_id = NEW.friend_id
      AND friend_id = NEW.user_id;

    IF v_count > 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lời mời kết bạn đảo chiều đã tồn tại';
    END IF;
END $$

DELIMITER ;

DELIMITER $$

CREATE TRIGGER tg_after_post_delete
AFTER DELETE ON posts
FOR EACH ROW
BEGIN
    INSERT INTO post_logs(post_id, post_content)
    VALUES(OLD.post_id, OLD.content);
END $$

DELIMITER ;

SELECT * FROM view_user_info;

CALL sp_add_user('tuananh', '123456', 'tuananh@gmail.com');

CALL sp_user_activity_report();

DELETE FROM likes
WHERE like_id = 1;

DELETE FROM comments
WHERE comment_id = 1;

DELETE FROM posts
WHERE post_id = 3;

SELECT * FROM post_logs;

CALL sp_delete_user(2);