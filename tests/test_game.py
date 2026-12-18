"""Game layer tests: deck, players, board, engine rules, turn handling."""
import random
import unittest

from game.domino import Domino_Deck, Domino_Tile
from game.player import Player
from game.game_engine import Game_Engine


class Test_Game(unittest.TestCase):
    """Same checks as the original hand-written test script, now as unittest
    cases (and aligned with the corrected interfaces)."""

    # ------------------------------------------------------------ helpers
    def _new_engine(self):
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1)
        engine.start_game()
        return player1, player2, engine

    def _engine_with_p1_tile(self, matcher):
        """Deal games until player 1 holds a tile satisfying `matcher(tile, engine)`."""
        for _ in range(56):
            player1, player2, engine = self._new_engine()
            first_tile = engine.board.get_tiles()[0]
            for hand_tile in player1.get_hand():
                if matcher(hand_tile, engine) and hand_tile != first_tile:
                    return engine, player1, hand_tile
        return None, None, None

    # -------------------------------------------------------------- deck
    def test_deck_creation(self):
        deck = Domino_Deck()
        count = 0
        values = []
        while not deck.is_empty():
            tile = deck.draw()
            count += 1
            values.append(tuple(sorted(tile.get_value())))
        all_combinations = sorted(
            (l, r) for l in range(7) for r in range(l, 7)
        )
        self.assertEqual(count, 28)
        self.assertEqual(sorted(values), all_combinations)
        self.assertEqual(len(set(values)), 28)

    def test_deck_shuffle(self):
        first_deck = Domino_Deck()
        second_deck = Domino_Deck()
        second_deck.shuffle()

        first_order = []
        second_order = []
        while not first_deck.is_empty():
            first_order.append(first_deck.draw().get_value())
        while not second_deck.is_empty():
            second_order.append(second_deck.draw().get_value())

        same_size = len(first_order) == len(second_order)
        different_order = first_order != second_order
        self.assertTrue(same_size and different_order)

    # ------------------------------------------------------- distribution
    def test_distribution(self):
        player1, player2, engine = self._new_engine()

        # 7 + 7 tiles dealt, one opening tile played, 14 left in the boneyard
        self.assertEqual(player1.get_hand_size() + player2.get_hand_size(), 13)
        self.assertEqual(engine.board.get_board_size(), 1)
        self.assertEqual(engine.deck.remaining_count(), 14)

        # The boneyard can be drawn from at the start...
        can_draw_before = engine.can_draw(player1)

        # Take all the boneyard tiles into player 1 hand (one draw = one tile)
        count = 0
        while count < 14:
            engine.draw_tile(player1)
            count += 1

        can_draw_after = engine.can_draw(player1)

        # Every tile is in exactly one place: hands, board or boneyard
        total_tiles = (
            player1.get_hand_size()
            + player2.get_hand_size()
            + engine.board.get_board_size()
        )
        self.assertTrue(can_draw_before and not can_draw_after and total_tiles == 28)

        # No duplicated tile anywhere
        everything = (
            player1.get_hand()
            + player2.get_hand()
            + engine.board.get_tiles()
            + list(engine.deck.Tiles)
        )
        values = sorted(tuple(sorted(t.get_value())) for t in everything)
        self.assertEqual(len(values), 28)
        self.assertEqual(len(set(values)), 28)

    # ------------------------------------------------------------ moves
    def test_legal_moves_format(self):
        player1, player2, engine = self._new_engine()
        for player in (player1, player2):
            for tile, side in engine.get_legal_moves(player):
                self.assertIn(side, ("Left", "Right"))
                self.assertTrue(player.has_tile(tile))
                u, v = tile.get_value()
                end = (
                    engine.board.get_left_end()
                    if side == "Left"
                    else engine.board.get_right_end()
                )
                self.assertIn(end, (u, v))

    def test_valid_move(self):
        engine, player1, tile = self._engine_with_p1_tile(
            lambda t, eng: t.matches(eng.board.get_right_end())
        )
        if tile is None:
            self.fail("no deal produced a playable tile for player 1")
        hand_before = player1.get_hand_size()
        board_before = engine.board.get_board_size()

        is_valid = engine.is_valid_move(tile, "Right")
        played = engine.make_move(player1, tile, "Right")

        correct = (
            is_valid
            and played
            and player1.get_hand_size() == hand_before - 1
            and engine.board.get_board_size() == board_before + 1
        )
        self.assertTrue(correct)

    def test_invalid_move(self):
        engine, player1, tile = self._engine_with_p1_tile(
            lambda t, eng: not t.matches(eng.board.get_left_end())
            and not t.matches(eng.board.get_right_end())
        )
        if tile is None:
            self.fail("no deal produced an unplayable tile for player 1")
        board_before = engine.board.get_board_size()
        hand_before = player1.get_hand_size()

        left_move = engine.is_valid_move(tile, "Left")
        right_move = engine.is_valid_move(tile, "Right")
        played = engine.make_move(player1, tile, "Right")

        correct = (
            not left_move
            and not right_move
            and not played
            and engine.board.get_board_size() == board_before
            and player1.get_hand_size() == hand_before   # state untouched
        )
        self.assertTrue(correct)

    def test_left_placement(self):
        engine, player1, tile = self._engine_with_p1_tile(
            lambda t, eng: t.matches(eng.board.get_left_end())
        )
        if tile is None:
            self.fail("no deal produced a left-matching tile for player 1")
        board = engine.board
        left_end = board.get_left_end()
        right_end = board.get_right_end()
        board_before = board.get_board_size()
        new_left_end = tile.get_other_side(left_end)

        board.place_left(tile)

        correct = (
            board.get_left_end() == new_left_end
            and board.get_right_end() == right_end
            and board.get_board_size() == board_before + 1
        )
        self.assertTrue(correct)

    def test_right_placement(self):
        engine, player1, tile = self._engine_with_p1_tile(
            lambda t, eng: t.matches(eng.board.get_right_end())
        )
        if tile is None:
            self.fail("no deal produced a right-matching tile for player 1")
        board = engine.board
        left_end = board.get_left_end()
        right_end = board.get_right_end()
        board_before = board.get_board_size()
        new_right_end = tile.get_other_side(right_end)

        board.place_right(tile)

        correct = (
            board.get_right_end() == new_right_end
            and board.get_left_end() == left_end
            and board.get_board_size() == board_before + 1
        )
        self.assertTrue(correct)

    # ------------------------------------------------------------ drawing
    def test_draw_tile(self):
        player1, player2, engine = self._new_engine()
        hand_before = player1.get_hand_size()
        engine.draw_tile(player1)
        self.assertEqual(player1.get_hand_size(), hand_before + 1)

    # ------------------------------------------------------------- winner
    def test_winner(self):
        player1, player2, engine = self._new_engine()

        # At the start nobody has won
        winner_at_start = engine.check_winner()
        self.assertIsNone(winner_at_start)

        # Player 1 plays all of his own tiles
        while not player1.has_empty_hand():
            player1.remove_tile(player1.get_hand()[0])
        winner_at_end = engine.check_winner()

        correct = (
            not winner_at_start
            and player1.has_empty_hand()
            and winner_at_end == player1
        )
        self.assertTrue(correct)

    def test_blocked_game(self):
        player1, player2, engine = self._new_engine()

        # At the start the game is not blocked
        not_blocked = not engine.check_blocked_game()

        # Take all the boneyard tiles (14) so nobody can draw
        count = 0
        while count < 14:
            engine.draw_tile(player1)
            count += 1

        # Remove from both hands every tile that matches an open end
        left_end = engine.board.get_left_end()
        right_end = engine.board.get_right_end()

        for player in (player1, player2):
            for hand_tile in player.get_hand():
                if hand_tile.matches(left_end) or hand_tile.matches(right_end):
                    player.remove_tile(hand_tile)

        self.assertTrue(not_blocked and engine.check_blocked_game())
        # Blocked game resolves to the lower pip total (or a draw)
        self.assertIn(engine.get_winner(), (player1, player2, None))

    # ------------------------------------------------------- turn handling
    def test_turn_switching(self):
        engine, player1, tile = self._engine_with_p1_tile(
            lambda t, eng: t.matches(eng.board.get_right_end())
        )
        if tile is None:
            self.fail("no deal produced a playable tile for player 1")
        engine.current_player = player1

        self.assertTrue(engine.make_move(player1, tile, "Right"))
        self.assertIs(engine.get_current_player(), engine.player_2)

        # Drawing does not pass the turn
        player = engine.get_current_player()
        engine.draw_tile(player)
        self.assertIs(engine.get_current_player(), player)

        # Pass only with no legal move and an empty boneyard
        self.assertFalse(engine.pass_turn(player))   # boneyard still full
        while not engine.deck.is_empty():
            engine.draw_tile(engine.player_1)
        left_end = engine.board.get_left_end()
        right_end = engine.board.get_right_end()
        for hand_tile in engine.player_2.get_hand():
            if hand_tile.matches(left_end) or hand_tile.matches(right_end):
                engine.player_2.remove_tile(hand_tile)
        self.assertTrue(engine.pass_turn(engine.player_2))
        self.assertIs(engine.get_current_player(), engine.player_1)

    def test_opening_tile_removed_from_opener(self):
        player1, player2, engine = self._new_engine()
        opener = engine.opener
        opening = engine.board.get_tiles()[0]
        self.assertFalse(opener.has_tile(opening))
        self.assertEqual(engine.board.get_board_size(), 1)
        # the other player begins
        self.assertIs(engine.get_current_player(), engine.other_player(opener))


