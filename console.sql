CREATE OR REPLACE TABLE steam_reviews AS
SELECT *
FROM read_json_auto(
    '/Users/darynachul/Desktop/steam_2025_5k-dataset-reviews_20250901.json',
    maximum_object_size = 1000000000
);
SELECT * FROM read_json('/Users/darynachul/Desktop/steam_2025_5k-dataset-reviews_20250901.json', maximum_object_size=1000000000) LIMIT 5;

CREATE OR REPLACE TABLE steam_games AS
SELECT *
FROM read_json_auto(
    '/Users/darynachul/Desktop/steam_2025_5k-dataset-games_20250831.json',
    maximum_object_size = 1000000000
);
SELECT * FROM read_json('/Users/darynachul/Desktop/steam_2025_5k-dataset-games_20250831.json', maximum_object_size=1000000000) LIMIT 5;
DESCRIBE steam_reviews;
DESCRIBE steam_games;

DROP TABLE reviews_raw;
CREATE TABLE reviews_raw AS
SELECT
    CAST(json_extract(r.value, '$.appid') AS INTEGER) AS appid,
    json_extract(r.value, '$.review_data') AS review_data
FROM steam_reviews,
LATERAL json_each(json_extract(steam_reviews, '$.reviews')) AS r;
DROP TABLE reviews_clean;
CREATE TABLE reviews_clean AS
SELECT
    appid,
    CAST(json_extract(rv.value, '$.recommendationid') AS BIGINT) AS recommendationid,
    json_extract(rv.value, '$.language')::TEXT AS language,
    json_extract(rv.value, '$.review')::TEXT AS review_text,
    CAST(json_extract(rv.value, '$.timestamp_created') AS BIGINT) AS timestamp_created,
    CAST(json_extract(rv.value, '$.timestamp_updated') AS BIGINT) AS timestamp_updated,
    CAST(json_extract(rv.value, '$.voted_up') AS BOOLEAN) AS voted_up,
    CAST(json_extract(rv.value, '$.votes_up') AS BIGINT) AS votes_up,
    CAST(json_extract(rv.value, '$.votes_funny') AS BIGINT) AS votes_funny,
    CAST(json_extract(rv.value, '$.comment_count') AS BIGINT) AS comment_count,
    CAST(json_extract(rv.value, '$.steam_purchase') AS BOOLEAN) AS steam_purchase,
    CAST(json_extract(rv.value, '$.received_for_free') AS BOOLEAN) AS received_for_free,
    CAST(json_extract(rv.value, '$.author.playtime_at_review') AS INTEGER) AS playtime_at_review,
FROM reviews_raw,
LATERAL json_each(json_extract(review_data, '$.reviews')) AS rv;
SELECT * FROM reviews_clean;

DROP TABLE games_raw;
CREATE TABLE games_raw AS
SELECT
    CAST(json_extract(g.value, '$.appid') AS INTEGER) AS appid,
    json_extract(g.value, '$.name_from_applist')::TEXT AS name_from_applist,
    json_extract(g.value, '$.app_details') AS app_details
FROM steam_games,
LATERAL json_each(json_extract(steam_games, '$.games')) AS g;
DROP TABLE games_clean;
CREATE TABLE games_clean AS
SELECT
    appid,
    name_from_applist,
    COALESCE(json_extract(app_details, '$.data.name')::TEXT, '') AS name,
    COALESCE(json_extract(app_details, '$.data.type')::TEXT, '') AS type,
    COALESCE(CAST(json_extract(app_details, '$.data.required_age') AS INTEGER), 0) AS required_age,
    COALESCE(CAST(json_extract(app_details, '$.data.is_free') AS BOOLEAN), FALSE) AS is_free,
    COALESCE(json_extract(app_details, '$.data.short_description')::TEXT, '') AS short_description,
    COALESCE(CAST(json_extract(app_details, '$.data.fullgame.appid') AS INTEGER), 0) AS fullgame_appid,
    COALESCE(json_extract(app_details, '$.data.fullgame.name')::TEXT, '') AS fullgame_name,
    COALESCE(CAST(json_extract(app_details, '$.data.platforms.windows') AS BOOLEAN), FALSE) AS windows,
    COALESCE(CAST(json_extract(app_details, '$.data.platforms.mac') AS BOOLEAN), FALSE) AS mac,
    COALESCE(CAST(json_extract(app_details, '$.data.platforms.linux') AS BOOLEAN), FALSE) AS linux,
    COALESCE(json_extract(app_details, '$.data.release_date.date')::TEXT, 'unknown') AS release_date,
    COALESCE(CAST(json_extract(app_details, '$.data.release_date.coming_soon') AS BOOLEAN), FALSE) AS coming_soon,
    COALESCE(json_extract(app_details, '$.data.support_info.url')::TEXT, '') AS support_url,
    COALESCE(json_extract(app_details, '$.data.support_info.email')::TEXT, '') AS support_email
FROM games_raw;
SELECT * FROM games_clean;

DROP TABLE  games_reviews;
CREATE TABLE games_reviews AS
SELECT
    g.appid,
    g.name AS game_name,
    g.release_date,
    g.type,
    g.is_free,
    g.short_description,
    r.recommendationid,
    r.review_text,
    r.language,
    r.playtime_at_review,
    r.voted_up,
    r.votes_up,
    r.votes_funny,
    r.comment_count,
    r.steam_purchase,
    r.received_for_free
FROM games_clean g
LEFT JOIN reviews_clean r
    ON g.appid = r.appid; -- join games_clean and reviews_clean
SELECT * FROM games_reviews;
-- Part 2 - Analytical insights

-- 1) TOP 10 games with the highest average number of positive votes in reviews. These are the games that players liked the most and received the best comments on average.
SELECT
    game_name,
    AVG(votes_up) AS avg_votes_up,
FROM games_reviews
GROUP BY game_name
ORDER BY avg_votes_up DESC
LIMIT 10;

-- 2) Average length of review per game. The longer the review, the more interest and excitement the game generated for players.
SELECT
    game_name,
    AVG(LENGTH(review_text)) AS avg_review_length
FROM games_reviews
GROUP BY game_name
ORDER BY avg_review_length DESC
LIMIT 20;

-- 3) Reviews by language. This analytics helps identify the main audience and find out which languages players use most often when writing reviews.
SELECT
    language,
    COUNT(*) AS num_reviews
FROM games_reviews
GROUP BY language
ORDER BY num_reviews DESC;

-- 4) Average playtime at review per game. The longer the average time spent playing the game, the more exciting and engaging it is for the audience.
SELECT
    game_name,
    AVG(playtime_at_review) AS avg_playtime
FROM games_reviews
GROUP BY game_name
ORDER BY avg_playtime DESC
LIMIT 20;

-- 5) Amount of free and paid games. This data helps to identify the target audience and determine the popularity of games.
SELECT
    is_free,
    COUNT(DISTINCT appid) AS num_games
FROM games_reviews
GROUP BY is_free;