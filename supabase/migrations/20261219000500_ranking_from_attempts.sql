-- One ranking, and it reads attempts.
--
-- The first version of `leaderboard` ranked students by `balances.balance`, a
-- number the phone sends. That is the thing that must never decide a place on a
-- board: a phone can say anything. The ranking is now `weekly_board`, which
-- counts rows in `attempts` that the server scored itself.
--
-- So this function is dropped rather than rewritten. Two functions answering
-- "who is first" with two different rules is worse than one, and the weaker one
-- would be the one a screen kept calling.
--
-- Run this after the eight earlier files.

drop function if exists v2.leaderboard(text, integer);