class Test_Blocked_Equal_Points(unittest.TestCase):
    """Reported bug: a blocked game with EQUAL remaining points (nobody
    can play, boneyard empty) used to loop forever on passes. It must
    end the round as a draw."""

    def _blocked_equal_engine(self, seed=0):
        import random

        random.seed(seed)
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1)
        engine.start_game()

        # empty the boneyard, then keep exactly one unplayable tile per
        # player with the same pip total
        while not engine.deck.is_empty():
            engine.draw_tile(player1)
        left = engine.board.get_left_end()
        right = engine.board.get_right_end()
        p1_unplayable = [t for t in player1.hand
                         if not t.matches(left) and not t.matches(right)]
        p2_unplayable = [t for t in player2.hand
                         if not t.matches(left) and not t.matches(right)]
        for a in p1_unplayable:
            for b in p2_unplayable:
                if a.get_points() == b.get_points():
                    player1.hand, player2.hand = [a], [b]
                    return engine, a.get_points()
        self.fail("no equal-points blocked deal found")

    def test_blocked_tie_ends_the_round(self):
        engine, points = self._blocked_equal_engine()
        self.assertEqual(points, engine.player_1.get_total_points())
        self.assertEqual(points, engine.player_2.get_total_points())
        self.assertTrue(engine.check_blocked_game())
        self.assertIsNone(engine.get_winner())      # equal points: nobody wins
        self.assertTrue(engine.is_round_over())     # but the round MUST end

    def test_blocked_tie_does_not_loop_on_passes(self):
        engine, _ = self._blocked_equal_engine()
        passes = 0
        while not engine.is_round_over():
            self.assertTrue(engine.pass_turn(engine.get_current_player()))
            passes += 1
            self.assertLess(passes, 3, "passes loop forever: the round never ends")


class Test_Both_Hands_Empty(unittest.TestCase):
    """Reported bug: when both hands are empty and the boneyard is empty the
    game must end and declare a winner instead of looping forever."""

    def test_both_hands_empty_ends_the_round(self):
        random.seed(1)
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1)
        engine.start_game()
        while not engine.deck.is_empty():
            engine.draw_tile(player1)
        # both players out of tiles, boneyard empty
        player1.hand, player2.hand = [], []

        self.assertTrue(engine.is_round_over())
        self.assertIsNotNone(engine.get_winner())    # first empty hand wins
        self.assertTrue(engine.check_blocked_game())  # nothing left anywhere

    def test_both_stuck_with_empty_boneyard_ends_on_pass(self):
        """The same family of deadlocks: nobody can move, the boneyard is
        empty - the first pass must conclude the round (winner or draw)."""
        random.seed(2)
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1)
        engine.start_game()
        while not engine.deck.is_empty():
            engine.draw_tile(player1)
        left = engine.board.get_left_end()
        right = engine.board.get_right_end()
        for player in (player1, player2):
            for tile in player.get_hand():
                if tile.matches(left) or tile.matches(right):
                    player.remove_tile(tile)
        self.assertTrue(engine.check_blocked_game())

        passes = 0
        while not engine.is_round_over():
            self.assertTrue(engine.pass_turn(engine.get_current_player()))
            passes += 1
            self.assertLess(passes, 3, "passes loop forever: the round never ends")
        self.assertIn(engine.get_winner(), (player1, player2, None))


class Test_Winner_Opens_Next_Game(unittest.TestCase):
    """Opening rule: the highest double opens the FIRST game of a match;
    every later game is opened by the previous game's winner. A drawn game
    falls back to the highest-double rule."""

    @staticmethod
    def _original_hands(engine):
        """The dealt hands, with the played opening tile put back."""
        hands = {engine.player_1: list(engine.player_1.get_hand()),
                engine.player_2: list(engine.player_2.get_hand())}
        hands[engine.opener].append(engine.board.get_tiles()[0])
        return hands

    @staticmethod
    def _classic_opener(hand1, hand2):
        """Who the classic rule picks for two ORIGINAL dealt hands."""
        def best_double(hand):
            doubles = [t for t in hand if t.is_double()]
            return max(doubles, key=lambda t: t.get_points()) if doubles else None

        d1, d2 = best_double(hand1), best_double(hand2)
        if d1 is not None and (d2 is None or d1.get_points() > d2.get_points()):
            return "p1"
        if d2 is not None:
            return "p2"
        best_1 = max(hand1, key=lambda t: t.get_points())
        best_2 = max(hand2, key=lambda t: t.get_points())
        return "p1" if best_1.get_points() >= best_2.get_points() else "p2"

    def test_first_game_is_opened_by_highest_double(self):
        for seed in range(5):
            random.seed(seed)
            player1 = Player("Player 1", "human")
            player2 = Player("Player 2", "human")
            engine = Game_Engine([player1, player2], 1)
            engine.start_game()
            hands = self._original_hands(engine)
            expected = self._classic_opener(hands[player1], hands[player2])
            self.assertIs(engine.opener,
                          player1 if expected == "p1" else player2)
            # the other player takes the first turn
            self.assertIs(engine.get_current_player(), engine.other_player(engine.opener))

    def test_forced_opener_opens_with_his_best_tile(self):
        random.seed(3)
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1, forced_opener=player2)
        engine.start_game()
        self.assertIs(engine.opener, player2)
        opening = engine.board.get_tiles()[0]
        # the opening tile is player 2's highest double, else his heaviest tile
        dealt = list(player2.get_hand()) + [opening]     # his original 7 tiles
        doubles = [t for t in dealt if t.is_double()]
        best = (max(doubles, key=lambda t: t.get_points()) if doubles
                else max(dealt, key=lambda t: t.get_points()))
        self.assertEqual(opening.get_value(), best.get_value())
        self.assertFalse(player2.has_tile(opening))   # removed from his hand
        self.assertIs(engine.get_current_player(), player1)


class Test_Match_Target_Score(unittest.TestCase):
    """The engine's Total_score_of_game: the match runs until the target."""

    def _new_engine(self, total_score=0):
        player1 = Player("Player 1", "human")
        player2 = Player("Player 2", "human")
        engine = Game_Engine([player1, player2], 1, Total_score_of_game=total_score)
        engine.start_game()
        return engine

    def test_reaching_target_ends_match(self):
        engine = self._new_engine(total_score=100)
        self.assertEqual(engine.Total_score_of_game, 100)

        engine._score_player_1 = 99
        self.assertFalse(engine.is_game_over())   # one point short

        engine._score_player_1 = 100
        self.assertTrue(engine.is_game_over())    # reaching the target is enough

        engine._score_player_1 = 99
        engine._score_player_2 = 101
        self.assertTrue(engine.is_game_over())    # the other side can win too

    def test_zero_target_means_single_rounds(self):
        engine = self._new_engine()
        engine._score_player_1 = 500
        self.assertFalse(engine.is_game_over())   # no target -> endless rounds


if __name__ == "__main__":
    unittest.main()
